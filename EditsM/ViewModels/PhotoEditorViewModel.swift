import AVFoundation
import CoreMedia
import Foundation
import Observation
import PhotosUI
import SwiftUI
import UIKit
import UniformTypeIdentifiers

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
    private(set) var loadedVideo: LoadedVideo?
    private(set) var videoPlayer: AVPlayer?
    private(set) var isPlayingVideo = false
    private(set) var isVideoMuted = false

    private(set) var renderedPreviewImage: UIImage?
    private(set) var selectedPreset: FilmFilterPreset = .original
    var selectedCategory: FilmCategory = .all
    var activeMode: EditorMode = .filters
    var selectedAdjustmentTool: AdjustmentTool = .exposure
    private(set) var presetThumbnails: [String: UIImage] = [:]

    var adjustments: EditAdjustments = .neutral {
        didSet {
            guard adjustments != oldValue else { return }
            handleEditsChanged()
        }
    }

    private(set) var isLoadingPhoto = false
    private(set) var isRenderingPreview = false
    private(set) var isExporting = false
    private(set) var videoExportProgress: Double?
    var activeShareItem: ExportedShareItem?
    private(set) var toastBanner: ToastBanner?
    var showPhotoPermissionAlert = false
    var errorMessage: String?

    private let filterEngine: FilmFilterEngine
    private let videoFilterState = VideoFilterState()
    private var activeVideoComposition: AVVideoComposition?
    private var videoLoopObserver: NSObjectProtocol?

    private var loadTask: Task<Void, Never>?
    private var renderLoopTask: Task<Void, Never>?
    private var needsAnotherRender = false
    private var thumbnailTask: Task<Void, Never>?
    private var toastTask: Task<Void, Never>?
    private var exportTask: Task<Void, Never>?
    private var pendingCleanupURL: URL?

    init(filterEngine: FilmFilterEngine = FilmFilterEngine()) {
        self.filterEngine = filterEngine
    }

    var hasPhoto: Bool {
        loadedPhoto != nil
    }

    var hasVideo: Bool {
        loadedVideo != nil
    }

    var hasMedia: Bool {
        loadedPhoto != nil || loadedVideo != nil
    }

    var hasActiveEdits: Bool {
        let hasActiveFilter = !selectedPreset.isOriginal && adjustments.intensity > 0.001
        return hasActiveFilter || adjustments.hasUserAdjustments
    }

    var visiblePresets: [FilmFilterPreset] {
        FilmFilterCatalog.presets(for: selectedCategory)
    }

    var displayedPreviewImage: UIImage? {
        renderedPreviewImage ?? loadedPhoto?.displayOriginalPreviewImage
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
        presetThumbnails[preset.id]
            ?? loadedPhoto?.thumbnailSourceImage
            ?? loadedVideo?.thumbnailSourceImage
    }

    func selectPreset(_ preset: FilmFilterPreset) {
        guard selectedPreset != preset else { return }
        selectedPreset = preset
        adjustments.grainOffset = 0.0
        if !preset.isOriginal && adjustments.intensity <= 0.001 {
            adjustments.intensity = 1.0
        }
        handleEditsChanged()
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
        syncVideoFilterState(forcePausedRefresh: true)
    }

    func clearMedia() {
        loadTask?.cancel()
        loadTask = nil
        exportTask?.cancel()
        exportTask = nil
        cancelRenderLoop()
        thumbnailTask?.cancel()
        thumbnailTask = nil
        toastTask?.cancel()
        toastTask = nil
        teardownVideoPlayer()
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
        videoExportProgress = nil
        activeShareItem = nil
        toastBanner = nil
        showPhotoPermissionAlert = false
        errorMessage = nil
    }

    func dismissError() {
        errorMessage = nil
    }

    // MARK: - Video Playback Controls

    func toggleVideoPlayback() {
        guard let player = videoPlayer else { return }
        if isPlayingVideo {
            player.pause()
            isPlayingVideo = false
        } else {
            player.play()
            isPlayingVideo = true
        }
    }

    func toggleVideoMute() {
        isVideoMuted.toggle()
        videoPlayer?.isMuted = isVideoMuted
    }

    func setVideoComparingOriginal(_ comparing: Bool) {
        videoFilterState.setComparingOriginal(comparing)
        if !isPlayingVideo {
            refreshPausedVideoFrame()
        }
    }

    // MARK: - Sample Photo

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
                self.teardownVideoPlayer()
                self.loadedPhoto = photo
                self.renderedPreviewImage = nil
                self.selectedPreset = startingPreset
                self.adjustments = .neutral
                self.isLoadingPhoto = false
                self.generatePresetThumbnails(forID: photo.id, sourceImage: photo.thumbnailSourceImage)
                self.schedulePreviewRender()
            } catch is CancellationError {
                return
            } catch {
                self?.isLoadingPhoto = false
                self?.errorMessage = error.localizedDescription
            }
        }
    }

    // MARK: - Full-Resolution Export (Photos & Videos)

    func cancelExport() {
        exportTask?.cancel()
    }

    func saveToPhotoLibrary() async {
        guard !isExporting else { return }

        if let video = loadedVideo {
            await runVideoExport(video: video, destination: .photoLibrary)
            return
        }

        guard loadedPhoto != nil else { return }
        isExporting = true
        defer { isExporting = false }

        do {
            let exported = try await renderFullResolutionPhotoExport()
            try await PhotoExporter.savePhotoToPhotoLibrary(exported)
            UINotificationFeedbackGenerator().notificationOccurred(.success)
            showToast(
                message: exported.isHDR ? "Saved HDR to Photos" : "Saved to Photos",
                systemImage: "checkmark.circle.fill"
            )
        } catch PhotoExportError.photoLibraryPermissionDenied {
            UINotificationFeedbackGenerator().notificationOccurred(.warning)
            showPhotoPermissionAlert = true
        } catch {
            UINotificationFeedbackGenerator().notificationOccurred(.error)
            errorMessage = error.localizedDescription
        }
    }

    func prepareShareExport() async {
        guard !isExporting else { return }

        if let video = loadedVideo {
            await runVideoExport(video: video, destination: .shareSheet)
            return
        }

        guard loadedPhoto != nil else { return }
        isExporting = true
        defer { isExporting = false }

        do {
            let exported = try await renderFullResolutionPhotoExport()
            let presetName = selectedPreset.name
            let fileURL = try await Task.detached(priority: .userInitiated) {
                try PhotoExporter.writeTemporaryPhoto(exported, presetName: presetName)
            }.value

            cleanupPendingShareFile()
            pendingCleanupURL = fileURL
            activeShareItem = ExportedShareItem(url: fileURL)
        } catch {
            UINotificationFeedbackGenerator().notificationOccurred(.error)
            errorMessage = error.localizedDescription
        }
    }

    private enum VideoExportDestination {
        case photoLibrary
        case shareSheet
    }

    private func runVideoExport(video: LoadedVideo, destination: VideoExportDestination) async {
        let wasPlaying = isPlayingVideo
        if wasPlaying {
            videoPlayer?.pause()
            isPlayingVideo = false
        }

        isExporting = true
        videoExportProgress = 0.0

        let recipe = selectedPreset.recipe
        let currentAdjustments = adjustments
        let presetName = selectedPreset.name
        let engine = filterEngine

        let task = Task { [weak self] in
            defer {
                self?.isExporting = false
                self?.videoExportProgress = nil
                self?.exportTask = nil
                if wasPlaying, self?.loadedVideo?.id == video.id {
                    self?.videoPlayer?.play()
                    self?.isPlayingVideo = true
                }
            }

            do {
                let exportedURL = try await VideoExporter.exportVideo(
                    sourceURL: video.url,
                    hdrTransferFunction: video.hdrTransferFunction,
                    presetName: presetName,
                    recipe: recipe,
                    adjustments: currentAdjustments,
                    engine: engine,
                    onProgress: { fraction in
                        Task { @MainActor [weak self] in
                            self?.videoExportProgress = min(max(fraction, 0.0), 1.0)
                        }
                    }
                )

                try Task.checkCancellation()

                switch destination {
                case .photoLibrary:
                    defer {
                        Task.detached(priority: .utility) {
                            PhotoExporter.removeTemporaryFile(at: exportedURL)
                        }
                    }
                    try await PhotoExporter.saveVideoToPhotoLibrary(at: exportedURL)
                    UINotificationFeedbackGenerator().notificationOccurred(.success)
                    self?.showToast(
                        message: video.isHDR ? "HDR video saved to Photos" : "Video saved to Photos",
                        systemImage: "checkmark.circle.fill"
                    )

                case .shareSheet:
                    self?.cleanupPendingShareFile()
                    self?.pendingCleanupURL = exportedURL
                    self?.activeShareItem = ExportedShareItem(url: exportedURL)
                }
            } catch is CancellationError {
                self?.showToast(message: "Export cancelled", systemImage: "xmark.circle")
            } catch PhotoExportError.photoLibraryPermissionDenied {
                UINotificationFeedbackGenerator().notificationOccurred(.warning)
                self?.showPhotoPermissionAlert = true
            } catch {
                UINotificationFeedbackGenerator().notificationOccurred(.error)
                self?.errorMessage = error.localizedDescription
            }
        }

        exportTask = task
        await task.value
    }

    func handleShareDismissed(completed: Bool = false) {
        activeShareItem = nil
        cleanupPendingShareFile()
        if completed {
            UINotificationFeedbackGenerator().notificationOccurred(.success)
            showToast(
                message: hasVideo ? "Video shared" : "Photo shared",
                systemImage: "checkmark.circle.fill"
            )
        }
    }

    private func renderFullResolutionPhotoExport() async throws -> EncodedPhotoExport {
        guard let photo = loadedPhoto else {
            throw PhotoExportError.renderFailed
        }

        let recipe = selectedPreset.recipe
        let currentAdjustments = adjustments
        let engine = filterEngine

        return try await Task.detached(priority: .userInitiated) {
            guard let exported = engine.encodeFullResolutionPhoto(
                from: photo.originalData,
                recipe: recipe,
                adjustments: currentAdjustments
            ) else {
                throw PhotoExportError.encodingFailed
            }
            return exported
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

    // MARK: - Edit Synchronization & Preview Rendering

    private func handleEditsChanged() {
        if loadedVideo != nil {
            syncVideoFilterState(forcePausedRefresh: true)
        } else {
            schedulePreviewRender()
        }
    }

    private func syncVideoFilterState(forcePausedRefresh: Bool) {
        videoFilterState.update(recipe: selectedPreset.recipe, adjustments: adjustments)
        if forcePausedRefresh && !isPlayingVideo {
            refreshPausedVideoFrame()
        }
    }

    private func refreshPausedVideoFrame() {
        guard let player = videoPlayer,
              let item = player.currentItem,
              let composition = activeVideoComposition else {
            return
        }
        // Re-assigning the videoComposition when paused forces AVPlayer to immediately
        // re-evaluate the Core Image handler for the current frame without audio hitching.
        item.videoComposition = composition
        let current = player.currentTime()
        if current.isNumeric {
            player.seek(to: current, toleranceBefore: .zero, toleranceAfter: .zero)
        }
    }

    private func teardownVideoPlayer() {
        if let observer = videoLoopObserver {
            NotificationCenter.default.removeObserver(observer)
            videoLoopObserver = nil
        }

        videoPlayer?.pause()
        videoPlayer?.replaceCurrentItem(with: nil)
        videoPlayer = nil
        activeVideoComposition = nil
        isPlayingVideo = false
        videoFilterState.reset()

        if let oldVideoURL = loadedVideo?.url {
            loadedVideo = nil
            Task.detached(priority: .utility) {
                VideoLoader.removeTemporaryVideo(at: oldVideoURL)
            }
        }
    }

    // MARK: - Thumbnails & Photo Preview Loop

    private func generatePresetThumbnails(forID mediaID: UUID, sourceImage: UIImage) {
        thumbnailTask?.cancel()
        presetThumbnails = [FilmFilterPreset.original.id: sourceImage]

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

            guard !Task.isCancelled, let self else { return }
            let activeMediaID = self.loadedPhoto?.id ?? self.loadedVideo?.id
            guard activeMediaID == mediaID else { return }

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
                let hdrData = photo.isHDR ? photo.originalData : nil
                let recipe = self.selectedPreset.recipe
                let currentAdjustments = self.adjustments

                let bypass = recipe.isIdentity || currentAdjustments.intensity <= 0.001
                if bypass && !currentAdjustments.hasUserAdjustments {
                    self.renderedPreviewImage = nil
                    continue
                }

                let output = await Task.detached(priority: .userInitiated) {
                    engine.render(
                        image: sourceImage,
                        recipe: recipe,
                        adjustments: currentAdjustments,
                        originalHDRData: hdrData
                    )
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

    // MARK: - PhotosPicker Import (Photos & Videos)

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

        let isVideoItem = item.supportedContentTypes.contains(where: {
            $0.conforms(to: .movie) || $0.conforms(to: .video)
        }) && !item.supportedContentTypes.contains(where: {
            $0.conforms(to: .image)
        })

        loadTask = Task { [weak self] in
            do {
                if isVideoItem {
                    try await self?.importVideo(from: item)
                } else {
                    try await self?.importPhoto(from: item)
                }
            } catch is CancellationError {
                return
            } catch {
                self?.isLoadingPhoto = false
                self?.errorMessage = error.localizedDescription
            }
        }
    }

    private func importPhoto(from item: PhotosPickerItem) async throws {
        guard let data = try await item.loadTransferable(type: Data.self) else {
            throw ImageLoaderError.unreadableImageData
        }

        try Task.checkCancellation()

        let engine = filterEngine
        let photo = try await Task.detached(priority: .userInitiated) {
            try ImageLoader.loadPhoto(from: data, engine: engine)
        }.value

        try Task.checkCancellation()

        teardownVideoPlayer()
        loadedPhoto = photo
        renderedPreviewImage = nil
        isLoadingPhoto = false
        generatePresetThumbnails(forID: photo.id, sourceImage: photo.thumbnailSourceImage)
        schedulePreviewRender()
    }

    private func importVideo(from item: PhotosPickerItem) async throws {
        guard let importedMovie = try await item.loadTransferable(type: ImportedMovie.self) else {
            throw VideoLoaderError.unreadableVideo
        }

        do {
            try Task.checkCancellation()

            let loaded = try await VideoLoader.loadVideo(from: importedMovie.url)
            try Task.checkCancellation()

            let asset = AVURLAsset(url: loaded.url)
            let composition = try await VideoLoader.makeLiveVideoComposition(
                for: asset,
                hdrTransferFunction: loaded.hdrTransferFunction,
                engine: filterEngine,
                filterState: videoFilterState
            )
            try Task.checkCancellation()

            teardownVideoPlayer()
            loadedPhoto = nil
            renderedPreviewImage = nil
            loadedVideo = loaded
            activeVideoComposition = composition

            videoFilterState.update(recipe: selectedPreset.recipe, adjustments: adjustments)
            videoFilterState.setComparingOriginal(false)

            let playerItem = AVPlayerItem(asset: asset)
            playerItem.videoComposition = composition

            let player = AVPlayer(playerItem: playerItem)
            player.isMuted = isVideoMuted
            player.actionAtItemEnd = .none

            videoLoopObserver = NotificationCenter.default.addObserver(
                forName: .AVPlayerItemDidPlayToEndTime,
                object: playerItem,
                queue: .main
            ) { [weak player] _ in
                Task { @MainActor in
                    player?.seek(to: .zero)
                    player?.play()
                }
            }

            videoPlayer = player
            isLoadingPhoto = false
            player.play()
            isPlayingVideo = true

            generatePresetThumbnails(forID: loaded.id, sourceImage: loaded.thumbnailSourceImage)
        } catch {
            VideoLoader.removeTemporaryVideo(at: importedMovie.url)
            throw error
        }
    }
}
