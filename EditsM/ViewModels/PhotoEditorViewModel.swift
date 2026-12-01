import Foundation
import Observation
import PhotosUI
import SwiftUI
import UIKit

enum EditorMode: String, CaseIterable, Identifiable {
    case filters
    case adjust

    var id: String { rawValue }

    var title: String {
        switch self {
        case .filters:
            return "Filters"
        case .adjust:
            return "Adjust"
        }
    }

    var systemImage: String {
        switch self {
        case .filters:
            return "film"
        case .adjust:
            return "slider.horizontal.3"
        }
    }
}

struct ToastBanner: Identifiable, Equatable {
    let id = UUID()
    let message: String
    let systemImage: String
}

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
    var activeMode: EditorMode = .filters
    var selectedAdjustmentTool: AdjustmentTool = .exposure
    private(set) var presetThumbnails: [String: UIImage] = [:]

    var adjustments: EditAdjustments = .neutral {
        didSet {
            guard adjustments != oldValue else { return }
            schedulePreviewRender()
        }
    }

    private(set) var isLoadingPhoto = false
    private(set) var isRenderingPreview = false
    private(set) var isExporting = false
    var activeShareItem: ExportedShareItem?
    private(set) var toastBanner: ToastBanner?
    var showPhotoPermissionAlert = false
    var errorMessage: String?

    private let filterEngine: FilmFilterEngine
    private var loadTask: Task<Void, Never>?
    private var renderLoopTask: Task<Void, Never>?
    private var needsAnotherRender = false
    private var thumbnailTask: Task<Void, Never>?
    private var toastTask: Task<Void, Never>?
    private var pendingCleanupURL: URL?

    init(filterEngine: FilmFilterEngine = FilmFilterEngine()) {
        self.filterEngine = filterEngine
    }

    var hasPhoto: Bool {
        loadedPhoto != nil
    }

    var hasActiveEdits: Bool {
        let hasActiveFilter = !selectedPreset.isOriginal && adjustments.intensity > 0.001
        return hasActiveFilter || adjustments.hasUserAdjustments
    }

    var visiblePresets: [FilmFilterPreset] {
        FilmFilterCatalog.presets(for: selectedCategory)
    }

    var displayedPreviewImage: UIImage? {
        renderedPreviewImage ?? loadedPhoto?.previewImage
    }

    var canvasStatusBadge: String? {
        if !selectedPreset.isOriginal {
            let percent = Int((adjustments.intensity * 100).rounded())
            if percent < 100 {
                return "\(selectedPreset.name.uppercased()) · \(percent)%"
            }
            return selectedPreset.name.uppercased()
        }
        return adjustments.hasUserAdjustments ? "ADJUSTED" : nil
    }

    func thumbnailImage(for preset: FilmFilterPreset) -> UIImage? {
        presetThumbnails[preset.id] ?? loadedPhoto?.thumbnailSourceImage
    }

    func selectPreset(_ preset: FilmFilterPreset) {
        guard selectedPreset != preset else { return }
        selectedPreset = preset
        adjustments.grainOffset = 0.0
        if !preset.isOriginal && adjustments.intensity <= 0.001 {
            adjustments.intensity = 1.0
        }
        schedulePreviewRender()
    }

    func selectCategory(_ category: FilmCategory) {
        selectedCategory = category
    }

    var effectiveGrain: Double {
        get {
            let base = selectedPreset.recipe.grainAmount * adjustments.intensity
            return min(max(base + adjustments.grainOffset, 0.0), 1.0)
        }
        set {
            let clamped = min(max(newValue, 0.0), 1.0)
            let base = selectedPreset.recipe.grainAmount * adjustments.intensity
            adjustments.grainOffset = clamped - base
        }
    }

    func resetIntensity() {
        adjustments.intensity = 1.0
    }

    func resetGrain() {
        adjustments.grainOffset = 0.0
    }

    func resetAdjustment(_ tool: AdjustmentTool) {
        adjustments.reset(tool)
    }

    func resetFineTuneAdjustments() {
        adjustments.resetFineTuneAdjustments()
    }

    func resetEdits() {
        cancelRenderLoop()
        selectedPreset = .original
        adjustments = .neutral
        renderedPreviewImage = nil
    }

    func clearPhoto() {
        loadTask?.cancel()
        loadTask = nil
        cancelRenderLoop()
        thumbnailTask?.cancel()
        thumbnailTask = nil
        toastTask?.cancel()
        toastTask = nil
        cleanupPendingShareFile()
        selectedPickerItem = nil
        loadedPhoto = nil
        renderedPreviewImage = nil
        presetThumbnails = [:]
        selectedPreset = .original
        selectedCategory = .all
        activeMode = .filters
        selectedAdjustmentTool = .exposure
        adjustments = .neutral
        isLoadingPhoto = false
        isExporting = false
        activeShareItem = nil
        toastBanner = nil
        showPhotoPermissionAlert = false
        errorMessage = nil
    }

    func dismissError() {
        errorMessage = nil
    }

    /// Loads the bundled editorial sample photograph so users can test film stocks immediately.
    func loadSamplePhoto(startingPreset: FilmFilterPreset = FilmFilterCatalog.portrait400) {
        loadTask?.cancel()
        cancelRenderLoop()
        thumbnailTask?.cancel()

        guard let sampleUIImage = UIImage(named: "SamplePhoto") else {
            errorMessage = "Sample photo isn't available right now."
            return
        }

        isLoadingPhoto = true
        errorMessage = nil
        selectedPickerItem = nil

        loadTask = Task { [weak self] in
            do {
                let photo = try await Task.detached(priority: .userInitiated) {
                    guard let data = sampleUIImage.jpegData(compressionQuality: 0.95) else {
                        throw ImageLoaderError.unreadableImageData
                    }
                    return try ImageLoader.loadPhoto(from: data)
                }.value

                try Task.checkCancellation()

                guard let self else { return }
                self.loadedPhoto = photo
                self.renderedPreviewImage = nil
                self.selectedPreset = startingPreset
                self.adjustments = .neutral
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

    // MARK: - Full-Resolution Export

    func saveToPhotoLibrary() async {
        guard !isExporting, loadedPhoto != nil else { return }
        isExporting = true
        defer { isExporting = false }

        do {
            let jpegData = try await renderFullResolutionJPEGData()
            try await PhotoExporter.saveJPEGToPhotoLibrary(jpegData)
            UINotificationFeedbackGenerator().notificationOccurred(.success)
            showToast(message: "Saved to Photos", systemImage: "checkmark.circle.fill")
        } catch PhotoExportError.photoLibraryPermissionDenied {
            UINotificationFeedbackGenerator().notificationOccurred(.warning)
            showPhotoPermissionAlert = true
        } catch {
            UINotificationFeedbackGenerator().notificationOccurred(.error)
            errorMessage = error.localizedDescription
        }
    }

    func prepareShareExport() async {
        guard !isExporting, loadedPhoto != nil else { return }
        isExporting = true
        defer { isExporting = false }

        do {
            let jpegData = try await renderFullResolutionJPEGData()
            let presetName = selectedPreset.name
            let fileURL = try await Task.detached(priority: .userInitiated) {
                try PhotoExporter.writeTemporaryJPEG(jpegData, presetName: presetName)
            }.value

            cleanupPendingShareFile()
            pendingCleanupURL = fileURL
            activeShareItem = ExportedShareItem(url: fileURL)
        } catch {
            UINotificationFeedbackGenerator().notificationOccurred(.error)
            errorMessage = error.localizedDescription
        }
    }

    func handleShareDismissed(completed: Bool = false) {
        activeShareItem = nil
        cleanupPendingShareFile()
        if completed {
            UINotificationFeedbackGenerator().notificationOccurred(.success)
            showToast(message: "Photo shared", systemImage: "checkmark.circle.fill")
        }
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

    private func renderFullResolutionJPEGData() async throws -> Data {
        guard let photo = loadedPhoto else {
            throw PhotoExportError.renderFailed
        }

        let recipe = selectedPreset.recipe
        let currentAdjustments = adjustments
        let engine = filterEngine

        return try await Task.detached(priority: .userInitiated) {
            guard let fullImage = engine.renderFullResolution(
                from: photo.originalData,
                recipe: recipe,
                adjustments: currentAdjustments
            ) else {
                throw PhotoExportError.renderFailed
            }
            return try PhotoExporter.encodeJPEG(from: fullImage)
        }.value
    }

    private func showToast(message: String, systemImage: String) {
        toastTask?.cancel()
        let banner = ToastBanner(message: message, systemImage: systemImage)
        withAnimation(.easeOut(duration: 0.2)) {
            toastBanner = banner
        }

        toastTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(2.4))
            guard !Task.isCancelled, let self, self.toastBanner?.id == banner.id else { return }
            withAnimation(.easeIn(duration: 0.2)) {
                self.toastBanner = nil
            }
        }
    }

    private func cleanupPendingShareFile() {
        guard let url = pendingCleanupURL else { return }
        pendingCleanupURL = nil
        Task.detached(priority: .utility) {
            PhotoExporter.removeTemporaryFile(at: url)
        }
    }

    // MARK: - Thumbnails & Preview Rendering

    /// Renders a lightweight thumbnail preview for any film preset off the main actor.
    func renderPresetThumbnail(for preset: FilmFilterPreset, sourceImage: UIImage) async -> UIImage? {
        let engine = filterEngine
        return await Task.detached(priority: .utility) {
            engine.render(image: sourceImage, recipe: preset.recipe, adjustments: .neutral)
        }.value
    }

    private func generatePresetThumbnails(for photo: LoadedPhoto) {
        thumbnailTask?.cancel()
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

    /// Single-flight coalescing render loop so continuous slider dragging stays
    /// responsive at GPU frame rate without starving or queueing stale renders.
    private func schedulePreviewRender() {
        guard loadedPhoto != nil else {
            cancelRenderLoop()
            renderedPreviewImage = nil
            return
        }

        let bypassRecipe = selectedPreset.recipe.isIdentity || adjustments.intensity <= 0.001
        if bypassRecipe && !adjustments.hasUserAdjustments {
            cancelRenderLoop()
            renderedPreviewImage = nil
            return
        }

        needsAnotherRender = true
        guard renderLoopTask == nil else { return }

        isRenderingPreview = true
        let engine = filterEngine

        renderLoopTask = Task { [weak self] in
            while let self, !Task.isCancelled, self.needsAnotherRender {
                self.needsAnotherRender = false

                guard let photo = self.loadedPhoto else {
                    self.renderedPreviewImage = nil
                    break
                }

                let targetPhotoID = photo.id
                let sourceImage = photo.previewImage
                let recipe = self.selectedPreset.recipe
                let currentAdjustments = self.adjustments

                let bypass = recipe.isIdentity || currentAdjustments.intensity <= 0.001
                if bypass && !currentAdjustments.hasUserAdjustments {
                    self.renderedPreviewImage = nil
                    continue
                }

                let output = await Task.detached(priority: .userInitiated) {
                    engine.render(image: sourceImage, recipe: recipe, adjustments: currentAdjustments)
                }.value

                guard !Task.isCancelled, self.loadedPhoto?.id == targetPhotoID else {
                    break
                }

                self.renderedPreviewImage = output
            }

            self?.isRenderingPreview = false
            self?.renderLoopTask = nil
        }
    }

    private func cancelRenderLoop() {
        needsAnotherRender = false
        renderLoopTask?.cancel()
        renderLoopTask = nil
        isRenderingPreview = false
    }

    private func handlePickerSelectionChange() {
        loadTask?.cancel()
        cancelRenderLoop()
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
