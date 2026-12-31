import SwiftUI

/// The colors of the app, for the light and the dark appearance.
enum Theme {
    static let blue = Color(light: 0x4672BE, dark: 0x5B8AD8)
    /// Brighter, for what creates the files.
    static let action = Color(light: 0x3478F6, dark: 0x3F82F7)
    static let teal = Color(light: 0x3C96A0, dark: 0x4DAFB9)
    static let purple = Color(light: 0x8560C4, dark: 0x9F7EDB)
    static let orange = Color(light: 0xDB9440, dark: 0xE8A85C)
    static let pink = Color(light: 0xD96287, dark: 0xE77F9F)
    static let green = Color(light: 0x52A86E, dark: 0x68C085)
    static let red = Color(light: 0xD04A45, dark: 0xF0716B)

    static let checkerLight = Color(light: 0xFFFFFF, dark: 0x4A4D52)
    static let checkerDark = Color(light: 0xD9D9D9, dark: 0x3A3D42)

    static let card = Color(light: 0xFBFBFB, dark: 0x2A2D32)

    static let background = LinearGradient(
        colors: [Color(light: 0xF3F7FC, dark: 0x1D2025), Color(light: 0xF3F7F7, dark: 0x1C2122)],
        startPoint: .topLeading, endPoint: .bottomTrailing)
    static let accent = LinearGradient(colors: [blue, teal], startPoint: .topLeading, endPoint: .bottomTrailing)
}

extension Color {
    /// Takes colors such as 0xFF8000.
    init(light: UInt32, dark: UInt32) {
        self.init(nsColor: NSColor(name: nil) { appearance in
            let rgb = appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? dark : light
            func channel(_ shift: UInt32) -> CGFloat { CGFloat(rgb >> shift & 0xFF) / 255 }
            return NSColor(srgbRed: channel(16), green: channel(8), blue: channel(0), alpha: 1)
        })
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
    var color: Color {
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
