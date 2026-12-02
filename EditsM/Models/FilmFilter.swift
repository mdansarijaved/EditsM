import CoreGraphics
import Foundation

nonisolated enum FilmCategory: String, CaseIterable, Identifiable, Hashable, Sendable {
    case all
    case gold
    case film
    case blackAndWhite

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .all:
            return "All"
        case .gold:
            return "Gold"
        case .film:
            return "Film"
        case .blackAndWhite:
            return "B&W"
        }
    }
}

nonisolated struct TonePoint: Hashable, Sendable {
    let x: Double
    let y: Double

    init(_ x: Double, _ y: Double) {
        self.x = x
        self.y = y
    }

    var cgPoint: CGPoint {
        CGPoint(x: x, y: y)
    }
}

/// 5-point characteristic film curve mapping shadows (p0) through highlights (p4).
nonisolated struct FilmToneCurve: Hashable, Sendable {
    let p0: TonePoint
    let p1: TonePoint
    let p2: TonePoint
    let p3: TonePoint
    let p4: TonePoint

    static let linear = FilmToneCurve(
        p0: TonePoint(0.0, 0.0),
        p1: TonePoint(0.25, 0.25),
        p2: TonePoint(0.5, 0.5),
        p3: TonePoint(0.75, 0.75),
        p4: TonePoint(1.0, 1.0)
    )
}

nonisolated struct RGBTriplet: Hashable, Sendable {
    let r: Double
    let g: Double
    let b: Double

    init(r: Double, g: Double, b: Double) {
        self.r = r
        self.g = g
        self.b = b
    }

    static let neutralLuminance = RGBTriplet(r: 0.299, g: 0.587, b: 0.114)
}

/// Linear RGB matrix with additive shadow/tint bias for authentic film dye shifts.
nonisolated struct ColorChannelMatrix: Hashable, Sendable {
    let rVector: RGBTriplet
    let gVector: RGBTriplet
    let bVector: RGBTriplet
    let bias: RGBTriplet

    init(
        rVector: RGBTriplet = RGBTriplet(r: 1, g: 0, b: 0),
        gVector: RGBTriplet = RGBTriplet(r: 0, g: 1, b: 0),
        bVector: RGBTriplet = RGBTriplet(r: 0, g: 0, b: 1),
        bias: RGBTriplet = RGBTriplet(r: 0, g: 0, b: 0)
    ) {
        self.rVector = rVector
        self.gVector = gVector
        self.bVector = bVector
        self.bias = bias
    }

    static let identity = ColorChannelMatrix()
}

/// Deterministic Core Image parameter recipe describing a Kodak or classic analog film stock.
nonisolated struct FilmRecipe: Hashable, Sendable {
    var exposureEV: Double = 0.0
    /// Positive warms the image (golden/amber), negative cools toward tungsten/cyan.
    var temperatureShift: Double = 0.0
    /// Positive shifts toward magenta/rose, negative shifts toward green.
    var tintShift: Double = 0.0
    var toneCurve: FilmToneCurve = .linear
    var saturation: Double = 1.0
    var vibrance: Double = 0.0
    var contrast: Double = 1.0
    var brightness: Double = 0.0
    /// `CIHighlightShadowAdjust` highlight amount (`1.0` = neutral, lower values gently roll off highlights).
    var highlights: Double = 1.0
    /// `CIHighlightShadowAdjust` shadow amount (`0.0` = neutral, positive lifts shadows).
    var shadows: Double = 0.0
    var colorMatrix: ColorChannelMatrix = .identity
    var isMonochrome: Bool = false
    var monochromeWeights: RGBTriplet = .neutralLuminance
    /// Subtle warm/cool selenium tint bias applied after monochrome conversion.
    var monochromeBias: RGBTriplet = RGBTriplet(r: 0, g: 0, b: 0)
    /// Highlight bloom / halation strength (`0.0...1.0`), e.g. CineStill 800T.
    var halationIntensity: Double = 0.0
    /// Halation radius expressed as a fraction of the image's longest edge (`0.008...0.03`).
    var halationRadiusFraction: Double = 0.014
    /// Warm amber-red tint applied to halation bloom highlights.
    var halationWarmth: Double = 0.35
    /// 4-point optical cross-star glitter strength on small bright point lights (`0.0...1.0`).
    var glitterIntensity: Double = 0.0
    /// Organic film grain strength (`0.0...1.0`).
    var grainAmount: Double = 0.0
    /// Relative grain particle coarseness (`0.6` ultra-fine, `1.0` medium 400-speed, `1.35` chunky).
    var grainSize: Double = 1.0
    /// Optical edge vignette intensity (`0.0...2.0`).
    var vignetteIntensity: Double = 0.0
    var vignetteRadius: Double = 1.6

    static let identity = FilmRecipe()

    var isIdentity: Bool {
        self == .identity
    }
}

nonisolated struct FilmFilterPreset: Identifiable, Hashable, Sendable {
    let id: String
    let name: String
    let brandLine: String
    let codeBadge: String
    let categories: [FilmCategory]
    let swatchHex: UInt32
    let recipe: FilmRecipe

    var isOriginal: Bool {
        recipe.isIdentity
    }

    func matches(_ category: FilmCategory) -> Bool {
        category == .all || categories.contains(category)
    }

    static let original = FilmFilterPreset(
        id: "original",
        name: "Original",
        brandLine: "RAW",
        codeBadge: "OFF",
        categories: [.all],
        swatchHex: 0x8E8E93,
        recipe: .identity
    )
}
