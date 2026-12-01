import AVFoundation
import CoreGraphics
import CoreImage
import CoreMedia
import Foundation

nonisolated enum VideoExportError: LocalizedError, Sendable {
    case sessionCreationFailed
    case exportFailed(String)

    var errorDescription: String? {
        switch self {
        case .sessionCreationFailed:
            return "Couldn't initialize the video exporter for this clip."
        case .exportFailed(let reason):
            return "Video export failed: \(reason)"
        }
    }
}

nonisolated enum VideoExporter {
    /// Renders the video at full native quality with AmberRoll's Core Image film pipeline
    /// and living per-frame 35mm grain, preserving original audio and orientation.
    static func exportVideo(
        sourceURL: URL,
        presetName: String,
        recipe: FilmRecipe,
        adjustments: EditAdjustments,
        engine: FilmFilterEngine,
        onProgress: @escaping @Sendable (Double) -> Void
    ) async throws -> URL {
        let asset = AVURLAsset(url: sourceURL)

        guard let session = AVAssetExportSession(
            asset: asset,
            presetName: AVAssetExportPresetHighestQuality
        ) else {
            throw VideoExportError.sessionCreationFailed
        }

        let bypassRecipe = recipe.isIdentity || adjustments.intensity <= 0.001
        let needsFiltering = !bypassRecipe || adjustments.hasUserAdjustments

        if needsFiltering {
            let composition = try await makeFrozenExportComposition(
                for: asset,
                recipe: recipe,
                adjustments: adjustments,
                engine: engine
            )
            session.videoComposition = composition
        }

        session.shouldOptimizeForNetworkUse = true

        let outputFileType: AVFileType
        let fileExtension: String
        if #available(iOS 18.0, *) {
            let compatibleTypes = await session.compatibleFileTypes
            if compatibleTypes.contains(.mp4) {
                outputFileType = .mp4
                fileExtension = "mp4"
            } else {
                outputFileType = .mov
                fileExtension = "mov"
            }
        } else {
            outputFileType = .mov
            fileExtension = "mov"
        }

        let outputURL = makeExportURL(presetName: presetName, fileExtension: fileExtension)
        if FileManager.default.fileExists(atPath: outputURL.path) {
            try? FileManager.default.removeItem(at: outputURL)
        }

        do {
            if #available(iOS 18.0, *) {
                let progressTask = Task {
                    for await state in session.states(updateInterval: 0.08) {
                        if case .exporting(let progress) = state {
                            onProgress(progress.fractionCompleted)
                        }
                    }
                }
                defer { progressTask.cancel() }

                try await session.export(to: outputURL, as: outputFileType)
                onProgress(1.0)
                return outputURL
            } else {
                return try await exportLegacy(
                    session: session,
                    outputURL: outputURL,
                    outputFileType: outputFileType,
                    onProgress: onProgress
                )
            }
        } catch {
            try? FileManager.default.removeItem(at: outputURL)
            if error is CancellationError {
                throw error
            }
            throw VideoExportError.exportFailed(error.localizedDescription)
        }
    }

    private static func makeFrozenExportComposition(
        for asset: AVAsset,
        recipe: FilmRecipe,
        adjustments: EditAdjustments,
        engine: FilmFilterEngine
    ) async throws -> AVVideoComposition {
        try await AVVideoComposition.videoComposition(with: asset) { request in
            let source = request.sourceImage
            let timeSeconds = request.compositionTime.isNumeric ? request.compositionTime.seconds : 0
            let frameTick = floor(timeSeconds * 60.0)
            let seedX = (frameTick * 137.0).truncatingRemainder(dividingBy: 4096.0)
            let seedY = (frameTick * 293.0).truncatingRemainder(dividingBy: 4096.0)

            let output = engine.applyPipeline(
                to: source,
                recipe: recipe,
                adjustments: adjustments,
                grainSeedOffset: CGPoint(x: seedX, y: seedY)
            )
            request.finish(with: output, context: engine.ciContext)
        }
    }

    @available(iOS, deprecated: 18.0)
    private static func exportLegacy(
        session: AVAssetExportSession,
        outputURL: URL,
        outputFileType: AVFileType,
        onProgress: @escaping @Sendable (Double) -> Void
    ) async throws -> URL {
        session.outputURL = outputURL
        session.outputFileType = outputFileType

        let progressTask = Task {
            while !Task.isCancelled {
                onProgress(Double(session.progress))
                try? await Task.sleep(for: .milliseconds(80))
            }
        }
        defer { progressTask.cancel() }

        await withTaskCancellationHandler {
            await session.export()
        } onCancel: {
            session.cancelExport()
        }

        if Task.isCancelled || session.status == .cancelled {
            throw CancellationError()
        }

        guard session.status == .completed else {
            throw VideoExportError.exportFailed(
                session.error?.localizedDescription ?? "Unknown export error."
            )
        }

        onProgress(1.0)
        return outputURL
    }

    private static func makeExportURL(presetName: String, fileExtension: String) -> URL {
        let sanitizedPreset = presetName
            .components(separatedBy: CharacterSet.alphanumerics.inverted)
            .joined()
        let stem = sanitizedPreset.isEmpty ? "Film" : sanitizedPreset
        let timestamp = Int(Date().timeIntervalSince1970)
        let filename = "AmberRoll_\(stem)_\(timestamp).\(fileExtension)"
        return FileManager.default.temporaryDirectory.appendingPathComponent(filename)
    }
}
