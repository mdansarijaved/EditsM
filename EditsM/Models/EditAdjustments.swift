import Foundation

/// User-controlled fine-tune overrides layered cleanly on top of the active film preset.
nonisolated struct EditAdjustments: Hashable, Sendable {
    /// Blend strength of the selected film preset (`0.0...1.0`).
    var intensity: Double = 1.0
    /// Exposure offset in EV (`-1.5...1.5`).
    var exposure: Double = 0.0
    /// Contrast multiplier (`0.8...1.25`).
    var contrast: Double = 1.0
    /// Warmth offset (`-1.0...1.0`), mapped to ±1400K white-balance shift.
    var warmth: Double = 0.0
    /// Grain override offset (`-0.5...0.5`) added to the scaled preset grain.
    var grainOffset: Double = 0.0

    static let neutral = EditAdjustments()

    var hasUserAdjustments: Bool {
        abs(exposure) > 0.001
            || abs(contrast - 1.0) > 0.001
            || abs(warmth) > 0.001
            || abs(grainOffset) > 0.001
    }

    var isDefault: Bool {
        abs(intensity - 1.0) < 0.001 && !hasUserAdjustments
    }
}
