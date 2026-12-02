import AVFoundation
import CoreGraphics
import CoreImage
import CoreMedia
import Foundation
import os
import SwiftUI
import UIKit
import UniformTypeIdentifiers

nonisolated enum VideoLoaderError: LocalizedError, Sendable {
    case unreadableVideo
    case missingVideoTrack

    var errorDescription: String? {
        switch self {
        case .unreadableVideo:
            return "Couldn't load the selected video. Please try another clip."
        case .missingVideoTrack:
            return "The selected file doesn't contain a playable video track."
        }
    }
}

/// Transferable movie wrapper that copies the picked video into a managed temp file
/// instead of loading large video files into memory.
nonisolated struct ImportedMovie: Transferable, Sendable {
    let url: URL

    static var transferRepresentation: some TransferRepresentation {
        FileRepresentation(contentType: .movie) { movie in
            SentTransferredFile(movie.url)
        } importing: { received in
            let ext = received.file.pathExtension.isEmpty ? "mov" : received.file.pathExtension
            let destination = FileManager.default.temporaryDirectory
                .appendingPathComponent("AmberRoll_Import_\(UUID().uuidString).\(ext)")
            if FileManager.default.fileExists(atPath: destination.path) {
                try? FileManager.default.removeItem(at: destination)
            }
            try FileManager.default.copyItem(at: received.file, to: destination)
            return ImportedMovie(url: destination)
        }
    }
}

nonisolated struct VideoFilterSnapshot: Equatable, Sendable {
    var recipe: FilmRecipe = .identity
    var adjustments: EditAdjustments = .neutral
    var isComparingOriginal: Bool = false
}

/// Lock-protected filter state read on AVFoundation's GPU frame compositor thread
/// so preset switches, sliders, and Hold-to-Compare apply live without recreating the player.
nonisolated final class VideoFilterState: Sendable {
    private let lock = OSAllocatedUnfairLock(initialState: VideoFilterSnapshot())

    func read() -> VideoFilterSnapshot {
        lock.withLock { $0 }
    }

    func update(recipe: FilmRecipe, adjustments: EditAdjustments) {
        lock.withLock { state in
            state.recipe = recipe
            state.adjustments = adjustments
        }
    }

    func setComparingOriginal(_ comparing: Bool) {
        lock.withLock { state in
            state.isComparingOriginal = comparing
        }
    }

    func reset() {
        lock.withLock { state in
            state = VideoFilterSnapshot()
        }
    }
}

nonisolated enum VideoLoader {
    static let maxThumbnailDimension: CGFloat = 240

    static func loadVideo(from url: URL) async throws -> LoadedVideo {
        let asset = AVURLAsset(url: url)
        let videoTracks = try await asset.loadTracks(withMediaType: .video)
        guard let track = videoTracks.first else {
            throw VideoLoaderError.missingVideoTrack
        }

        let naturalSize = try await track.load(.naturalSize)
        let preferredTransform = try await track.load(.preferredTransform)
        let duration = try await asset.load(.duration)
        let formatDescriptions = try await track.load(.formatDescriptions)
        let hdrTransfer = detectHDRTransferFunction(from: formatDescriptions)

        let orientedRect = CGRect(origin: .zero, size: naturalSize).applying(preferredTransform)
        let orientedSize = CGSize(
            width: max(1, abs(orientedRect.width)),
            height: max(1, abs(orientedRect.height))
        )

        let generator = AVAssetImageGenerator(asset: asset)
        generator.appliesPreferredTrackTransform = true
        generator.maximumSize = CGSize(width: maxThumbnailDimension, height: maxThumbnailDimension)

        let posterCGImage = try await generator.image(at: .zero).image
        let posterImage = UIImage(cgImage: posterCGImage, scale: 1.0, orientation: .up)

        let seconds = duration.isNumeric ? max(0, CMTimeGetSeconds(duration)) : 0

        return LoadedVideo(
            url: url,
            thumbnailSourceImage: posterImage,
            orientedPixelSize: orientedSize,
            durationSeconds: seconds,
            hdrTransferFunction: hdrTransfer
        )
    }

    /// Detects iPhone Dolby Vision / 10-bit HLG or HDR10 PQ transfer metadata from a video track.
    static func detectHDRTransferFunction(from descriptions: [CMFormatDescription]) -> String? {
        for description in descriptions {
            guard let rawTransfer = CMFormatDescriptionGetExtension(
                description,
                extensionKey: kCMFormatDescriptionExtension_TransferFunction
            ) as? String else {
                continue
            }

            if rawTransfer == (kCMFormatDescriptionTransferFunction_ITU_R_2100_HLG as String) {
                return AVVideoTransferFunction_ITU_R_2100_HLG
            }
            if rawTransfer == (kCMFormatDescriptionTransferFunction_SMPTE_ST_2084_PQ as String) {
                return AVVideoTransferFunction_SMPTE_ST_2084_PQ
            }
        }
        return nil
    }

    /// Builds a live Metal-accelerated `AVVideoComposition` applying AmberRoll's film pipeline
    /// and 24fps 35mm grain to every decoded video frame—preserving 10-bit BT.2020 HDR when present.
    static func makeLiveVideoComposition(
        for asset: AVAsset,
        hdrTransferFunction: String?,
        engine: FilmFilterEngine,
        filterState: VideoFilterState
    ) async throws -> AVVideoComposition {
        let isHDR = hdrTransferFunction != nil

        let baseComposition = try await AVVideoComposition.videoComposition(with: asset) { request in
            let snapshot = filterState.read()
            let source = request.sourceImage

            let bypassRecipe = snapshot.recipe.isIdentity || snapshot.adjustments.intensity <= 0.001
            if snapshot.isComparingOriginal || (bypassRecipe && !snapshot.adjustments.hasUserAdjustments) {
                request.finish(with: source, context: engine.ciContext)
                return
            }

            let seedOffset = FilmFilterEngine.cinemaGrainSeedOffset(for: request.compositionTime)
            let timeSeconds = request.compositionTime.isNumeric ? max(0, request.compositionTime.seconds) : 0
            let output: CIImage
            if isHDR {
                output = engine.applyHDRVideoPipeline(
                    to: source,
                    recipe: snapshot.recipe,
                    adjustments: snapshot.adjustments,
                    grainSeedOffset: seedOffset,
                    videoTimeSeconds: timeSeconds
                )
            } else {
                output = engine.applyPipeline(
                    to: source,
                    recipe: snapshot.recipe,
                    adjustments: snapshot.adjustments,
                    grainSeedOffset: seedOffset,
                    isVideo: true,
                    videoTimeSeconds: timeSeconds
                )
            }
            request.finish(with: output, context: engine.ciContext)
        }

        if let transferFunction = hdrTransferFunction,
           let mutable = baseComposition.mutableCopy() as? AVMutableVideoComposition {
            mutable.colorPrimaries = AVVideoColorPrimaries_ITU_R_2020
            mutable.colorYCbCrMatrix = AVVideoYCbCrMatrix_ITU_R_2020
            mutable.colorTransferFunction = transferFunction
            return mutable
        }

        return baseComposition
    }

    static func removeTemporaryVideo(at url: URL) {
        try? FileManager.default.removeItem(at: url)
    }
}
