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

    init(filterEngine: FilmFilterEngine = FilmFilterEngine()) {
        self.filterEngine = filterEngine
    }

    var hasPhoto: Bool {
        loadedPhoto != nil
    }

    var hasActiveEdits: Bool {
        !selectedPreset.isOriginal || !adjustments.isDefault
    }

    var displayedPreviewImage: UIImage? {
        renderedPreviewImage ?? loadedPhoto?.previewImage
    }

    func selectPreset(_ preset: FilmFilterPreset) {
        guard selectedPreset != preset else { return }
        selectedPreset = preset
        schedulePreviewRender()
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
        selectedPickerItem = nil
        loadedPhoto = nil
        renderedPreviewImage = nil
        selectedPreset = .original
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
