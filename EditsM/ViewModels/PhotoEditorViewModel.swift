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
    private(set) var isLoadingPhoto = false
    var errorMessage: String?

    private var loadTask: Task<Void, Never>?

    var hasPhoto: Bool {
        loadedPhoto != nil
    }

    /// Image currently displayed on the canvas. Later features will swap this
    /// for the filtered preview image when a Kodak/film preset is active.
    var displayedPreviewImage: UIImage? {
        loadedPhoto?.previewImage
    }

    func clearPhoto() {
        loadTask?.cancel()
        loadTask = nil
        selectedPickerItem = nil
        loadedPhoto = nil
        isLoadingPhoto = false
        errorMessage = nil
    }

    func dismissError() {
        errorMessage = nil
    }

    private func handlePickerSelectionChange() {
        loadTask?.cancel()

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

                self?.loadedPhoto = photo
                self?.isLoadingPhoto = false
            } catch is CancellationError {
                return
            } catch {
                self?.isLoadingPhoto = false
                self?.errorMessage = error.localizedDescription
            }
        }
    }
}
