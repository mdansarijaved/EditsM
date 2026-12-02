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
/// `SamplePhoto` asset so both the full-bleed swipeable landing hero and onboarding guide
/// display instant, authentic AmberRoll film output without blocking the main thread.
@Observable
final class SampleShowcaseProvider {
    static let shared = SampleShowcaseProvider()

    private(set) var originalImage: UIImage?
    private(set) var frames: [ShowcaseFrame] = []
    private(set) var renderedByPresetID: [String: UIImage] = [:]
    private(set) var isLoaded = false

    /// Ordered presets for the swipeable landing hero, opening on warm golden Sun 200.
    static let heroSwipePresets: [FilmFilterPreset] = [
        FilmFilterCatalog.sun200,
        FilmFilterCatalog.portrait400,
        FilmFilterCatalog.glitter400,
        FilmFilterCatalog.vivid100,
        FilmFilterCatalog.max400,
        FilmFilterCatalog.noir400,
        FilmFilterCatalog.chrome50,
        FilmFilterCatalog.daylight400,
        FilmFilterCatalog.tungsten800T,
        FilmFilterCatalog.silver400,
        FilmFilterCatalog.instant600,
        .original
    ]

    private let onboardingEntries: [(preset: FilmFilterPreset, frameNumber: String)] = [
        (FilmFilterCatalog.sun200, "14A"),
        (FilmFilterCatalog.portrait400, "15A"),
        (FilmFilterCatalog.tungsten800T, "16A"),
        (FilmFilterCatalog.noir400, "17A")
    ]

    private var loadTask: Task<Void, Never>?

    private init() {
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

        let priorityEntries = onboardingEntries
        let priorityIDs = Set(priorityEntries.map { $0.preset.id })
        let remainingPresets = Self.heroSwipePresets.filter { !$0.isOriginal && !priorityIDs.contains($0.id) }

        loadTask = Task { [weak self] in
            // Prepare 1080px Retina hero base once off the main thread.
            let baseImage = await Task.detached(priority: .userInitiated) { () -> UIImage? in
                guard let jpegData = sourceUIImage.jpegData(compressionQuality: 0.92),
                      let loaded = try? ImageLoader.loadPhoto(from: jpegData) else {
                    return nil
                }
                return Self.downscale(loaded.previewImage, maxEdge: 1080)
            }.value

            guard let baseImage else {
                self?.loadTask = nil
                return
            }

            // Pass 1: Immediately render the 4 flagship stocks (initial landing hero + onboarding).
            let priorityMap = await Task.detached(priority: .userInitiated) {
                await Self.renderBatch(
                    presets: priorityEntries.map(\.preset),
                    baseImage: baseImage,
                    engine: engine
                )
            }.value

            if let self {
                self.originalImage = baseImage
                self.renderedByPresetID.merge(priorityMap) { _, new in new }
                self.frames = priorityEntries.compactMap { entry in
                    guard let image = priorityMap[entry.preset.id] else { return nil }
                    return ShowcaseFrame(preset: entry.preset, frameNumber: entry.frameNumber, image: image)
                }
            }

            // Pass 2: Pre-render the rest of the film catalog in background so swiping is instantaneous.
            let secondaryMap = await Task.detached(priority: .utility) {
                await Self.renderBatch(
                    presets: remainingPresets,
                    baseImage: baseImage,
                    engine: engine
                )
            }.value

            guard let self else { return }
            self.renderedByPresetID.merge(secondaryMap) { _, new in new }
            self.isLoaded = true
            self.loadTask = nil
        }
    }

    func image(for preset: FilmFilterPreset) -> UIImage? {
        if preset.isOriginal {
            return originalImage
        }
        return renderedByPresetID[preset.id] ?? originalImage
    }

    func hasRendered(_ preset: FilmFilterPreset) -> Bool {
        preset.isOriginal || renderedByPresetID[preset.id] != nil
    }

    nonisolated private static func renderBatch(
        presets: [FilmFilterPreset],
        baseImage: UIImage,
        engine: FilmFilterEngine
    ) async -> [String: UIImage] {
        await withTaskGroup(of: (String, UIImage?).self, returning: [String: UIImage].self) { group in
            for preset in presets {
                group.addTask {
                    let graded = engine.render(
                        image: baseImage,
                        recipe: preset.recipe,
                        adjustments: .neutral
                    )
                    return (preset.id, graded)
                }
            }

            var map: [String: UIImage] = [:]
            for await (id, img) in group {
                if let img { map[id] = img }
            }
            return map
        }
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
