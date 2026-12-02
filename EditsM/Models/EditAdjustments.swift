import Foundation

nonisolated enum AdjustmentTool: String, CaseIterable, Identifiable, Hashable, Sendable {
    case exposure
    case contrast
    case warmth
    case glitter

    var id: String { rawValue }

    var title: String {
        switch self {
        case .exposure:
            return "Exposure"
        case .contrast:
            return "Contrast"
        case .warmth:
            return "Warmth"
        case .glitter:
            return "Glitter"
        }
    }

    var systemImage: String {
        switch self {
        case .exposure:
            return "sun.max"
        case .contrast:
            return "circle.lefthalf.filled"
        case .warmth:
            return "thermometer.medium"
        case .glitter:
            return "sparkles"
        }
    }

    var range: ClosedRange<Double> {
        switch self {
        case .exposure:
            return -1.5...1.5
        case .contrast:
            return 0.8...1.25
        case .warmth:
            return -1.0...1.0
        case .glitter:
            return 0.0...1.0
        }
    }

    var defaultValue: Double {
        switch self {
        case .exposure:
            return 0.0
        case .contrast:
            return 1.0
        case .warmth:
            return 0.0
        case .glitter:
            return 0.0
        }
    }
}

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
    /// Additional 4-point optical glitter strength on small lights (`0.0...1.0`).
    var glitter: Double = 0.0
    /// Grain override offset (`-1.0...1.0`) added to the scaled preset grain.
    var grainOffset: Double = 0.0

    static let neutral = EditAdjustments()

    var hasToneAdjustments: Bool {
        abs(exposure) > 0.001
            || abs(contrast - 1.0) > 0.001
            || abs(warmth) > 0.001
            || abs(glitter) > 0.005
    }

    var hasGrainOverride: Bool {
        abs(grainOffset) > 0.005
    }

    var hasUserAdjustments: Bool {
        hasToneAdjustments || hasGrainOverride
    }

    var isDefault: Bool {
        abs(intensity - 1.0) < 0.001 && !hasUserAdjustments
    }

    var intensityPercentText: String {
        "\(Int((intensity * 100).rounded()))%"
    }

    func value(for tool: AdjustmentTool) -> Double {
        switch tool {
        case .exposure:
            return exposure
        case .contrast:
            return contrast
        case .warmth:
            return warmth
        case .glitter:
            return glitter
        }
    }

    mutating func setValue(_ newValue: Double, for tool: AdjustmentTool) {
        let clamped = min(max(newValue, tool.range.lowerBound), tool.range.upperBound)
        switch tool {
        case .exposure:
            exposure = clamped
        case .contrast:
            contrast = clamped
        case .warmth:
            warmth = clamped
        case .glitter:
            glitter = clamped
        }
    }

    func isModified(_ tool: AdjustmentTool) -> Bool {
        abs(value(for: tool) - tool.defaultValue) > 0.005
    }

    mutating func reset(_ tool: AdjustmentTool) {
        setValue(tool.defaultValue, for: tool)
    }

    mutating func resetFineTuneAdjustments() {
        exposure = 0.0
        contrast = 1.0
        warmth = 0.0
        glitter = 0.0
    }

    func formattedValue(for tool: AdjustmentTool) -> String {
        switch tool {
        case .exposure:
            if abs(exposure) < 0.005 { return "0.00 EV" }
            return String(format: "%+.2f EV", exposure)
        case .contrast:
            let deltaPercent = Int(((contrast - 1.0) * 400.0).rounded())
            if deltaPercent == 0 { return "0" }
            return String(format: "%+d", deltaPercent)
        case .warmth:
            let scaled = Int((warmth * 100.0).rounded())
            if scaled == 0 { return "0" }
            return String(format: "%+d", scaled)
        case .glitter:
            return "\(Int((glitter * 100.0).rounded()))%"
        }
    }
}
