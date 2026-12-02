import CoreGraphics
import CoreImage
import CoreImage.CIFilterBuiltins
import CoreMedia
import Foundation
import ImageIO
import Metal
import UIKit

nonisolated struct EncodedPhotoExport: Sendable {
    let data: Data
    let fileExtension: String
    let isHDR: Bool
}

/// Metal-backed 16-bit wide-gamut (`RGBAh`, extended linear Display P3) Core Image engine
/// for analog film emulation with full Apple Adaptive HDR Gain Map preservation on photos
/// and 10-bit BT.2020 HDR preservation on videos.
nonisolated final class FilmFilterEngine: @unchecked Sendable {
    let ciContext: CIContext

    private let extendedLinearP3: CGColorSpace
    private let displayP3: CGColorSpace

    init() {
        let linearP3 = CGColorSpace(name: CGColorSpace.extendedLinearDisplayP3)
            ?? CGColorSpaceCreateDeviceRGB()
        let p3 = CGColorSpace(name: CGColorSpace.displayP3)
            ?? CGColorSpaceCreateDeviceRGB()

        self.extendedLinearP3 = linearP3
        self.displayP3 = p3

        let options: [CIContextOption: Any] = [
            .workingFormat: CIFormat.RGBAh,
            .workingColorSpace: linearP3,
            .cacheIntermediates: false,
            .highQualityDownsample: true
        ]

        if let metalDevice = MTLCreateSystemDefaultDevice() {
            self.ciContext = CIContext(mtlDevice: metalDevice, options: options)
        } else {
            self.ciContext = CIContext(options: options)
        }
    }

    /// Computes a deterministic 24fps cinema-cadence grain offset from a video frame's timestamp
    /// so motion-picture grain breathes at authentic 35mm film cadence instead of shaky 60Hz jitter.
    static func cinemaGrainSeedOffset(for time: CMTime) -> CGPoint {
        let timeSeconds = time.isNumeric ? max(0, time.seconds) : 0
        let cinemaFrame = floor(timeSeconds * 24.0)
        let seedX = (cinemaFrame * 137.0).truncatingRemainder(dividingBy: 4096.0)
        let seedY = (cinemaFrame * 293.0).truncatingRemainder(dividingBy: 4096.0)
        return CGPoint(x: seedX, y: seedY)
    }

    /// Renders a filtered `UIImage` from an orientation-normalized SDR proxy image.
    /// When `originalHDRData` is provided for an HDR photo, re-applies the original Apple
    /// HDR Gain Map and renders 16-bit half-float extended Display P3 so SwiftUI displays live HDR.
    func render(
        image: UIImage,
        recipe: FilmRecipe,
        adjustments: EditAdjustments = .neutral,
        originalHDRData: Data? = nil
    ) -> UIImage? {
        guard let baseCI = makeNormalizedCIImage(from: image) else {
            return nil
        }

        let gradedSDR = applyPipeline(to: baseCI, recipe: recipe, adjustments: adjustments)

        if #available(iOS 18.0, *),
           let hdrData = originalHDRData,
           let auxGainMap = extractHDRGainMap(from: hdrData) {
            let hdrPreview = gradedSDR.applyingGainMap(auxGainMap)
            if let cgImage = ciContext.createCGImage(
                hdrPreview,
                from: baseCI.extent,
                format: .RGBAh,
                colorSpace: extendedLinearP3
            ) {
                return UIImage(cgImage: cgImage, scale: image.scale, orientation: .up)
            }
        }

        guard let cgImage = ciContext.createCGImage(
            gradedSDR,
            from: baseCI.extent,
            format: .RGBA8,
            colorSpace: displayP3
        ) else {
            return nil
        }

        return UIImage(cgImage: cgImage, scale: image.scale, orientation: .up)
    }

    /// Renders an unmodified HDR preview `UIImage` for press-and-hold Original comparison on XDR displays.
    func renderOriginalHDRPreview(from sdrPreviewImage: UIImage, originalHDRData: Data) -> UIImage? {
        guard #available(iOS 18.0, *),
              let baseCI = makeNormalizedCIImage(from: sdrPreviewImage),
              let auxGainMap = extractHDRGainMap(from: originalHDRData) else {
            return nil
        }

        let hdrPreview = baseCI.applyingGainMap(auxGainMap)
        guard let cgImage = ciContext.createCGImage(
            hdrPreview,
            from: baseCI.extent,
            format: .RGBAh,
            colorSpace: extendedLinearP3
        ) else {
            return nil
        }

        return UIImage(cgImage: cgImage, scale: sdrPreviewImage.scale, orientation: .up)
    }

    /// Encodes the full-resolution edited photo directly from original bytes:
    /// - Preserves Apple's Adaptive HDR Gain Map in a Display P3 HEIC file when the source is HDR
    ///   (matching iOS Photos' built-in HDR editing behavior).
    /// - Encodes a high-quality Display P3 JPEG for standard SDR photos.
    func encodeFullResolutionPhoto(
        from originalData: Data,
        recipe: FilmRecipe,
        adjustments: EditAdjustments = .neutral,
        quality: Double = 0.94
    ) -> EncodedPhotoExport? {
        guard let rawSDR = CIImage(data: originalData, options: [.applyOrientationProperty: true]),
              !rawSDR.extent.isEmpty else {
            return nil
        }

        let normalizedSDR = normalizeOrigin(rawSDR)
        let gradedSDR = applyPipeline(to: normalizedSDR, recipe: recipe, adjustments: adjustments)
        let qualityKey = CIImageRepresentationOption(
            rawValue: kCGImageDestinationLossyCompressionQuality as String
        )

        // Path 1: Source has an embedded Apple HDR Gain Map (standard iPhone HDR HEIC / JPEG).
        if let auxGainMap = extractHDRGainMap(from: originalData) {
            let options: [CIImageRepresentationOption: Any] = [
                .hdrGainMapImage: auxGainMap,
                qualityKey: quality
            ]
            if let heicData = ciContext.heifRepresentation(
                of: gradedSDR,
                format: .RGBA8,
                colorSpace: displayP3,
                options: options
            ) {
                return EncodedPhotoExport(data: heicData, fileExtension: "heic", isHDR: true)
            }
        }

        // Path 2: Source is an HDR image without an Apple gain map (e.g. ISO gain-map / 10-bit PQ HEIC).
        if #available(iOS 18.0, *),
           let rawHDR = CIImage(
               data: originalData,
               options: [.applyOrientationProperty: true, .expandToHDR: true]
           ), rawHDR.contentHeadroom > 1.05 {
            let normalizedHDR = normalizeOrigin(rawHDR)
            let gradedHDR = applyHDRSplitPipeline(
                to: normalizedHDR,
                recipe: recipe,
                adjustments: adjustments,
                grainSeedOffset: .zero,
                isVideo: false
            )
            let options: [CIImageRepresentationOption: Any] = [
                .hdrImage: gradedHDR,
                qualityKey: quality
            ]
            if let heicData = ciContext.heifRepresentation(
                of: gradedSDR,
                format: .RGBA8,
                colorSpace: displayP3,
                options: options
            ) {
                return EncodedPhotoExport(data: heicData, fileExtension: "heic", isHDR: true)
            }
        }

        // Path 3: Standard SDR photo encoded in wide-gamut Display P3 JPEG.
        let jpegOptions: [CIImageRepresentationOption: Any] = [qualityKey: quality]
        guard let jpegData = ciContext.jpegRepresentation(
            of: gradedSDR,
            colorSpace: displayP3,
            options: jpegOptions
        ) else {
            return nil
        }

        return EncodedPhotoExport(data: jpegData, fileExtension: "jpg", isHDR: false)
    }

    /// Renders an extended-range 10-bit HDR video frame without clipping specular highlights > 1.0.
    /// Splits SDR `[0, 1]` for full tone-curve/grain grading and grades HDR excess `> 1.0` linearly
    /// so bright highlights retain full BT.2020 HLG/PQ headroom with the film stock's color character.
    func applyHDRVideoPipeline(
        to inputImage: CIImage,
        recipe: FilmRecipe,
        adjustments: EditAdjustments,
        grainSeedOffset: CGPoint
    ) -> CIImage {
        applyHDRSplitPipeline(
            to: inputImage,
            recipe: recipe,
            adjustments: adjustments,
            grainSeedOffset: grainSeedOffset,
            isVideo: true
        )
    }

    /// Builds the composable Core Image filter graph for a film recipe and user adjustments.
    /// Pass a 24fps `grainSeedOffset` and `isVideo: true` for calm, authentic 35mm motion-picture grain.
    func applyPipeline(
        to inputImage: CIImage,
        recipe: FilmRecipe,
        adjustments: EditAdjustments,
        grainSeedOffset: CGPoint = .zero,
        isVideo: Bool = false
    ) -> CIImage {
        let extent = inputImage.extent
        guard !extent.isEmpty else { return inputImage }

        let clampedIntensity = min(max(adjustments.intensity, 0.0), 1.0)
        var current = inputImage

        // 1. Apply the film stock recipe and cross-fade by intensity.
        if !recipe.isIdentity && clampedIntensity > 0.001 {
            let styled = applyRecipe(recipe, to: inputImage, extent: extent)
            if clampedIntensity < 0.999 {
                current = blend(base: inputImage, overlay: styled, amount: clampedIntensity, extent: extent)
            } else {
                current = styled
            }
        }

        // 2. Apply user fine-tune adjustments on top so they work cleanly even on Original.
        if abs(adjustments.exposure) > 0.001 {
            current = applyExposure(to: current, ev: adjustments.exposure)
        }

        if abs(adjustments.warmth) > 0.001 {
            current = applyTemperatureAndTint(
                to: current,
                temperatureShift: adjustments.warmth * 1400.0,
                tintShift: 0.0
            )
        }

        if abs(adjustments.contrast - 1.0) > 0.001 {
            current = applyColorControls(
                to: current,
                saturation: 1.0,
                contrast: adjustments.contrast,
                brightness: 0.0
            )
        }

        // 3. Apply perceptual dual-octave silver-halide grain last so contrast doesn't crush it.
        let rawGrain = min(max(recipe.grainAmount * clampedIntensity + adjustments.grainOffset, 0.0), 1.0)
        // Temporal motion amplifies perceived grain; calibrate video gently so it stays velvety, never shaky.
        let effectiveGrain = isVideo ? rawGrain * 0.72 : rawGrain
        if effectiveGrain > 0.001 {
            current = applyFilmGrain(
                to: current,
                amount: effectiveGrain,
                grainSize: recipe.grainSize,
                isMonochrome: recipe.isMonochrome && clampedIntensity > 0.5,
                extent: extent,
                seedOffset: grainSeedOffset
            )
        }

        return current.cropped(to: extent)
    }

    // MARK: - Non-Clamping HDR Split Pipeline

    private func applyHDRSplitPipeline(
        to inputImage: CIImage,
        recipe: FilmRecipe,
        adjustments: EditAdjustments,
        grainSeedOffset: CGPoint,
        isVideo: Bool
    ) -> CIImage {
        let extent = inputImage.extent
        guard !extent.isEmpty else { return inputImage }

        // 1. Separate SDR range [0, 1] from extended HDR headroom > 1.0.
        let clampSDR = CIFilter.colorClamp()
        clampSDR.inputImage = inputImage
        clampSDR.minComponents = CIVector(x: 0, y: 0, z: 0, w: 0)
        clampSDR.maxComponents = CIVector(x: 1, y: 1, z: 1, w: 1)
        let sdrBase = (clampSDR.outputImage ?? inputImage).cropped(to: extent)

        let subOne = CIFilter.colorMatrix()
        subOne.inputImage = inputImage
        subOne.rVector = CIVector(x: 1, y: 0, z: 0, w: 0)
        subOne.gVector = CIVector(x: 0, y: 1, z: 0, w: 0)
        subOne.bVector = CIVector(x: 0, y: 0, z: 1, w: 0)
        subOne.aVector = CIVector(x: 0, y: 0, z: 0, w: 1)
        subOne.biasVector = CIVector(x: -1, y: -1, z: -1, w: 0)

        let clampExcess = CIFilter.colorClamp()
        clampExcess.inputImage = subOne.outputImage ?? inputImage
        clampExcess.minComponents = CIVector(x: 0, y: 0, z: 0, w: 0)
        clampExcess.maxComponents = CIVector(x: 16, y: 16, z: 16, w: 1)
        let hdrExcess = (clampExcess.outputImage ?? inputImage).cropped(to: extent)

        // 2. Grade SDR [0, 1] with the complete analog film recipe + tone curve + grain.
        let gradedSDR = applyPipeline(
            to: sdrBase,
            recipe: recipe,
            adjustments: adjustments,
            grainSeedOffset: grainSeedOffset,
            isVideo: isVideo
        )

        // 3. Grade HDR specular excess (> 1.0) using strictly linear non-clamping stages
        //    so bright HDR highlights adopt the film's warmth/monochrome character without clipping.
        let gradedExcess = applyLinearHighlightGrade(
            to: hdrExcess,
            recipe: recipe,
            adjustments: adjustments,
            extent: extent
        )

        // 4. Recombine SDR + HDR excess and lock alpha = 1.0 so downstream encoders never divide by alpha = 2.
        let add = CIFilter.additionCompositing()
        add.inputImage = gradedExcess
        add.backgroundImage = gradedSDR
        return (add.outputImage ?? gradedSDR)
            .cropped(to: extent)
            .settingAlphaOne(in: extent)
    }

    private func applyLinearHighlightGrade(
        to excess: CIImage,
        recipe: FilmRecipe,
        adjustments: EditAdjustments,
        extent: CGRect
    ) -> CIImage {
        let clampedIntensity = min(max(adjustments.intensity, 0.0), 1.0)
        var current = excess

        if !recipe.isIdentity && clampedIntensity > 0.001 {
            var styled = excess

            if abs(recipe.exposureEV) > 0.001 {
                styled = applyExposure(to: styled, ev: recipe.exposureEV)
            }

            if abs(recipe.temperatureShift) > 0.001 || abs(recipe.tintShift) > 0.001 {
                styled = applyTemperatureAndTint(
                    to: styled,
                    temperatureShift: recipe.temperatureShift,
                    tintShift: recipe.tintShift
                )
            }

            if recipe.isMonochrome {
                styled = applyMonochrome(
                    to: styled,
                    weights: recipe.monochromeWeights,
                    bias: RGBTriplet(r: 0, g: 0, b: 0)
                )
            } else if recipe.colorMatrix != .identity {
                // Apply linear channel matrix without additive shadow bias so excess stays 0 on SDR pixels.
                let zeroBiasMatrix = ColorChannelMatrix(
                    rVector: recipe.colorMatrix.rVector,
                    gVector: recipe.colorMatrix.gVector,
                    bVector: recipe.colorMatrix.bVector,
                    bias: RGBTriplet(r: 0, g: 0, b: 0)
                )
                styled = applyColorMatrix(to: styled, matrix: zeroBiasMatrix)
            }

            if recipe.vignetteIntensity > 0.001 {
                styled = applyVignette(
                    to: styled,
                    intensity: recipe.vignetteIntensity,
                    radius: recipe.vignetteRadius
                )
            }

            if clampedIntensity < 0.999 {
                current = blend(base: excess, overlay: styled, amount: clampedIntensity, extent: extent)
            } else {
                current = styled
            }
        }

        if abs(adjustments.exposure) > 0.001 {
            current = applyExposure(to: current, ev: adjustments.exposure)
        }

        if abs(adjustments.warmth) > 0.001 {
            current = applyTemperatureAndTint(
                to: current,
                temperatureShift: adjustments.warmth * 1400.0,
                tintShift: 0.0
            )
        }

        let clampNonNegative = CIFilter.colorClamp()
        clampNonNegative.inputImage = current
        clampNonNegative.minComponents = CIVector(x: 0, y: 0, z: 0, w: 0)
        clampNonNegative.maxComponents = CIVector(x: 16, y: 16, z: 16, w: 1)
        return (clampNonNegative.outputImage ?? current).cropped(to: extent)
    }

    // MARK: - Recipe Stages

    private func applyRecipe(_ recipe: FilmRecipe, to inputImage: CIImage, extent: CGRect) -> CIImage {
        var image = inputImage

        if abs(recipe.exposureEV) > 0.001 {
            image = applyExposure(to: image, ev: recipe.exposureEV)
        }

        if abs(recipe.temperatureShift) > 0.001 || abs(recipe.tintShift) > 0.001 {
            image = applyTemperatureAndTint(
                to: image,
                temperatureShift: recipe.temperatureShift,
                tintShift: recipe.tintShift
            )
        }

        if abs(recipe.highlights - 1.0) > 0.001 || abs(recipe.shadows) > 0.001 {
            image = applyHighlightsAndShadows(
                to: image,
                highlights: recipe.highlights,
                shadows: recipe.shadows
            )
        }

        if recipe.toneCurve != .linear {
            image = applyToneCurve(to: image, curve: recipe.toneCurve)
        }

        if recipe.isMonochrome {
            image = applyMonochrome(
                to: image,
                weights: recipe.monochromeWeights,
                bias: recipe.monochromeBias
            )

            if abs(recipe.contrast - 1.0) > 0.001 || abs(recipe.brightness) > 0.001 {
                image = applyColorControls(
                    to: image,
                    saturation: 1.0,
                    contrast: recipe.contrast,
                    brightness: recipe.brightness
                )
            }
        } else {
            if recipe.colorMatrix != .identity {
                image = applyColorMatrix(to: image, matrix: recipe.colorMatrix)
            }

            if abs(recipe.saturation - 1.0) > 0.001
                || abs(recipe.contrast - 1.0) > 0.001
                || abs(recipe.brightness) > 0.001 {
                image = applyColorControls(
                    to: image,
                    saturation: recipe.saturation,
                    contrast: recipe.contrast,
                    brightness: recipe.brightness
                )
            }

            if abs(recipe.vibrance) > 0.001 {
                image = applyVibrance(to: image, amount: recipe.vibrance)
            }
        }

        if recipe.halationIntensity > 0.001 {
            image = applyHalation(
                to: image,
                intensity: recipe.halationIntensity,
                radiusFraction: recipe.halationRadiusFraction,
                warmth: recipe.halationWarmth,
                extent: extent
            )
        }

        if recipe.vignetteIntensity > 0.001 {
            image = applyVignette(
                to: image,
                intensity: recipe.vignetteIntensity,
                radius: recipe.vignetteRadius
            )
        }

        return image.cropped(to: extent)
    }

    // MARK: - Core Image Filter Primitives

    private func applyExposure(to image: CIImage, ev: Double) -> CIImage {
        let filter = CIFilter.exposureAdjust()
        filter.inputImage = image
        filter.ev = Float(ev)
        return filter.outputImage ?? image
    }

    private func applyTemperatureAndTint(
        to image: CIImage,
        temperatureShift: Double,
        tintShift: Double
    ) -> CIImage {
        let filter = CIFilter.temperatureAndTint()
        filter.inputImage = image
        filter.neutral = CIVector(x: 6500.0 + temperatureShift, y: tintShift)
        filter.targetNeutral = CIVector(x: 6500.0, y: 0.0)
        return filter.outputImage ?? image
    }

    private func applyHighlightsAndShadows(
        to image: CIImage,
        highlights: Double,
        shadows: Double
    ) -> CIImage {
        let filter = CIFilter.highlightShadowAdjust()
        filter.inputImage = image
        filter.highlightAmount = Float(highlights)
        filter.shadowAmount = Float(shadows)
        return filter.outputImage ?? image
    }

    private func applyToneCurve(to image: CIImage, curve: FilmToneCurve) -> CIImage {
        let filter = CIFilter.toneCurve()
        filter.inputImage = image
        filter.point0 = curve.p0.cgPoint
        filter.point1 = curve.p1.cgPoint
        filter.point2 = curve.p2.cgPoint
        filter.point3 = curve.p3.cgPoint
        filter.point4 = curve.p4.cgPoint
        return filter.outputImage ?? image
    }

    private func applyColorMatrix(to image: CIImage, matrix: ColorChannelMatrix) -> CIImage {
        let filter = CIFilter.colorMatrix()
        filter.inputImage = image
        filter.rVector = CIVector(x: matrix.rVector.r, y: matrix.rVector.g, z: matrix.rVector.b, w: 0)
        filter.gVector = CIVector(x: matrix.gVector.r, y: matrix.gVector.g, z: matrix.gVector.b, w: 0)
        filter.bVector = CIVector(x: matrix.bVector.r, y: matrix.bVector.g, z: matrix.bVector.b, w: 0)
        filter.aVector = CIVector(x: 0, y: 0, z: 0, w: 1)
        filter.biasVector = CIVector(x: matrix.bias.r, y: matrix.bias.g, z: matrix.bias.b, w: 0)
        return filter.outputImage ?? image
    }

    private func applyMonochrome(
        to image: CIImage,
        weights: RGBTriplet,
        bias: RGBTriplet
    ) -> CIImage {
        let vector = CIVector(x: weights.r, y: weights.g, z: weights.b, w: 0)
        let filter = CIFilter.colorMatrix()
        filter.inputImage = image
        filter.rVector = vector
        filter.gVector = vector
        filter.bVector = vector
        filter.aVector = CIVector(x: 0, y: 0, z: 0, w: 1)
        filter.biasVector = CIVector(x: bias.r, y: bias.g, z: bias.b, w: 0)
        return filter.outputImage ?? image
    }

    private func applyColorControls(
        to image: CIImage,
        saturation: Double,
        contrast: Double,
        brightness: Double
    ) -> CIImage {
        let filter = CIFilter.colorControls()
        filter.inputImage = image
        filter.saturation = Float(saturation)
        filter.contrast = Float(contrast)
        filter.brightness = Float(brightness)
        return filter.outputImage ?? image
    }

    private func applyVibrance(to image: CIImage, amount: Double) -> CIImage {
        let filter = CIFilter.vibrance()
        filter.inputImage = image
        filter.amount = Float(amount)
        return filter.outputImage ?? image
    }

    /// Isolates bright highlights and blooms a warm red-amber film-base halation halo around light sources.
    private func applyHalation(
        to image: CIImage,
        intensity: Double,
        radiusFraction: Double,
        warmth: Double,
        extent: CGRect
    ) -> CIImage {
        let threshold = 0.72
        let gain = 1.0 / (1.0 - threshold)
        let warm = min(max(warmth, 0.0), 1.0)

        let redGain = gain * (1.0 + 0.55 * warm) * intensity
        let greenGain = gain * (1.0 - 0.35 * warm) * intensity
        let blueGain = gain * (1.0 - 0.78 * warm) * intensity

        let isolateFilter = CIFilter.colorMatrix()
        isolateFilter.inputImage = image
        isolateFilter.rVector = CIVector(x: 1, y: 0, z: 0, w: 0)
        isolateFilter.gVector = CIVector(x: 0, y: 1, z: 0, w: 0)
        isolateFilter.bVector = CIVector(x: 0, y: 0, z: 1, w: 0)
        isolateFilter.aVector = CIVector(x: 0, y: 0, z: 0, w: 1)
        isolateFilter.biasVector = CIVector(x: -threshold, y: -threshold, z: -threshold, w: 0)

        let clampFilter = CIFilter.colorClamp()
        clampFilter.inputImage = isolateFilter.outputImage ?? image
        clampFilter.minComponents = CIVector(x: 0, y: 0, z: 0, w: 0)
        clampFilter.maxComponents = CIVector(x: 1, y: 1, z: 1, w: 1)

        let tintFilter = CIFilter.colorMatrix()
        tintFilter.inputImage = clampFilter.outputImage ?? image
        tintFilter.rVector = CIVector(x: redGain, y: 0, z: 0, w: 0)
        tintFilter.gVector = CIVector(x: 0, y: greenGain, z: 0, w: 0)
        tintFilter.bVector = CIVector(x: 0, y: 0, z: blueGain, w: 0)
        tintFilter.aVector = CIVector(x: 0, y: 0, z: 0, w: 1)
        tintFilter.biasVector = CIVector(x: 0, y: 0, z: 0, w: 0)

        let longestEdge = max(extent.width, extent.height)
        let blurRadius = max(2.0, longestEdge * radiusFraction)

        let blurFilter = CIFilter.gaussianBlur()
        blurFilter.inputImage = (tintFilter.outputImage ?? image).clampedToExtent()
        blurFilter.radius = Float(blurRadius)

        guard let halo = blurFilter.outputImage?.cropped(to: extent) else {
            return image
        }

        let screenBlend = CIFilter.screenBlendMode()
        screenBlend.inputImage = halo
        screenBlend.backgroundImage = image
        return screenBlend.outputImage?.cropped(to: extent) ?? image
    }

    /// Generates authentic dual-octave silver-halide film grain blended in perceptual sRGB space.
    private func applyFilmGrain(
        to image: CIImage,
        amount: Double,
        grainSize: Double,
        isMonochrome: Bool,
        extent: CGRect,
        seedOffset: CGPoint = .zero
    ) -> CIImage {
        let randomGenerator = CIFilter.randomGenerator()
        guard let rawNoise = randomGenerator.outputImage else {
            return image
        }

        let toSRGB = CIFilter.linearToSRGBToneCurve()
        toSRGB.inputImage = image
        guard let srgbImage = toSRGB.outputImage else {
            return image
        }

        let longestEdge = max(extent.width, extent.height)
        let baseScale = max(1.0, longestEdge / 1200.0) * max(0.65, grainSize)
        let clampedAmount = min(max(amount, 0.0), 1.0)
        let shaped = pow(clampedAmount, 1.15)
        let chroma = isMonochrome ? 0.0 : 0.14

        let fineScale = max(1.18, baseScale * 1.18)
        let fineGrain = makeGrainOctave(
            rawNoise: rawNoise,
            extent: extent,
            scale: fineScale,
            blurRadius: Float(0.42 * fineScale),
            spread: min(0.98, shaped * 0.88),
            chromaAmount: chroma,
            offset: seedOffset
        )

        let clumpScale = max(2.25, baseScale * 2.35)
        let clumpOffset = CGPoint(x: seedOffset.x + 719.0, y: seedOffset.y + 1237.0)
        let clumpGrain = makeGrainOctave(
            rawNoise: rawNoise,
            extent: extent,
            scale: clumpScale,
            blurRadius: Float(0.78 * clumpScale),
            spread: min(0.68, shaped * 0.46),
            chromaAmount: chroma * 0.75,
            offset: clumpOffset
        )

        let fineBlend = CIFilter.softLightBlendMode()
        fineBlend.inputImage = fineGrain
        fineBlend.backgroundImage = srgbImage
        let afterFine = fineBlend.outputImage?.cropped(to: extent) ?? srgbImage

        let clumpBlend = CIFilter.softLightBlendMode()
        clumpBlend.inputImage = clumpGrain
        clumpBlend.backgroundImage = afterFine
        let afterClump = clumpBlend.outputImage?.cropped(to: extent) ?? afterFine

        let toLinear = CIFilter.sRGBToneCurveToLinear()
        toLinear.inputImage = afterClump
        return (toLinear.outputImage ?? image).cropped(to: extent)
    }

    private func makeGrainOctave(
        rawNoise: CIImage,
        extent: CGRect,
        scale: CGFloat,
        blurRadius: Float,
        spread: Double,
        chromaAmount: Double,
        offset: CGPoint
    ) -> CIImage {
        let shifted = offset == .zero
            ? rawNoise
            : rawNoise.transformed(by: CGAffineTransform(translationX: offset.x, y: offset.y))

        let noiseExtent = CGRect(
            x: floor(extent.minX / scale) - 4,
            y: floor(extent.minY / scale) - 4,
            width: ceil(extent.width / scale) + 8,
            height: ceil(extent.height / scale) + 8
        )

        let opaqueNoise = shifted
            .cropped(to: noiseExtent)
            .settingAlphaOne(in: noiseExtent)

        let c = min(max(chromaAmount, 0.0), 0.30)
        let monoW = (1.0 - c) / 3.0
        let diagW = (monoW + c) * spread
        let offW = monoW * spread
        let neutralBias = 0.5 * (1.0 - spread)

        let matrix = CIFilter.colorMatrix()
        matrix.inputImage = opaqueNoise
        matrix.rVector = CIVector(x: diagW, y: offW, z: offW, w: 0)
        matrix.gVector = CIVector(x: offW, y: diagW, z: offW, w: 0)
        matrix.bVector = CIVector(x: offW, y: offW, z: diagW, w: 0)
        matrix.aVector = CIVector(x: 0, y: 0, z: 0, w: 0)
        matrix.biasVector = CIVector(x: neutralBias, y: neutralBias, z: neutralBias, w: 1)

        var grainImage = matrix.outputImage ?? opaqueNoise
        if scale > 1.001 {
            grainImage = grainImage.transformed(by: CGAffineTransform(scaleX: scale, y: scale))
        }

        if blurRadius > 0.05 {
            let blur = CIFilter.gaussianBlur()
            blur.inputImage = grainImage.clampedToExtent()
            blur.radius = blurRadius
            grainImage = blur.outputImage ?? grainImage
        }

        return grainImage.cropped(to: extent)
    }

    private func applyVignette(to image: CIImage, intensity: Double, radius: Double) -> CIImage {
        let filter = CIFilter.vignette()
        filter.inputImage = image
        filter.intensity = Float(intensity)
        filter.radius = Float(radius)
        return filter.outputImage ?? image
    }

    private func blend(base: CIImage, overlay: CIImage, amount: Double, extent: CGRect) -> CIImage {
        let dissolve = CIFilter.dissolveTransition()
        dissolve.inputImage = base
        dissolve.targetImage = overlay
        dissolve.time = Float(amount)
        return dissolve.outputImage?.cropped(to: extent) ?? overlay
    }

    // MARK: - Helpers

    private func extractHDRGainMap(from data: Data) -> CIImage? {
        guard let gainMap = CIImage(
            data: data,
            options: [.applyOrientationProperty: true, .auxiliaryHDRGainMap: true]
        ), !gainMap.extent.isEmpty else {
            return nil
        }
        return normalizeOrigin(gainMap)
    }

    private func makeNormalizedCIImage(from image: UIImage) -> CIImage? {
        if let cgImage = image.cgImage {
            return normalizeOrigin(CIImage(cgImage: cgImage))
        }
        if let ciImage = CIImage(image: image) {
            return normalizeOrigin(ciImage)
        }
        return nil
    }

    private func normalizeOrigin(_ image: CIImage) -> CIImage {
        let origin = image.extent.origin
        guard origin != .zero else { return image }
        return image.transformed(by: CGAffineTransform(translationX: -origin.x, y: -origin.y))
    }
}
