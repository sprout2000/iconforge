import SwiftUI

/// The colors of the app, for the light and the dark appearance.
enum Theme {
    /// White text on the fill, and the text color on the background, also with a tint of the fill, have a contrast
    /// of at least 4.5:1, or 7:1 if the user wants more. It's 3:1, or 4.5:1, for the fills behind white symbols.
    static let blue = Tint(
        fill: Shades(light: 0x4672BE, dark: 0x3B73D0, strongLight: 0x345895, strongDark: 0x2756A5),
        text: Shades(light: 0x355998, dark: 0xA8C1EA, strongLight: 0x233A63, strongDark: 0xFFFFFF))
    static let purple = Tint(
        fill: Shades(light: 0x8560C4, dark: 0x875ED2, strongLight: 0x6941AF, strongDark: 0x6A37C6),
        text: Shades(light: 0x6A41B0, dark: 0xC9B7EB, strongLight: 0x462B74, strongDark: 0xFFFFFF))
    /// Brighter, for what creates the files.
    static let action = Shades(light: 0x226CF5, dark: 0x1E6CF6, strongLight: 0x094DCC, strongDark: 0x084FC9)

    // The fills are only for symbols.
    static let orange = Tint(
        fill: Shades(light: 0xC77D26, dark: 0xD17F1E, strongLight: 0xA4671F, strongDark: 0xA76618),
        text: Shades(light: 0x7E4F18, dark: 0xEBB472, strongLight: 0x523410, strongDark: 0xFFFFFF))
    static let pink = Tint(
        fill: Shades(light: 0xD96287, dark: 0xE36B90, strongLight: 0xD03D6B, strongDark: 0xD83165),
        text: Shades(light: 0xA2274E, dark: 0xEFACC0, strongLight: 0x6B1A33, strongDark: 0xFFFFFF))
    static let green = Tint(
        fill: Shades(light: 0x4D9D67, dark: 0x45A464, strongLight: 0x408255, strongDark: 0x378350),
        text: Shades(light: 0x316442, dark: 0x88CE9F, strongLight: 0x20412B, strongDark: 0xFFFFFF))
    static let teal = Shades(light: 0x3C96A0, dark: 0x429FA9, strongLight: 0x337F88, strongDark: 0x357F87)
    static let red = Shades(light: 0xD04A45, dark: 0xEF6660, strongLight: 0xCF443F, strongDark: 0xE52117)

    static let checkerLight = Shades(light: 0xFFFFFF, dark: 0x4A4D52)
    static let checkerDark = Shades(light: 0xD9D9D9, dark: 0x3A3D42)

    static let card = Shades(light: 0xFBFBFB, dark: 0x2A2D32)
    /// Of a fill behind a symbol in its text color.
    static let tintOpacity = 0.22

    static let background = LinearGradient(
        colors: [Shades(light: 0xF3F7FC, dark: 0x1D2025).color, Shades(light: 0xF3F7F7, dark: 0x1C2122).color],
        startPoint: .topLeading, endPoint: .bottomTrailing)
    static let accent = LinearGradient(colors: [blue.fill.color, teal.color],
                                       startPoint: .topLeading, endPoint: .bottomTrailing)
}

/// A color for areas, and one for text that is readable on them.
struct Tint {
    let fill: Shades
    let text: Shades
}

/// A color for each appearance, such as 0xFF8000.
struct Shades: ShapeStyle {
    let color: Color
    private let rgb: @Sendable (NSAppearance.Name?) -> UInt32

    /// The strong ones are for the system setting to increase the contrast.
    init(light: UInt32, dark: UInt32, strongLight: UInt32? = nil, strongDark: UInt32? = nil) {
        let rgb = { @Sendable (appearance: NSAppearance.Name?) -> UInt32 in
            switch appearance {
            case .darkAqua: dark
            case .accessibilityHighContrastAqua: strongLight ?? light
            case .accessibilityHighContrastDarkAqua: strongDark ?? dark
            default: light
            }
        }
        self.rgb = rgb
        color = Color(nsColor: NSColor(name: nil) { appearance in
            Self.color(rgb(appearance.bestMatch(from: [
                .aqua, .darkAqua, .accessibilityHighContrastAqua, .accessibilityHighContrastDarkAqua,
            ])))
        })
    }

    func color(for appearance: NSAppearance.Name) -> NSColor { Self.color(rgb(appearance)) }

    func resolve(in environment: EnvironmentValues) -> Color { color }

    private static func color(_ rgb: UInt32) -> NSColor {
        func channel(_ shift: UInt32) -> CGFloat { CGFloat(rgb >> shift & 0xFF) / 255 }
        return NSColor(srgbRed: channel(16), green: channel(8), blue: channel(0), alpha: 1)
    }
}

extension View {
    func card() -> some View {
        background {
            RoundedRectangle(cornerRadius: 12)
                .fill(Theme.card)
                .shadow(color: .black.opacity(0.05), radius: 6, y: 2)
        }
    }
}

extension IconFormat {
    var tint: Tint {
        switch self {
        case .ico: Theme.blue
        case .icns: Theme.purple
        }
    }

    /// The same in every language.
    var name: String { rawValue.uppercased() }

    /// The same in every language.
    var platform: String {
        switch self {
        case .ico: "Windows"
        case .icns: "macOS"
        }
    }
}
