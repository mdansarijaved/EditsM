import CoreGraphics
import CoreImage
import Foundation
import ImageIO
import UIKit

nonisolated enum ImageLoaderError: LocalizedError, Sendable {
    case unreadableImageData

    var errorDescription: String? {
        switch self {
        case .unreadableImageData:
            return "Couldn't read the selected photo. Please try another image."
        }
    }
}

enum ImageLoader {
    nonisolated static let maxPreviewPixelSize: CGFloat = 1600
    nonisolated static let maxThumbnailPixelSize: CGFloat = 240

    /// Decodes orientation-normalized preview and thumbnail proxies from raw image bytes
    /// off the main actor using ImageIO, detecting Apple Adaptive HDR Gain Maps and preparing
    /// a live 16-bit XDR preview when the source image is HDR.
    nonisolated static func loadPhoto(
        from data: Data,
        engine: FilmFilterEngine? = nil
    ) throws -> LoadedPhoto {
        let sourceOptions: [CFString: Any] = [
            kCGImageSourceShouldCache: false
        ]

        guard let imageSource = CGImageSourceCreateWithData(data as CFData, sourceOptions as CFDictionary) else {
            throw ImageLoaderError.unreadableImageData
        }

        let originalSize = extractOrientedPixelSize(from: imageSource)

        guard let previewCGImage = makeThumbnail(from: imageSource, maxPixelSize: maxPreviewPixelSize),
              let thumbCGImage = makeThumbnail(from: imageSource, maxPixelSize: maxThumbnailPixelSize) else {
            throw ImageLoaderError.unreadableImageData
        }

        let previewImage = UIImage(cgImage: previewCGImage, scale: 1.0, orientation: .up)
        let thumbnailSourceImage = UIImage(cgImage: thumbCGImage, scale: 1.0, orientation: .up)
        let resolvedOriginalSize = originalSize ?? CGSize(width: previewCGImage.width, height: previewCGImage.height)

        let hasHDR = detectHDR(in: data)
        let hdrPreview: UIImage?
        if hasHDR, let engine {
            hdrPreview = engine.renderOriginalHDRPreview(from: previewImage, originalHDRData: data)
        } else {
            hdrPreview = nil
        }

        return LoadedPhoto(
            originalData: data,
            previewImage: previewImage,
            originalHDRPreviewImage: hdrPreview,
            thumbnailSourceImage: thumbnailSourceImage,
            originalPixelSize: resolvedOriginalSize,
            isHDR: hasHDR
        )
    }

    nonisolated private static func detectHDR(in data: Data) -> Bool {
        if let gainMap = CIImage(
            data: data,
            options: [.applyOrientationProperty: true, .auxiliaryHDRGainMap: true]
        ), !gainMap.extent.isEmpty {
            return true
        }

        if #available(iOS 18.0, *),
           let expanded = CIImage(
               data: data,
               options: [.applyOrientationProperty: true, .expandToHDR: true]
           ), expanded.contentHeadroom > 1.05 {
            return true
        }

        return false
    }

    nonisolated private static func makeThumbnail(from source: CGImageSource, maxPixelSize: CGFloat) -> CGImage? {
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceShouldCacheImmediately: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixelSize
        ]
        return CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary)
    }

    nonisolated private static func extractOrientedPixelSize(from source: CGImageSource) -> CGSize? {
        guard let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
              let width = properties[kCGImagePropertyPixelWidth] as? CGFloat,
              let height = properties[kCGImagePropertyPixelHeight] as? CGFloat,
              width > 0, height > 0 else {
            return nil
        }

        let orientationRaw = properties[kCGImagePropertyOrientation] as? UInt32 ?? 1
        let isSideways = (5...8).contains(orientationRaw)
        return isSideways ? CGSize(width: height, height: width) : CGSize(width: width, height: height)
    }
}
