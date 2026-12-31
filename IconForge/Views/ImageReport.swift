import SwiftUI

/// Says whether the opened image meets the requirements, and what that means for the icon.
struct ImageReport: View {
    let source: SourceImage

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            ForEach(Requirement.allCases) { requirement in
                if let status = requirement.status(for: source) {
                    row(requirement.message(for: status), status: status)
                }
            }
            if source.missesImages {
                row("The SVG uses an image from another file or a damaged one. A crossed red box may appear",
                    status: .warning)
            }
            if source.isVector {
                row(vectorNote, symbol: "info.circle.fill", color: Theme.action, label: "Note")
            }
        }
    }

    /// There are only previews if the image can become an icon.
    private var vectorNote: LocalizedStringKey {
        source.availableFormats.isEmpty
            ? "Some SVG features, such as filters, CSS, and web fonts, may not be drawn."
            : "Some SVG features, such as filters, CSS, and web fonts, may not be drawn. Check the preview below."
    }

    private func row(_ message: LocalizedStringKey, status: Requirement.Status) -> some View {
        row(message, symbol: status.symbol, color: status.color, label: status.label)
    }

    private func row(_ message: LocalizedStringKey, symbol: String, color: Shades,
                     label: LocalizedStringKey) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Image(systemName: symbol)
                .foregroundStyle(.white, color)
                .frame(width: 14)
                .accessibilityLabel(Text(label))
            Text(message)
                .fixedSize(horizontal: false, vertical: true)
        }
        .font(.system(size: 12))
        .accessibilityElement(children: .combine)
    }
}

private extension Requirement {
    func message(for status: Status) -> LocalizedStringKey {
        switch (self, status) {
        case (.square, .satisfied): "The image is square"
        case (.square, _): "The image isn’t square. The width and height must be the same"
        case (.resolution, .satisfied): "Large enough for ICO and ICNS"
        case (.resolution, .warning): "Large enough for ICO, but ICNS needs 1024 × 1024 px or larger"
        case (.resolution, .failed): "Too small. ICO needs 256 × 256 px or larger, and ICNS 1024 × 1024 px"
        case (.transparency, .satisfied): "The image has an alpha channel"
        case (.transparency, _): "Without an alpha channel, the background isn’t transparent"
        case (.colorSpace, .satisfied): "The colors are in sRGB"
        case (.colorSpace, _): "The colors are converted to sRGB"
        case (.vector, .warning): "The SVG contains a bitmap image, which may look blurry at large sizes"
        case (.vector, _): "As an SVG (vector), each size is drawn directly, without scaling it down"
        }
    }
}

private extension Requirement.Status {
    var symbol: String {
        switch self {
        case .satisfied: "checkmark.circle.fill"
        case .warning: "exclamationmark.circle.fill"
        case .failed: "xmark.circle.fill"
        }
    }

    var color: Shades {
        switch self {
        case .satisfied: Theme.green.fill
        case .warning: Theme.orange.fill
        case .failed: Theme.red
        }
    }

    var label: LocalizedStringKey {
        switch self {
        case .satisfied: "Met"
        case .warning: "Warning"
        case .failed: "Not met"
        }
    }
}
