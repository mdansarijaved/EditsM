import Foundation

/// Curated collection of Kodak and classic analog film stock recipes.
nonisolated enum FilmFilterCatalog {
    static let allPresets: [FilmFilterPreset] = [
        .original,
        kodakPortra400,
        kodakGold200,
        kodakEktar100,
        kodakUltramax400,
        kodakTriX400,
        fujiVelvia50,
        fujiSuperia400,
        cineStill800T,
        ilfordHP5,
        polaroid600
    ]

    static func presets(for category: FilmCategory) -> [FilmFilterPreset] {
        guard category != .all else { return allPresets }
        return [.original] + allPresets.filter { !$0.isOriginal && $0.matches(category) }
    }

    // MARK: - Kodak Collection

    static let kodakPortra400 = FilmFilterPreset(
        id: "kodak_portra_400",
        name: "Portra 400",
        brandLine: "KODAK",
        codeBadge: "400",
        subtitle: "Warm skin tones, soft pastel highlights",
        categories: [.kodak],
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

    static let kodakGold200 = FilmFilterPreset(
        id: "kodak_gold_200",
        name: "Gold 200",
        brandLine: "KODAK",
        codeBadge: "200",
        subtitle: "Sunny golden warmth, nostalgic glow",
        categories: [.kodak],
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

    static let kodakEktar100 = FilmFilterPreset(
        id: "kodak_ektar_100",
        name: "Ektar 100",
        brandLine: "KODAK",
        codeBadge: "100",
        subtitle: "Vivid saturation, crisp fine grain",
        categories: [.kodak],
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

    static let kodakUltramax400 = FilmFilterPreset(
        id: "kodak_ultramax_400",
        name: "Ultramax",
        brandLine: "KODAK",
        codeBadge: "400",
        subtitle: "Warm punchy everyday consumer film",
        categories: [.kodak],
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

    static let kodakTriX400 = FilmFilterPreset(
        id: "kodak_trix_400",
        name: "Tri-X 400",
        brandLine: "KODAK",
        codeBadge: "B&W",
        subtitle: "Iconic high-contrast silver grain B&W",
        categories: [.kodak, .blackAndWhite],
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

    static let fujiVelvia50 = FilmFilterPreset(
        id: "fuji_velvia_50",
        name: "Velvia 50",
        brandLine: "FUJIFILM",
        codeBadge: "50",
        subtitle: "Vivid slide film, lush greens & skies",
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

    static let fujiSuperia400 = FilmFilterPreset(
        id: "fuji_superia_400",
        name: "Superia 400",
        brandLine: "FUJIFILM",
        codeBadge: "400",
        subtitle: "Cool green shadows, analog everyday tone",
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

    static let cineStill800T = FilmFilterPreset(
        id: "cinestill_800t",
        name: "CineStill",
        brandLine: "CINESTILL",
        codeBadge: "800T",
        subtitle: "Tungsten teal shadows & warm halation",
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

    static let ilfordHP5 = FilmFilterPreset(
        id: "ilford_hp5",
        name: "Ilford HP5",
        brandLine: "ILFORD",
        codeBadge: "B&W",
        subtitle: "Smooth matte monochrome, wide latitude",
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

    static let polaroid600 = FilmFilterPreset(
        id: "polaroid_600",
        name: "Polaroid 600",
        brandLine: "POLAROID",
        codeBadge: "600",
        subtitle: "Instant vintage fade & creamy highlights",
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
