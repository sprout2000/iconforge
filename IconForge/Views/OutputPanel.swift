import SwiftUI

/// Shows how the icon looks at small sizes, and creates the files.
struct OutputPanel: View {
    let model: ForgeModel
    let image: ForgeModel.OpenedImage

    var body: some View {
        HStack(spacing: 24) {
            if model.availableFormats.isEmpty {
                Label(reason, systemImage: "xmark.circle.fill")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(Theme.red)
                    .frame(maxWidth: .infinity)
            } else {
                SizePreviews(icons: image.sizes)
                    .frame(maxWidth: .infinity)
                Divider()
                controls
                    .frame(width: 210, alignment: .leading)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .card()
    }

    private var reason: LocalizedStringKey {
        image.source.isSquare ? "Use a PNG of 256 × 256 px or larger." : "Use an image with the same width and height."
    }

    private var controls: some View {
        VStack(alignment: .leading, spacing: 10) {
            ForEach(IconFormat.allCases) { format in
                Toggle(isOn: Binding(get: { model.selectedFormats.contains(format) },
                                     set: { model.setFormat(format, isSelected: $0) })) {
                    FormatBadge(format: format)
                }
                .disabled(!model.availableFormats.contains(format))
                .opacity(model.availableFormats.contains(format) ? 1 : 0.45)
            }
            Button {
                Task { await model.export() }
            } label: {
                Label("Export…", systemImage: "square.and.arrow.up")
            }
            .buttonStyle(ProminentButtonStyle())
            .disabled(!model.canExport)
            .padding(.top, 4)

            if !model.exportedFiles.isEmpty {
                HStack(spacing: 6) {
                    Label("Exported", systemImage: "checkmark.circle.fill")
                        .foregroundStyle(Theme.green)
                    Button("Show in Finder") { model.showExportedFiles() }
                        .buttonStyle(.link)
                }
                .font(.system(size: 11, weight: .medium))
            }
        }
    }
}

private struct SizePreviews: View {
    @Environment(\.displayScale) private var displayScale
    let icons: [RenderedIcon]

    var body: some View {
        HStack(alignment: .bottom, spacing: 18) {
            ForEach(icons.reversed(), id: \.size) { icon in
                VStack(spacing: 6) {
                    // One pixel of the icon for one of the display.
                    IconImage(icon: icon, side: CGFloat(icon.size) / displayScale)
                    Text(verbatim: "\(icon.size)")
                        .font(.system(size: 9).monospacedDigit())
                        .foregroundStyle(.secondary)
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Preview of the small sizes")
    }
}
