import AppKit
import Testing
@testable import IconForge

struct ThemeTests {
    private static let appearances: [(name: NSAppearance.Name, isStrong: Bool)] = [
        (.aqua, false), (.darkAqua, false),
        (.accessibilityHighContrastAqua, true), (.accessibilityHighContrastDarkAqua, true),
    ]

    /// The red, green, and blue parts.
    private func components(of shades: Shades, in name: NSAppearance.Name) -> [Double] {
        let rgb = shades.rgb(for: name)
        return [16, 8, 0].map { Double(rgb >> $0 & 0xFF) / 255 }
    }

    /// As in the Web Content Accessibility Guidelines.
    private func contrast(_ first: [Double], _ second: [Double]) -> Double {
        func luminance(_ color: [Double]) -> Double {
            let linear = color.map { $0 <= 0.04045 ? $0 / 12.92 : pow(($0 + 0.055) / 1.055, 2.4) }
            return 0.2126 * linear[0] + 0.7152 * linear[1] + 0.0722 * linear[2]
        }
        let values = [luminance(first), luminance(second)].sorted()
        return (values[1] + 0.05) / (values[0] + 0.05)
    }

    @Test func whiteIsReadableOnColors() {
        for (name, isStrong) in Self.appearances {
            for color in [Theme.blue, Theme.action, Theme.purple] {
                #expect(contrast([1, 1, 1], components(of: color, in: name)) >= (isStrong ? 7 : 4.5))
            }
            for color in [Theme.teal, Theme.orange, Theme.pink, Theme.green, Theme.red] {
                #expect(contrast([1, 1, 1], components(of: color, in: name)) >= (isStrong ? 4.5 : 3))
            }
        }
    }

    @Test func coloredTextIsReadable() {
        let pairs = [
            (Theme.blueText, Theme.blue), (Theme.purpleText, Theme.purple), (Theme.orangeText, Theme.orange),
            (Theme.pinkText, Theme.pink), (Theme.greenText, Theme.green),
        ]
        for (name, isStrong) in Self.appearances {
            let card = components(of: Theme.card, in: name)
            for (text, tint) in pairs {
                let text = components(of: text, in: name)
                let tinted = zip(components(of: tint, in: name), card).map { $0 * 0.22 + $1 * 0.78 }
                for background in [card, tinted] {
                    #expect(contrast(text, background) >= (isStrong ? 7 : 4.5))
                }
            }
        }
    }
}
