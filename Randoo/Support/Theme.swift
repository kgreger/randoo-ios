import SwiftUI

extension Color {
    init(hex: UInt32, opacity: Double = 1) {
        self.init(.sRGB,
                  red: Double((hex >> 16) & 0xFF) / 255,
                  green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255,
                  opacity: opacity)
    }
}

enum Theme {
    static let background = Color(hex: 0x17122A)
    static let sheet = Color(.sRGB, red: 30 / 255, green: 22 / 255, blue: 50 / 255, opacity: 0.97)
    static let text = Color(hex: 0xF7F1EF)
    static let muted = Color(hex: 0xC6BCCE)
    static let faint = Color(hex: 0xA89BAB)
    static let coral = Color(hex: 0xFF8F6B)
    static let amber = Color(hex: 0xFFBD6B)
    static let onCoral = Color(hex: 0x241A30)
    static let row = Color(hex: 0x241B3A)
    /// The sheet colour without transparency, for bars content scrolls under.
    static let sheetSolid = Color(hex: 0x1E1632)

    static let coralHex = "#ff8f6b"
    static let coralHaloHex = "#ffd2c2"
    static let amberHex = "#ffbd6b"
    static let backgroundHex = "#17122a"

    /// Big numbers for distances (Outfit is planned, the rounded system face
    /// stands in until the font is bundled).
    static func number(_ size: CGFloat, weight: Font.Weight = .semibold) -> Font {
        .system(size: size, weight: weight, design: .rounded).monospacedDigit()
    }
}

/// Distances the way riders read them: metres below 1 km, otherwise km with
/// one decimal.
enum DistanceText {
    static func short(_ metres: Double) -> String {
        let m = abs(metres)
        if m < 1000 { return "\(Int((m / 10).rounded()) * 10) m" }
        return km(m) + " km"
    }

    static func km(_ metres: Double) -> String {
        (metres / 1000).formatted(.number.precision(.fractionLength(1)))
    }
}
