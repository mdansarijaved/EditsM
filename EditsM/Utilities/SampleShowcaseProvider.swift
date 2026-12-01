import CoreGraphics
import Foundation
import Observation
import UIKit

struct ShowcaseFrame: Identifiable {
    let preset: FilmFilterPreset
    let frameNumber: String
    let image: UIImage

    var id: String { preset.id }
}

/// Generates and caches Retina-quality Core Image-graded sample frames from the bundled
/// `SamplePhoto` asset so both the full-bleed landing hero and onboarding guide show
/// authentic, sharp AmberRoll film output without blocking the main thread.
@Observable
final class SampleShowcaseProvider {
    static let shared = SampleShowcaseProvider()

    private(set) var originalImage: UIImage?
    private(set) var frames: [ShowcaseFrame] = []
    private(set) var isLoaded = false

    private let featuredEntries: [(preset: FilmFilterPreset, frameNumber: String)] = [
        (FilmFilterCatalog.sun200, "14A"),
        (FilmFilterCatalog.portrait400, "15A"),
        (FilmFilterCatalog.tungsten800T, "16A"),
        (FilmFilterCatalog.noir400, "17A")
    ]

    private var loadTask: Task<Void, Never>?

    private init() {
        // Seed immediate display image so the full-bleed landing hero never flashes blank.
        self.originalImage = UIImage(named: "SamplePhoto")
    }

    func loadIfNeeded(using engine: FilmFilterEngine = FilmFilterEngine()) {
        guard !isLoaded, loadTask == nil else { return }

        guard let sourceUIImage = UIImage(named: "SamplePhoto") else {
            return
        }

        if originalImage == nil {
            originalImage = sourceUIImage
        }

        let entries = featuredEntries
        loadTask = Task { [weak self] in
            let result = await Task.detached(priority: .userInitiated) { () -> (UIImage, [ShowcaseFrame])? in
                guard let jpegData = sourceUIImage.jpegData(compressionQuality: 0.92),
                      let loaded = try? ImageLoader.loadPhoto(from: jpegData) else {
                    return nil
                }

                // Retina-sharp 1280px hero proxy for crisp edge-to-edge display on iPhone.
                let baseImage = Self.downscale(loaded.previewImage, maxEdge: 1280)

                let renderedMap = await withTaskGroup(
                    of: (String, UIImage?).self,
                    returning: [String: UIImage].self
                ) { group in
                    for entry in entries {
                        group.addTask {
                            let graded = engine.render(
                                image: baseImage,
                                recipe: entry.preset.recipe,
                                adjustments: .neutral
                            )
                            return (entry.preset.id, graded)
                        }
                    }

                    var map: [String: UIImage] = [:]
                    for await (id, img) in group {
                        if let img { map[id] = img }
                    }
                    return map
                }

                let orderedFrames = entries.compactMap { entry -> ShowcaseFrame? in
                    guard let image = renderedMap[entry.preset.id] else { return nil }
                    return ShowcaseFrame(
                        preset: entry.preset,
                        frameNumber: entry.frameNumber,
                        image: image
                    )
                }

                return (baseImage, orderedFrames)
            }.value

            guard let self else { return }
            if let (base, renderedFrames) = result {
                self.originalImage = base
                self.frames = renderedFrames
                self.isLoaded = true
            }
            self.loadTask = nil
        }
    }

    func image(for preset: FilmFilterPreset) -> UIImage? {
        if preset.isOriginal {
            return originalImage
        }
        return frames.first(where: { $0.preset.id == preset.id })?.image ?? originalImage
    }

    nonisolated private static func downscale(_ image: UIImage, maxEdge: CGFloat) -> UIImage {
        let size = image.size
        let longest = max(size.width, size.height)
        guard longest > maxEdge, longest > 0 else { return image }
        let ratio = maxEdge / longest
        let targetSize = CGSize(
            width: (size.width * ratio).rounded(),
            height: (size.height * ratio).rounded()
        )
        let renderer = UIGraphicsImageRenderer(size: targetSize)
        return renderer.image { _ in
            image.draw(in: CGRect(origin: .zero, size: targetSize))
        }
    }
}
