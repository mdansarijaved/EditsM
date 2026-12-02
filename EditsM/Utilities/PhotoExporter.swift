import Foundation
import Photos
import UIKit
import UniformTypeIdentifiers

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
    static let defaultQuality: Double = 0.94

    /// Saves an encoded HEIC (with Adaptive HDR Gain Map) or Display P3 JPEG directly
    /// to the Photo Library with explicit UTI metadata so iOS Photos preserves full HDR.
    static func savePhotoToPhotoLibrary(_ export: EncodedPhotoExport) async throws {
        let status = await PHPhotoLibrary.requestAuthorization(for: .addOnly)
        guard status == .authorized || status == .limited else {
            throw PhotoExportError.photoLibraryPermissionDenied
        }

        do {
            try await PHPhotoLibrary.shared().performChanges {
                let request = PHAssetCreationRequest.forAsset()
                let options = PHAssetResourceCreationOptions()
                options.uniformTypeIdentifier = export.fileExtension == "heic"
                    ? UTType.heic.identifier
                    : UTType.jpeg.identifier
                request.addResource(with: .photo, data: export.data, options: options)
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

    static func writeTemporaryPhoto(_ export: EncodedPhotoExport, presetName: String) throws -> URL {
        let sanitizedPreset = presetName
            .components(separatedBy: CharacterSet.alphanumerics.inverted)
            .joined()
        let stem = sanitizedPreset.isEmpty ? "Edit" : sanitizedPreset
        let timestamp = Int(Date().timeIntervalSince1970)
        let filename = "AmberRoll_\(stem)_\(timestamp).\(export.fileExtension)"
        let fileURL = FileManager.default.temporaryDirectory.appendingPathComponent(filename)

        do {
            try export.data.write(to: fileURL, options: [.atomic])
            return fileURL
        } catch {
            throw PhotoExportError.temporaryFileWriteFailed
        }
    }

    static func removeTemporaryFile(at url: URL) {
        try? FileManager.default.removeItem(at: url)
    }
}
