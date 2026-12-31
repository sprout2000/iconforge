import SwiftUI

/// Lists what the app asks of an image, as long as none is open.
struct RequirementsCard: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Input requirements")
                .font(.system(size: 13, weight: .semibold))
                .accessibilityAddTraits(.isHeader)
            ForEach(Requirement.allCases) { requirement in
                RequirementRow(requirement: requirement)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .card()
    }
}

private struct RequirementRow: View {
    let requirement: Requirement

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: requirement.symbol)
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(requirement.symbolColor)
                .frame(width: 32, height: 32)
                .background(requirement.color.opacity(0.22), in: .rect(cornerRadius: 7))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 1) {
                Text(requirement.title)
                    .font(.system(size: 13, weight: .semibold))
                Text(requirement.explanation)
                    .font(.system(size: 10))
                    .foregroundStyle(.secondary)
            }
            .lineLimit(1)
            Spacer(minLength: 0)
        }
        .frame(height: 32)
        .accessibilityElement(children: .combine)
    }
}

private extension Requirement {
    var title: LocalizedStringKey {
        switch self {
        case .square: "Square"
        case .resolution: "1024 × 1024 px or larger"
        case .transparency: "Transparency recommended"
        case .colorSpace: "sRGB recommended"
        case .vector: "SVGs can have any size"
        }
    }

    var explanation: LocalizedStringKey {
        switch self {
        case .square: "The width and height must be the same"
        case .resolution: "For PNG. 256 px or larger is enough for ICO only"
        case .transparency: "A PNG with an alpha channel"
        case .colorSpace: "Other color spaces are converted to sRGB"
        case .vector: "Each size is drawn directly from the vectors"
        }
    }

    var symbol: String {
        switch self {
        case .square: "square"
        case .resolution: "ruler"
        case .transparency: "circle.lefthalf.filled"
        case .colorSpace: "paintpalette.fill"
        case .vector: "scribble.variable"
        }
    }

    var color: Shades {
        switch self {
        case .square: Theme.blue
        case .resolution: Theme.orange
        case .transparency: Theme.purple
        case .colorSpace: Theme.pink
        case .vector: Theme.green
        }
    }

    var symbolColor: Shades {
        switch self {
        case .square: Theme.blueText
        case .resolution: Theme.orangeText
        case .transparency: Theme.purpleText
        case .colorSpace: Theme.pinkText
        case .vector: Theme.greenText
        }
    }
}
