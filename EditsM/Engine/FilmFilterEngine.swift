import CoreGraphics
import CoreImage
import CoreImage.CIFilterBuiltins
import Foundation
import Metal
import UIKit

/// Metal-backed Core Image rendering engine for Kodak and classic analog film emulation.
/// `CIContext` is immutable and thread-safe after initialization; each render builds fresh
/// stateless `CIFilter` nodes so previews, thumbnails, and exports can run concurrently off-main.
nonisolated final class FilmFilterEngine: @unchecked Sendable {
    let ciContext: CIContext

    init() {
        let options: [CIContextOption: Any] = [
            .cacheIntermediates: false,
            .highQualityDownsample: true
        ]

        if let metalDevice = MTLCreateSystemDefaultDevice() {
            self.ciContext = CIContext(mtlDevice: metalDevice, options: options)
        } else {
            self.ciContext = CIContext(options: options)
        }
    }

    /// Renders a filtered `UIImage` from an already orientation-normalized source image
    /// (such as the 1600px preview proxy or 240px filmstrip thumbnail proxy).
    func render(
        image: UIImage,
        recipe: FilmRecipe,
        adjustments: EditAdjustments = .neutral
    ) -> UIImage? {
        guard let baseCI = makeNormalizedCIImage(from: image) else {
            return nil
        }

        let outputCI = applyPipeline(to: baseCI, recipe: recipe, adjustments: adjustments)
        guard let cgImage = ciContext.createCGImage(outputCI, from: baseCI.extent) else {
            return nil
        }

        return UIImage(cgImage: cgImage, scale: image.scale, orientation: .up)
    }

    /// Renders the active film recipe onto the full-resolution source bytes, honoring EXIF orientation.
    func renderFullResolution(
        from originalData: Data,
        recipe: FilmRecipe,
        adjustments: EditAdjustments = .neutral
    ) -> UIImage? {
        guard let rawCI = CIImage(data: originalData, options: [.applyOrientationProperty: true]),
              !rawCI.extent.isEmpty else {
            return nil
        }

        let normalizedCI = normalizeOrigin(rawCI)
        let outputCI = applyPipeline(to: normalizedCI, recipe: recipe, adjustments: adjustments)
        guard let cgImage = ciContext.createCGImage(outputCI, from: normalizedCI.extent) else {
            return nil
        }

        return UIImage(cgImage: cgImage, scale: 1.0, orientation: .up)
    }

    /// Builds the composable Core Image filter graph for a film recipe and user adjustments.
    /// Pass a changing `grainSeedOffset` per video frame for living 35mm motion-picture grain.
    func applyPipeline(
        to inputImage: CIImage,
        recipe: FilmRecipe,
        adjustments: EditAdjustments,
        grainSeedOffset: CGPoint = .zero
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

        // 3. Apply resolution-independent organic film grain last so contrast doesn't crush it.
        let effectiveGrain = min(max(recipe.grainAmount * clampedIntensity + adjustments.grainOffset, 0.0), 1.0)
        if effectiveGrain > 0.001 {
            current = applyFilmGrain(
                to: current,
                amount: effectiveGrain,
                grainSize: recipe.grainSize,
                extent: extent,
                seedOffset: grainSeedOffset
            )
        }

        return current.cropped(to: extent)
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
        // Shifting `neutral` above 6500K warms toward golden/amber; below 6500K cools toward tungsten/cyan.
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

    /// Generates neutral-centered bell-curve silver-halide grain scaled to the image's resolution
    /// so thumbnails, previews, video frames, and full-res exports exhibit matching perceived grain texture.
    private func applyFilmGrain(
        to image: CIImage,
        amount: Double,
        grainSize: Double,
        extent: CGRect,
        seedOffset: CGPoint = .zero
    ) -> CIImage {
        let randomGenerator = CIFilter.randomGenerator()
        guard var rawNoise = randomGenerator.outputImage else {
            return image
        }

        if seedOffset != .zero {
            rawNoise = rawNoise.transformed(
                by: CGAffineTransform(translationX: seedOffset.x, y: seedOffset.y)
            )
        }

        let longestEdge = max(extent.width, extent.height)
        let particleScale = max(1.0, (longestEdge / 1400.0) * max(0.55, grainSize))

        // `CIRandomGenerator` emits random alpha values in [0, 1]. Force alpha = 1.0 before
        // `CIColorMatrix` so Core Image's internal unpremultiplication never divides RGB by tiny alphas.
        let noiseExtent = CGRect(
            x: floor(extent.minX / particleScale) - 1,
            y: floor(extent.minY / particleScale) - 1,
            width: ceil(extent.width / particleScale) + 2,
            height: ceil(extent.height / particleScale) + 2
        )
        let opaqueNoise = rawNoise
            .cropped(to: noiseExtent)
            .settingAlphaOne(in: noiseExtent)

        // Average all 3 independent RGB noise channels for an organic bell-shaped distribution
        // centered strictly at 0.5 linear gray so `CISoftLightBlendMode` preserves average brightness.
        let spread = min(max(amount, 0.0), 1.0) * 0.55
        let channelWeight = spread / 3.0
        let neutralBias = 0.5 * (1.0 - spread)

        let monoNoiseFilter = CIFilter.colorMatrix()
        monoNoiseFilter.inputImage = opaqueNoise
        let monoVector = CIVector(x: channelWeight, y: channelWeight, z: channelWeight, w: 0)
        monoNoiseFilter.rVector = monoVector
        monoNoiseFilter.gVector = monoVector
        monoNoiseFilter.bVector = monoVector
        monoNoiseFilter.aVector = CIVector(x: 0, y: 0, z: 0, w: 0)
        monoNoiseFilter.biasVector = CIVector(x: neutralBias, y: neutralBias, z: neutralBias, w: 1)

        guard var grainImage = monoNoiseFilter.outputImage else {
            return image
        }

        if particleScale > 1.01 {
            grainImage = grainImage.transformed(by: CGAffineTransform(scaleX: particleScale, y: particleScale))
        }

        let croppedGrain = grainImage.cropped(to: extent)

        let softLight = CIFilter.softLightBlendMode()
        softLight.inputImage = croppedGrain
        softLight.backgroundImage = image
        return softLight.outputImage?.cropped(to: extent) ?? image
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
