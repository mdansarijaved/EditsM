import CoreGraphics
import Foundation
import UIKit

/// Holds the imported source photo alongside downscaled, orientation-normalized
/// proxies and HDR detection state so interactive film editing stays fast and HDR-accurate.
nonisolated struct LoadedPhoto: Identifiable, Sendable {
    let id: UUID
    let originalData: Data
    /// Orientation-normalized SDR proxy fed into Core Image filter grading.
    let previewImage: UIImage
    /// 16-bit extended Display P3 preview for live XDR display & Hold-to-Compare when `isHDR` is true.
    let originalHDRPreviewImage: UIImage?
    let thumbnailSourceImage: UIImage
    let originalPixelSize: CGSize
    let isHDR: Bool

    init(
        id: UUID = UUID(),
        originalData: Data,
        previewImage: UIImage,
        originalHDRPreviewImage: UIImage? = nil,
        thumbnailSourceImage: UIImage,
        originalPixelSize: CGSize,
        isHDR: Bool = false
    ) {
        self.id = id
        self.originalData = originalData
        self.previewImage = previewImage
        self.originalHDRPreviewImage = originalHDRPreviewImage
        self.thumbnailSourceImage = thumbnailSourceImage
        self.originalPixelSize = originalPixelSize
        self.isHDR = isHDR
    }

    var displayOriginalPreviewImage: UIImage {
        originalHDRPreviewImage ?? previewImage
    }

    var formattedDimensions: String {
        let width = Int(originalPixelSize.width.rounded())
        let height = Int(originalPixelSize.height.rounded())
        if isHDR {
            return "HDR · \(width) × \(height)"
        }
        return "\(width) × \(height)"
    }
}
