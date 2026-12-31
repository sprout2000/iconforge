import SwiftUI

/// Lists what the app asks of an image, and whether the opened one meets it.
struct RequirementsCard: View {
    let source: SourceImage?

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Input requirements")
                .font(.system(size: 12, weight: .semibold))
                .accessibilityAddTraits(.isHeader)
            ForEach(Requirement.allCases) { requirement in
                RequirementRow(requirement: requirement, status: source.map(requirement.status))
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .card()
    }
}

private struct RequirementRow: View {
    let requirement: Requirement
    /// Nil without an image.
    let status: Requirement.Status?

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: requirement.symbol)
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(requirement.color)
                .frame(width: 32, height: 32)
                .background(requirement.color.opacity(0.22), in: .rect(cornerRadius: 7))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 1) {
                Text(requirement.title)
                    .font(.system(size: 12, weight: .semibold))
                Text(requirement.explanation)
                    .font(.system(size: 9.5))
                    .foregroundStyle(.secondary)
            }
            .lineLimit(1)
            Spacer(minLength: 0)
            if let status {
                Image(systemName: status.symbol)
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(status.color)
                    .accessibilityLabel(Text(status.label))
                    .help(Text(status.label))
            }
        }
        .frame(height: 32)
        .opacity(status == .notApplicable ? 0.45 : 1)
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

    var color: Color {
        switch self {
        case .square: Theme.blue
        case .resolution: Theme.orange
        case .transparency: Theme.purple
        case .colorSpace: Theme.pink
        case .vector: Theme.green
        }
    }
}

private extension Requirement.Status {
    var symbol: String {
        switch self {
        case .satisfied: "checkmark.circle.fill"
        case .warning: "exclamationmark.triangle.fill"
        case .failed: "xmark.circle.fill"
        case .notApplicable: "minus"
        }
    }

    var color: Color {
        switch self {
        case .satisfied: Theme.green
        case .warning: Theme.orange
        case .failed: Theme.red
        case .notApplicable: .secondary
        }
    }

    var label: LocalizedStringKey {
        switch self {
        case .satisfied: "Met"
        case .warning: "Not met, but the image can be used"
        case .failed: "Not met"
        case .notApplicable: "Doesn’t apply to this image"
        }
    }
}
