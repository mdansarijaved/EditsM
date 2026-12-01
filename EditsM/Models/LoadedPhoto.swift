import CoreGraphics
import Foundation
import UIKit

/// Holds the imported source photo alongside downscaled, orientation-normalized
/// proxies so interactive film editing stays fast and memory-efficient.
nonisolated struct LoadedPhoto: Identifiable, Sendable {
    let id: UUID
    let originalData: Data
    let previewImage: UIImage
    let thumbnailSourceImage: UIImage
    let originalPixelSize: CGSize

    init(
        id: UUID = UUID(),
        originalData: Data,
        previewImage: UIImage,
        thumbnailSourceImage: UIImage,
        originalPixelSize: CGSize
    ) {
        self.id = id
        self.originalData = originalData
        self.previewImage = previewImage
        self.thumbnailSourceImage = thumbnailSourceImage
        self.originalPixelSize = originalPixelSize
    }

    var formattedDimensions: String {
        let width = Int(originalPixelSize.width.rounded())
        let height = Int(originalPixelSize.height.rounded())
        return "\(width) × \(height)"
    }
}
