import SwiftUI

enum DarkroomTheme {
    static let canvasBackground = Color(red: 0.043, green: 0.043, blue: 0.051)
    static let surface = Color(red: 0.086, green: 0.086, blue: 0.102)
    static let surfaceElevated = Color(red: 0.125, green: 0.125, blue: 0.149)
    static let border = Color.white.opacity(0.09)

    static let textPrimary = Color(red: 0.961, green: 0.961, blue: 0.969)
    static let textSecondary = Color(red: 0.557, green: 0.557, blue: 0.576)

    /// Warm amber-gold inspired by classic Kodak 35mm canisters.
    static let accent = Color(red: 0.910, green: 0.659, blue: 0.220)
    static let accentSoft = Color(red: 0.910, green: 0.659, blue: 0.220).opacity(0.16)
    static let accentForeground = Color(red: 0.070, green: 0.060, blue: 0.040)

    static let monoBadgeFont = Font.system(size: 11, weight: .semibold, design: .monospaced)
    static let monoCaptionFont = Font.system(size: 12, weight: .medium, design: .monospaced)
}

extension Color {
    init(hex: UInt32, opacity: Double = 1.0) {
        let red = Double((hex >> 16) & 0xFF) / 255.0
        let green = Double((hex >> 8) & 0xFF) / 255.0
        let blue = Double(hex & 0xFF) / 255.0
        self.init(.sRGB, red: red, green: green, blue: blue, opacity: opacity)
    }
}
