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
        let color = shades.color(for: name)
        return [color.redComponent, color.greenComponent, color.blueComponent]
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
            for color in [Theme.blue.fill, Theme.action, Theme.purple.fill] {
                #expect(contrast([1, 1, 1], components(of: color, in: name)) >= (isStrong ? 7 : 4.5))
            }
            for color in [Theme.teal, Theme.orange.fill, Theme.pink.fill, Theme.green.fill, Theme.red] {
                #expect(contrast([1, 1, 1], components(of: color, in: name)) >= (isStrong ? 4.5 : 3))
            }
        }
    }

    @Test func coloredTextIsReadable() {
        for (name, isStrong) in Self.appearances {
            let card = components(of: Theme.card, in: name)
            for tint in [Theme.blue, Theme.purple, Theme.orange, Theme.pink, Theme.green] {
                let text = components(of: tint.text, in: name)
                let tinted = zip(components(of: tint.fill, in: name), card).map {
                    $0 * Theme.tintOpacity + $1 * (1 - Theme.tintOpacity)
                }
                for background in [card, tinted] {
                    #expect(contrast(text, background) >= (isStrong ? 7 : 4.5))
                }
            }
        }
    }
}
