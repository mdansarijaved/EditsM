import CoreGraphics
import Foundation
import UIKit

/// Holds an imported local video copy alongside its oriented dimensions,
/// duration, HDR transfer metadata (HLG / PQ), and poster thumbnail.
nonisolated struct LoadedVideo: Identifiable, Sendable {
    let id: UUID
    let url: URL
    let thumbnailSourceImage: UIImage
    let orientedPixelSize: CGSize
    let durationSeconds: Double
    /// `AVVideoTransferFunction_ITU_R_2100_HLG` or `AVVideoTransferFunction_SMPTE_ST_2084_PQ` when HDR.
    let hdrTransferFunction: String?

    init(
        id: UUID = UUID(),
        url: URL,
        thumbnailSourceImage: UIImage,
        orientedPixelSize: CGSize,
        durationSeconds: Double,
        hdrTransferFunction: String? = nil
    ) {
        self.id = id
        self.url = url
        self.thumbnailSourceImage = thumbnailSourceImage
        self.orientedPixelSize = orientedPixelSize
        self.durationSeconds = durationSeconds
        self.hdrTransferFunction = hdrTransferFunction
    }

    var isHDR: Bool {
        hdrTransferFunction != nil
    }

    var formattedDimensions: String {
        let width = Int(orientedPixelSize.width.rounded())
        let height = Int(orientedPixelSize.height.rounded())
        return "\(width) × \(height)"
    }

    var formattedDuration: String {
        let totalSeconds = max(0, Int(durationSeconds.rounded()))
        let minutes = totalSeconds / 60
        let seconds = totalSeconds % 60
        return String(format: "%d:%02d", minutes, seconds)
    }

    var formattedMetadata: String {
        if isHDR {
            return "HDR · \(formattedDuration) · \(formattedDimensions)"
        }
        return "\(formattedDuration) · \(formattedDimensions)"
    }
}
