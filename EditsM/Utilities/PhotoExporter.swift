import Foundation
import Photos
import UIKit

nonisolated enum PhotoExportError: LocalizedError, Sendable {
    case renderFailed
    case encodingFailed
    case photoLibraryPermissionDenied
    case saveFailed(String)
    case temporaryFileWriteFailed

    var errorDescription: String? {
        switch self {
        case .renderFailed:
            return "Couldn't render the full-resolution image. Please try again."
        case .encodingFailed:
            return "Couldn't encode the edited photo for export."
        case .photoLibraryPermissionDenied:
            return "Photo Library access is disabled. Allow AmberRoll to add photos in Settings."
        case .saveFailed(let reason):
            return "Couldn't save photo: \(reason)"
        case .temporaryFileWriteFailed:
            return "Couldn't prepare the photo file for sharing."
        }
    }
}

nonisolated struct ExportedShareItem: Identifiable, Sendable {
    let id: UUID
    let url: URL

    init(id: UUID = UUID(), url: URL) {
        self.id = id
        self.url = url
    }
}

nonisolated enum PhotoExporter {
    static let defaultJPEGQuality: CGFloat = 0.94

    static func encodeJPEG(from image: UIImage, quality: CGFloat = defaultJPEGQuality) throws -> Data {
        guard let data = image.jpegData(compressionQuality: quality) else {
            throw PhotoExportError.encodingFailed
        }
        return data
    }

    static func saveJPEGToPhotoLibrary(_ jpegData: Data) async throws {
        let status = await PHPhotoLibrary.requestAuthorization(for: .addOnly)
        guard status == .authorized || status == .limited else {
            throw PhotoExportError.photoLibraryPermissionDenied
        }

        do {
            try await PHPhotoLibrary.shared().performChanges {
                let request = PHAssetCreationRequest.forAsset()
                request.addResource(with: .photo, data: jpegData, options: nil)
            }
        } catch {
            throw PhotoExportError.saveFailed(error.localizedDescription)
        }
    }

    static func saveVideoToPhotoLibrary(at fileURL: URL) async throws {
        let status = await PHPhotoLibrary.requestAuthorization(for: .addOnly)
        guard status == .authorized || status == .limited else {
            throw PhotoExportError.photoLibraryPermissionDenied
        }

        do {
            try await PHPhotoLibrary.shared().performChanges {
                let request = PHAssetCreationRequest.forAsset()
                let options = PHAssetResourceCreationOptions()
                options.shouldMoveFile = false
                request.addResource(with: .video, fileURL: fileURL, options: options)
            }
        } catch {
            throw PhotoExportError.saveFailed(error.localizedDescription)
        }
    }

    static func writeTemporaryJPEG(_ jpegData: Data, presetName: String) throws -> URL {
        let sanitizedPreset = presetName
            .components(separatedBy: CharacterSet.alphanumerics.inverted)
            .joined()
        let stem = sanitizedPreset.isEmpty ? "Edit" : sanitizedPreset
        let timestamp = Int(Date().timeIntervalSince1970)
        let filename = "AmberRoll_\(stem)_\(timestamp).jpg"
        let fileURL = FileManager.default.temporaryDirectory.appendingPathComponent(filename)

        do {
            try jpegData.write(to: fileURL, options: [.atomic])
            return fileURL
        } catch {
            throw PhotoExportError.temporaryFileWriteFailed
        }
    }

    static func removeTemporaryFile(at url: URL) {
        try? FileManager.default.removeItem(at: url)
    }
}
