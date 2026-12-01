import CoreGraphics
import Foundation
import UIKit

/// Holds an imported local video copy alongside its oriented dimensions,
/// duration, and a lightweight poster thumbnail for generating live filmstrip cards.
nonisolated struct LoadedVideo: Identifiable, Sendable {
    let id: UUID
    let url: URL
    let thumbnailSourceImage: UIImage
    let orientedPixelSize: CGSize
    let durationSeconds: Double

    init(
        id: UUID = UUID(),
        url: URL,
        thumbnailSourceImage: UIImage,
        orientedPixelSize: CGSize,
        durationSeconds: Double
    ) {
        self.id = id
        self.url = url
        self.thumbnailSourceImage = thumbnailSourceImage
        self.orientedPixelSize = orientedPixelSize
        self.durationSeconds = durationSeconds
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
}
