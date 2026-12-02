import Foundation

/// Curated collection of warm golden and classic analog film stock recipes
/// using App Store-safe stock identifiers.
nonisolated enum FilmFilterCatalog {
    static let allPresets: [FilmFilterPreset] = [
        .original,
        portrait400,
        sun200,
        vivid100,
        max400,
        noir400,
        glitter400,
        chrome50,
        daylight400,
        tungsten800T,
        silver400,
        instant600
    ]

    static func presets(for category: FilmCategory) -> [FilmFilterPreset] {
        guard category != .all else { return allPresets }
        return [.original] + allPresets.filter { !$0.isOriginal && $0.matches(category) }
    }

    // MARK: - Gold Series (Warm Daylight & Portrait Stocks)

    static let portrait400 = FilmFilterPreset(
        id: "gold_portrait_400",
        name: "Portrait 400",
        brandLine: "GOLD SERIES",
        codeBadge: "P400",
        categories: [.gold],
        swatchHex: 0xE6B87A,
        recipe: FilmRecipe(
            exposureEV: 0.08,
            temperatureShift: 360,
            tintShift: 4,
            toneCurve: FilmToneCurve(
                p0: TonePoint(0.0, 0.032),
                p1: TonePoint(0.25, 0.258),
                p2: TonePoint(0.50, 0.525),
                p3: TonePoint(0.75, 0.775),
                p4: TonePoint(1.0, 0.965)
            ),
            saturation: 0.93,
            vibrance: 0.14,
            contrast: 0.98,
            highlights: 0.90,
            shadows: 0.14,
            colorMatrix: ColorChannelMatrix(
                rVector: RGBTriplet(r: 1.02, g: 0.01, b: 0.0),
                gVector: RGBTriplet(r: 0.0, g: 1.00, b: 0.0),
                bVector: RGBTriplet(r: 0.0, g: 0.01, b: 0.95),
                bias: RGBTriplet(r: 0.008, g: 0.004, b: 0.0)
            ),
            grainAmount: 0.22,
            grainSize: 0.95,
            vignetteIntensity: 0.18,
            vignetteRadius: 1.7
        )
    )

    static let sun200 = FilmFilterPreset(
        id: "gold_sun_200",
        name: "Sun 200",
        brandLine: "GOLD SERIES",
        codeBadge: "G200",
        categories: [.gold],
        swatchHex: 0xF0B429,
        recipe: FilmRecipe(
            exposureEV: 0.05,
            temperatureShift: 720,
            tintShift: 3,
            toneCurve: FilmToneCurve(
                p0: TonePoint(0.0, 0.028),
                p1: TonePoint(0.25, 0.242),
                p2: TonePoint(0.50, 0.522),
                p3: TonePoint(0.75, 0.785),
                p4: TonePoint(1.0, 0.978)
            ),
            saturation: 1.12,
            vibrance: 0.10,
            contrast: 1.04,
            highlights: 0.95,
            shadows: 0.08,
            colorMatrix: ColorChannelMatrix(
                rVector: RGBTriplet(r: 1.05, g: 0.02, b: 0.0),
                gVector: RGBTriplet(r: 0.01, g: 1.01, b: 0.0),
                bVector: RGBTriplet(r: 0.0, g: 0.0, b: 0.89),
                bias: RGBTriplet(r: 0.012, g: 0.008, b: -0.004)
            ),
            halationIntensity: 0.12,
            halationRadiusFraction: 0.012,
            halationWarmth: 0.45,
            grainAmount: 0.26,
            grainSize: 0.95,
            vignetteIntensity: 0.28,
            vignetteRadius: 1.6
        )
    )

    static let vivid100 = FilmFilterPreset(
        id: "gold_vivid_100",
        name: "Vivid 100",
        brandLine: "GOLD SERIES",
        codeBadge: "E100",
        categories: [.gold],
        swatchHex: 0xE54D2E,
        recipe: FilmRecipe(
            exposureEV: 0.0,
            temperatureShift: 180,
            tintShift: 5,
            toneCurve: FilmToneCurve(
                p0: TonePoint(0.0, 0.006),
                p1: TonePoint(0.25, 0.215),
                p2: TonePoint(0.50, 0.508),
                p3: TonePoint(0.75, 0.798),
                p4: TonePoint(1.0, 1.0)
            ),
            saturation: 1.24,
            vibrance: 0.22,
            contrast: 1.08,
            colorMatrix: ColorChannelMatrix(
                rVector: RGBTriplet(r: 1.04, g: 0.0, b: 0.0),
                gVector: RGBTriplet(r: 0.0, g: 1.01, b: 0.0),
                bVector: RGBTriplet(r: 0.0, g: 0.0, b: 1.04),
                bias: RGBTriplet(r: 0.0, g: 0.0, b: 0.0)
            ),
            grainAmount: 0.12,
            grainSize: 0.68,
            vignetteIntensity: 0.22,
            vignetteRadius: 1.75
        )
    )

    static let max400 = FilmFilterPreset(
        id: "gold_max_400",
        name: "Max 400",
        brandLine: "GOLD SERIES",
        codeBadge: "U400",
        categories: [.gold],
        swatchHex: 0xF59E0B,
        recipe: FilmRecipe(
            exposureEV: 0.04,
            temperatureShift: 480,
            tintShift: -2,
            toneCurve: FilmToneCurve(
                p0: TonePoint(0.0, 0.036),
                p1: TonePoint(0.25, 0.246),
                p2: TonePoint(0.50, 0.520),
                p3: TonePoint(0.75, 0.782),
                p4: TonePoint(1.0, 0.972)
            ),
            saturation: 1.15,
            vibrance: 0.08,
            contrast: 1.05,
            shadows: 0.06,
            colorMatrix: ColorChannelMatrix(
                rVector: RGBTriplet(r: 1.03, g: 0.0, b: 0.0),
                gVector: RGBTriplet(r: 0.0, g: 1.01, b: 0.01),
                bVector: RGBTriplet(r: 0.0, g: 0.01, b: 0.96),
                bias: RGBTriplet(r: 0.005, g: 0.008, b: 0.012)
            ),
            grainAmount: 0.34,
            grainSize: 1.10,
            vignetteIntensity: 0.32,
            vignetteRadius: 1.55
        )
    )

    static let noir400 = FilmFilterPreset(
        id: "gold_noir_400",
        name: "Noir 400",
        brandLine: "GOLD SERIES",
        codeBadge: "TX400",
        categories: [.gold, .blackAndWhite],
        swatchHex: 0xD4D4D8,
        recipe: FilmRecipe(
            exposureEV: 0.02,
            toneCurve: FilmToneCurve(
                p0: TonePoint(0.0, 0.015),
                p1: TonePoint(0.25, 0.190),
                p2: TonePoint(0.50, 0.512),
                p3: TonePoint(0.75, 0.812),
                p4: TonePoint(1.0, 0.985)
            ),
            contrast: 1.14,
            isMonochrome: true,
            monochromeWeights: RGBTriplet(r: 0.36, g: 0.54, b: 0.10),
            monochromeBias: RGBTriplet(r: 0.0, g: 0.0, b: 0.0),
            grainAmount: 0.48,
            grainSize: 1.25,
            vignetteIntensity: 0.42,
            vignetteRadius: 1.5
        )
    )

    // MARK: - Classic Film Collection

    static let glitter400 = FilmFilterPreset(
        id: "film_glitter_400",
        name: "Glitter 400",
        brandLine: "STAR FILM",
        codeBadge: "STAR",
        categories: [.film],
        swatchHex: 0xF9DF8B,
        recipe: FilmRecipe(
            exposureEV: 0.04,
            temperatureShift: 240,
            tintShift: 6,
            toneCurve: FilmToneCurve(
                p0: TonePoint(0.0, 0.036),
                p1: TonePoint(0.25, 0.254),
                p2: TonePoint(0.50, 0.518),
                p3: TonePoint(0.75, 0.782),
                p4: TonePoint(1.0, 0.975)
            ),
            saturation: 1.04,
            vibrance: 0.14,
            contrast: 1.02,
            highlights: 0.94,
            shadows: 0.10,
            colorMatrix: ColorChannelMatrix(
                rVector: RGBTriplet(r: 1.02, g: 0.01, b: 0.0),
                gVector: RGBTriplet(r: 0.0, g: 1.00, b: 0.01),
                bVector: RGBTriplet(r: 0.01, g: 0.0, b: 0.99),
                bias: RGBTriplet(r: 0.008, g: 0.004, b: 0.010)
            ),
            halationIntensity: 0.14,
            halationRadiusFraction: 0.012,
            halationWarmth: 0.42,
            glitterIntensity: 0.85,
            grainAmount: 0.20,
            grainSize: 0.90,
            vignetteIntensity: 0.24,
            vignetteRadius: 1.65
        )
    )

    static let chrome50 = FilmFilterPreset(
        id: "film_chrome_50",
        name: "Chrome 50",
        brandLine: "SLIDE FILM",
        codeBadge: "V50",
        categories: [.film],
        swatchHex: 0x2EB872,
        recipe: FilmRecipe(
            exposureEV: -0.04,
            temperatureShift: -160,
            tintShift: 8,
            toneCurve: FilmToneCurve(
                p0: TonePoint(0.0, 0.0),
                p1: TonePoint(0.25, 0.205),
                p2: TonePoint(0.50, 0.510),
                p3: TonePoint(0.75, 0.812),
                p4: TonePoint(1.0, 1.0)
            ),
            saturation: 1.28,
            vibrance: 0.25,
            contrast: 1.09,
            colorMatrix: ColorChannelMatrix(
                rVector: RGBTriplet(r: 1.02, g: 0.0, b: 0.01),
                gVector: RGBTriplet(r: 0.0, g: 1.06, b: 0.0),
                bVector: RGBTriplet(r: 0.0, g: 0.01, b: 1.05),
                bias: RGBTriplet(r: 0.004, g: 0.0, b: 0.008)
            ),
            grainAmount: 0.10,
            grainSize: 0.65,
            vignetteIntensity: 0.26,
            vignetteRadius: 1.65
        )
    )

    static let daylight400 = FilmFilterPreset(
        id: "film_daylight_400",
        name: "Daylight 400",
        brandLine: "COLOR FILM",
        codeBadge: "S400",
        categories: [.film],
        swatchHex: 0x3BB273,
        recipe: FilmRecipe(
            exposureEV: 0.04,
            temperatureShift: -220,
            tintShift: -10,
            toneCurve: FilmToneCurve(
                p0: TonePoint(0.0, 0.035),
                p1: TonePoint(0.25, 0.252),
                p2: TonePoint(0.50, 0.515),
                p3: TonePoint(0.75, 0.770),
                p4: TonePoint(1.0, 0.965)
            ),
            saturation: 1.04,
            vibrance: 0.08,
            contrast: 1.02,
            shadows: 0.08,
            colorMatrix: ColorChannelMatrix(
                rVector: RGBTriplet(r: 0.99, g: 0.0, b: 0.01),
                gVector: RGBTriplet(r: 0.0, g: 1.03, b: 0.0),
                bVector: RGBTriplet(r: 0.0, g: 0.01, b: 1.01),
                bias: RGBTriplet(r: -0.004, g: 0.014, b: 0.008)
            ),
            grainAmount: 0.32,
            grainSize: 1.05,
            vignetteIntensity: 0.25,
            vignetteRadius: 1.6
        )
    )

    static let tungsten800T = FilmFilterPreset(
        id: "film_tungsten_800t",
        name: "Tungsten",
        brandLine: "CINE FILM",
        codeBadge: "800T",
        categories: [.film],
        swatchHex: 0x38BDF8,
        recipe: FilmRecipe(
            exposureEV: 0.0,
            temperatureShift: -1050,
            tintShift: -4,
            toneCurve: FilmToneCurve(
                p0: TonePoint(0.0, 0.025),
                p1: TonePoint(0.25, 0.230),
                p2: TonePoint(0.50, 0.502),
                p3: TonePoint(0.75, 0.790),
                p4: TonePoint(1.0, 0.980)
            ),
            saturation: 1.08,
            vibrance: 0.12,
            contrast: 1.06,
            colorMatrix: ColorChannelMatrix(
                rVector: RGBTriplet(r: 1.01, g: 0.0, b: 0.0),
                gVector: RGBTriplet(r: 0.0, g: 1.01, b: 0.01),
                bVector: RGBTriplet(r: 0.0, g: 0.02, b: 1.06),
                bias: RGBTriplet(r: -0.010, g: 0.010, b: 0.024)
            ),
            halationIntensity: 0.42,
            halationRadiusFraction: 0.018,
            halationWarmth: 0.92,
            grainAmount: 0.38,
            grainSize: 1.15,
            vignetteIntensity: 0.40,
            vignetteRadius: 1.5
        )
    )

    static let silver400 = FilmFilterPreset(
        id: "film_silver_400",
        name: "Silver 400",
        brandLine: "MONO FILM",
        codeBadge: "HP5",
        categories: [.film, .blackAndWhite],
        swatchHex: 0xA1A1AA,
        recipe: FilmRecipe(
            exposureEV: 0.05,
            toneCurve: FilmToneCurve(
                p0: TonePoint(0.0, 0.048),
                p1: TonePoint(0.25, 0.265),
                p2: TonePoint(0.50, 0.520),
                p3: TonePoint(0.75, 0.765),
                p4: TonePoint(1.0, 0.955)
            ),
            contrast: 0.98,
            highlights: 0.88,
            shadows: 0.18,
            isMonochrome: true,
            monochromeWeights: RGBTriplet(r: 0.28, g: 0.60, b: 0.12),
            monochromeBias: RGBTriplet(r: 0.006, g: 0.004, b: 0.0),
            grainAmount: 0.42,
            grainSize: 1.15,
            vignetteIntensity: 0.28,
            vignetteRadius: 1.65
        )
    )

    static let instant600 = FilmFilterPreset(
        id: "film_instant_600",
        name: "Instant 600",
        brandLine: "INSTANT",
        codeBadge: "I600",
        categories: [.film],
        swatchHex: 0xE8D5B7,
        recipe: FilmRecipe(
            exposureEV: 0.06,
            temperatureShift: 420,
            tintShift: -5,
            toneCurve: FilmToneCurve(
                p0: TonePoint(0.0, 0.078),
                p1: TonePoint(0.25, 0.285),
                p2: TonePoint(0.50, 0.525),
                p3: TonePoint(0.75, 0.755),
                p4: TonePoint(1.0, 0.935)
            ),
            saturation: 0.84,
            vibrance: -0.05,
            contrast: 0.95,
            highlights: 0.92,
            shadows: 0.14,
            colorMatrix: ColorChannelMatrix(
                rVector: RGBTriplet(r: 1.01, g: 0.02, b: 0.0),
                gVector: RGBTriplet(r: 0.01, g: 1.00, b: 0.01),
                bVector: RGBTriplet(r: 0.02, g: 0.02, b: 0.90),
                bias: RGBTriplet(r: 0.018, g: 0.016, b: 0.010)
            ),
            halationIntensity: 0.14,
            halationRadiusFraction: 0.014,
            halationWarmth: 0.30,
            grainAmount: 0.30,
            grainSize: 1.10,
            vignetteIntensity: 0.58,
            vignetteRadius: 1.45
        )
    )
}
