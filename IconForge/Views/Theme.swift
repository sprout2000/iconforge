import SwiftUI

/// The colors of the app, for the light and the dark appearance.
enum Theme {
    // Behind white text, with a contrast of at least 4.5:1, or 7:1 if the user wants more.
    static let blue = Shades(light: 0x4672BE, dark: 0x3B73D0, strongLight: 0x345895, strongDark: 0x2756A5)
    /// Brighter, for what creates the files.
    static let action = Shades(light: 0x226CF5, dark: 0x1E6CF6, strongLight: 0x094DCC, strongDark: 0x084FC9)
    static let purple = Shades(light: 0x8560C4, dark: 0x875ED2, strongLight: 0x6941AF, strongDark: 0x6A37C6)

    // Behind white symbols, with at least 3:1, or 4.5:1.
    static let teal = Shades(light: 0x3C96A0, dark: 0x429FA9, strongLight: 0x337F88, strongDark: 0x357F87)
    static let orange = Shades(light: 0xC77D26, dark: 0xD17F1E, strongLight: 0xA4671F, strongDark: 0xA76618)
    static let pink = Shades(light: 0xD96287, dark: 0xE36B90, strongLight: 0xD03D6B, strongDark: 0xD83165)
    static let green = Shades(light: 0x4D9D67, dark: 0x45A464, strongLight: 0x408255, strongDark: 0x378350)
    static let red = Shades(light: 0xD04A45, dark: 0xEF6660, strongLight: 0xCF443F, strongDark: 0xE52117)

    // For text and symbols on the background, also with a tint of the color above. At least 4.5:1, or 7:1.
    static let blueText = Shades(light: 0x355998, dark: 0xA8C1EA, strongLight: 0x233A63, strongDark: 0xFFFFFF)
    static let purpleText = Shades(light: 0x6A41B0, dark: 0xC9B7EB, strongLight: 0x462B74, strongDark: 0xFFFFFF)
    static let orangeText = Shades(light: 0x7E4F18, dark: 0xEBB472, strongLight: 0x523410, strongDark: 0xFFFFFF)
    static let pinkText = Shades(light: 0xA2274E, dark: 0xEFACC0, strongLight: 0x6B1A33, strongDark: 0xFFFFFF)
    static let greenText = Shades(light: 0x316442, dark: 0x88CE9F, strongLight: 0x20412B, strongDark: 0xFFFFFF)

    static let checkerLight = Color(light: 0xFFFFFF, dark: 0x4A4D52)
    static let checkerDark = Color(light: 0xD9D9D9, dark: 0x3A3D42)

    static let card = Shades(light: 0xFBFBFB, dark: 0x2A2D32)

    static let background = LinearGradient(
        colors: [Color(light: 0xF3F7FC, dark: 0x1D2025), Color(light: 0xF3F7F7, dark: 0x1C2122)],
        startPoint: .topLeading, endPoint: .bottomTrailing)
    static let accent = LinearGradient(colors: [blue.color, teal.color], startPoint: .topLeading, endPoint: .bottomTrailing)
}

/// A color for each appearance, such as 0xFF8000.
struct Shades: ShapeStyle {
    let light: UInt32
    let dark: UInt32
    /// For the system setting to increase the contrast.
    var strongLight: UInt32?
    var strongDark: UInt32?

    var color: Color {
        Color(nsColor: NSColor(name: nil) { appearance in
            let rgb = rgb(for: appearance.bestMatch(from: [
                .aqua, .darkAqua, .accessibilityHighContrastAqua, .accessibilityHighContrastDarkAqua,
            ]))
            func channel(_ shift: UInt32) -> CGFloat { CGFloat(rgb >> shift & 0xFF) / 255 }
            return NSColor(srgbRed: channel(16), green: channel(8), blue: channel(0), alpha: 1)
        })
    }

    func rgb(for appearance: NSAppearance.Name?) -> UInt32 {
        switch appearance {
        case .darkAqua: dark
        case .accessibilityHighContrastAqua: strongLight ?? light
        case .accessibilityHighContrastDarkAqua: strongDark ?? dark
        default: light
        }
    }

    func resolve(in environment: EnvironmentValues) -> Color { color }
}

extension Color {
    init(light: UInt32, dark: UInt32) { self = Shades(light: light, dark: dark).color }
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
    var color: Shades {
        switch self {
        case .ico: Theme.blue
        case .icns: Theme.purple
        }
    }

    var textColor: Shades {
        switch self {
        case .ico: Theme.blueText
        case .icns: Theme.purpleText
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
