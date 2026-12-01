import Foundation
import Observation
import PhotosUI
import SwiftUI
import UIKit

@Observable
final class PhotoEditorViewModel {
    var selectedPickerItem: PhotosPickerItem? {
        didSet {
            guard selectedPickerItem != oldValue else { return }
            handlePickerSelectionChange()
        }
    }

    private(set) var loadedPhoto: LoadedPhoto?
    private(set) var renderedPreviewImage: UIImage?
    private(set) var selectedPreset: FilmFilterPreset = .original
    var selectedCategory: FilmCategory = .all
    private(set) var presetThumbnails: [String: UIImage] = [:]

    var adjustments: EditAdjustments = .neutral {
        didSet {
            guard adjustments != oldValue else { return }
            schedulePreviewRender()
        }
    }

    private(set) var isLoadingPhoto = false
    private(set) var isRenderingPreview = false
    var errorMessage: String?

    private let filterEngine: FilmFilterEngine
    private var loadTask: Task<Void, Never>?
    private var renderTask: Task<Void, Never>?
    private var thumbnailTask: Task<Void, Never>?

    init(filterEngine: FilmFilterEngine = FilmFilterEngine()) {
        self.filterEngine = filterEngine
    }

    var hasPhoto: Bool {
        loadedPhoto != nil
    }

    var hasActiveEdits: Bool {
        !selectedPreset.isOriginal || !adjustments.isDefault
    }

    var visiblePresets: [FilmFilterPreset] {
        FilmFilterCatalog.presets(for: selectedCategory)
    }

    var displayedPreviewImage: UIImage? {
        renderedPreviewImage ?? loadedPhoto?.previewImage
    }

    func thumbnailImage(for preset: FilmFilterPreset) -> UIImage? {
        presetThumbnails[preset.id] ?? loadedPhoto?.thumbnailSourceImage
    }

    func selectPreset(_ preset: FilmFilterPreset) {
        guard selectedPreset != preset else { return }
        selectedPreset = preset
        schedulePreviewRender()
    }

    func selectCategory(_ category: FilmCategory) {
        selectedCategory = category
    }

    func resetEdits() {
        renderTask?.cancel()
        renderTask = nil
        selectedPreset = .original
        adjustments = .neutral
        renderedPreviewImage = nil
        isRenderingPreview = false
    }

    func clearPhoto() {
        loadTask?.cancel()
        loadTask = nil
        renderTask?.cancel()
        renderTask = nil
        thumbnailTask?.cancel()
        thumbnailTask = nil
        selectedPickerItem = nil
        loadedPhoto = nil
        renderedPreviewImage = nil
        presetThumbnails = [:]
        selectedPreset = .original
        selectedCategory = .all
        adjustments = .neutral
        isLoadingPhoto = false
        isRenderingPreview = false
        errorMessage = nil
    }

    func dismissError() {
        errorMessage = nil
    }

    /// Renders the currently edited photo at full native resolution off the main actor.
    func renderFullResolutionImage() async -> UIImage? {
        guard let photo = loadedPhoto else { return nil }
        let recipe = selectedPreset.recipe
        let currentAdjustments = adjustments
        let engine = filterEngine

        return await Task.detached(priority: .userInitiated) {
            engine.renderFullResolution(
                from: photo.originalData,
                recipe: recipe,
                adjustments: currentAdjustments
            )
        }.value
    }

    /// Renders a lightweight thumbnail preview for any film preset off the main actor.
    func renderPresetThumbnail(for preset: FilmFilterPreset, sourceImage: UIImage) async -> UIImage? {
        let engine = filterEngine
        return await Task.detached(priority: .utility) {
            engine.render(image: sourceImage, recipe: preset.recipe, adjustments: .neutral)
        }.value
    }

    private func generatePresetThumbnails(for photo: LoadedPhoto) {
        thumbnailTask?.cancel()

        // Seed Original immediately so the first frame renders without delay.
        presetThumbnails = [FilmFilterPreset.original.id: photo.thumbnailSourceImage]

        let targetPhotoID = photo.id
        let sourceImage = photo.thumbnailSourceImage
        let presetsToRender = FilmFilterCatalog.allPresets.filter { !$0.isOriginal }
        let engine = filterEngine

        thumbnailTask = Task { [weak self] in
            let renderedBatch = await Task.detached(priority: .utility) {
                await withTaskGroup(of: (String, UIImage?).self, returning: [String: UIImage].self) { group in
                    for preset in presetsToRender {
                        group.addTask {
                            guard !Task.isCancelled else { return (preset.id, nil) }
                            let thumb = engine.render(
                                image: sourceImage,
                                recipe: preset.recipe,
                                adjustments: .neutral
                            )
                            return (preset.id, thumb)
                        }
                    }

                    var results: [String: UIImage] = [:]
                    for await (presetID, image) in group {
                        if let image {
                            results[presetID] = image
                        }
                    }
                    return results
                }
            }.value

            guard !Task.isCancelled, let self, self.loadedPhoto?.id == targetPhotoID else {
                return
            }

            var merged = self.presetThumbnails
            for (presetID, image) in renderedBatch {
                merged[presetID] = image
            }
            self.presetThumbnails = merged
        }
    }

    private func schedulePreviewRender() {
        renderTask?.cancel()
        renderTask = nil

        guard let photo = loadedPhoto else {
            renderedPreviewImage = nil
            isRenderingPreview = false
            return
        }

        let recipe = selectedPreset.recipe
        let currentAdjustments = adjustments

        // Fast bypass when neither a film preset nor fine-tune adjustments alter the image.
        let bypassRecipe = recipe.isIdentity || currentAdjustments.intensity <= 0.001
        if bypassRecipe && !currentAdjustments.hasUserAdjustments {
            renderedPreviewImage = nil
            isRenderingPreview = false
            return
        }

        let sourceImage = photo.previewImage
        let targetPhotoID = photo.id
        let engine = filterEngine
        isRenderingPreview = true

        renderTask = Task { [weak self] in
            let output = await Task.detached(priority: .userInitiated) {
                engine.render(image: sourceImage, recipe: recipe, adjustments: currentAdjustments)
            }.value

            guard !Task.isCancelled, let self, self.loadedPhoto?.id == targetPhotoID else {
                return
            }

            self.renderedPreviewImage = output
            self.isRenderingPreview = false
        }
    }

    private func handlePickerSelectionChange() {
        loadTask?.cancel()
        renderTask?.cancel()
        thumbnailTask?.cancel()

        guard let item = selectedPickerItem else {
            isLoadingPhoto = false
            return
        }

        isLoadingPhoto = true
        errorMessage = nil

        loadTask = Task { [weak self] in
            do {
                guard let data = try await item.loadTransferable(type: Data.self) else {
                    throw ImageLoaderError.unreadableImageData
                }

                try Task.checkCancellation()

                let photo = try await Task.detached(priority: .userInitiated) {
                    try ImageLoader.loadPhoto(from: data)
                }.value

                try Task.checkCancellation()

                guard let self else { return }
                self.loadedPhoto = photo
                self.renderedPreviewImage = nil
                self.isLoadingPhoto = false
                self.generatePresetThumbnails(for: photo)
                self.schedulePreviewRender()
            } catch is CancellationError {
                return
            } catch {
                self?.isLoadingPhoto = false
                self?.errorMessage = error.localizedDescription
            }
        }
    }
}
