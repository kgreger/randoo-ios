import CoreText
import SwiftUI
import UIKit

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
    /// Opening-hours state: open and closed.
    static let open = Color(hex: 0x7FD8A4)
    static let closed = Color(hex: 0xFF6F7D)
    /// The sheet colour without transparency, for bars content scrolls under.
    static let sheetSolid = Color(hex: 0x1E1632)

    static let coralHex = "#ff8f6b"
    static let coralHaloHex = "#ffd2c2"
    static let amberHex = "#ffbd6b"
    static let backgroundHex = "#17122a"

    /// Outfit (the web app's face, OFL) for titles and numbers; lists and
    /// body text stay in the system font.
    static func number(_ size: CGFloat, weight: Font.Weight = .semibold) -> Font {
        Font(Fonts.uiFont(size: size, weight: Fonts.axisValue(weight))).monospacedDigit()
    }

    static func title(_ size: CGFloat, weight: Font.Weight = .semibold) -> Font {
        Font(Fonts.uiFont(size: size, weight: Fonts.axisValue(weight)))
    }
}

enum Fonts {
    static let family = "Outfit"

    /// Registers the bundled variable font and puts it in the navigation bar
    /// titles. Call once at launch.
    static func setUp() {
        if let url = Bundle.main.url(forResource: "Outfit", withExtension: "woff2") {
            CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
        }
        let bar = UINavigationBar.appearance()
        bar.largeTitleTextAttributes = [.font: uiFont(size: 34, weight: 700)]
        bar.titleTextAttributes = [.font: uiFont(size: 17, weight: 600)]
    }

    /// SwiftUI's .weight() does not move a variable font's axis, so weights
    /// are set on the axis directly.
    static func axisValue(_ weight: Font.Weight) -> CGFloat {
        switch weight {
        case .ultraLight: 200
        case .thin: 100
        case .light: 300
        case .medium: 500
        case .semibold: 600
        case .bold: 700
        case .heavy: 800
        case .black: 900
        default: 400
        }
    }

    /// Outfit at a weight on its variation axis (100 to 900).
    static func uiFont(size: CGFloat, weight: CGFloat) -> UIFont {
        let wght = 0x7767_6874 // 'wght'
        let descriptor = UIFontDescriptor(fontAttributes: [
            .family: family,
            UIFontDescriptor.AttributeName(rawValue: kCTFontVariationAttribute as String): [wght: weight],
        ])
        let font = UIFont(descriptor: descriptor, size: size)
        return font.familyName == family ? font : .systemFont(ofSize: size, weight: .semibold)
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
