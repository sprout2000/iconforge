import SwiftUI

/// Describes the opened image, and creates the files from it.
struct ImagePanel: View {
    let model: ForgeModel
    let image: ForgeModel.OpenedImage

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(verbatim: image.source.url.lastPathComponent)
                .font(.system(size: 15, weight: .bold))
                .lineLimit(1)
                .truncationMode(.middle)
                .accessibilityAddTraits(.isHeader)
            details
                .font(.system(size: 13))
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .padding(.top, 4)
            ImageReport(source: image.source)
                .padding(.top, 15)
            Divider()
                .padding(.vertical, 16)
            FormatOptions(model: model)
            saving
                .padding(.top, 15)
            if !model.availableFormats.isEmpty {
                Divider()
                    .padding(.vertical, 16)
                IconPreviews(small: model.sizePreviews, icns: model.icnsPreview)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var details: Text {
        let source = image.source
        guard source.isVector else {
            return Text(verbatim: "PNG · \(Int(source.width)) × \(Int(source.height)) px")
        }
        let size = "\(Self.text(for: source.width)) × \(Self.text(for: source.height))"
        return Text("SVG · \(size) pt (vector)")
    }

    /// Has enough digits to tell why an image doesn't count as square, and doesn't round whole numbers.
    static func text(for side: Double) -> String {
        let wholeDigits = side < 1 ? 1 : Int(log10(side)) + 1
        return side.formatted(.number.grouping(.never).precision(.significantDigits(1...max(5, wholeDigits))))
    }

    private var saving: some View {
        HStack(spacing: 12) {
            Button {
                model.export()
            } label: {
                Label("Convert and Save…", systemImage: "arrow.down.doc")
            }
            .buttonStyle(ProminentButtonStyle(color: Theme.action))
            .disabled(!model.canExport)

            if !model.exportedFiles.isEmpty {
                HStack(spacing: 6) {
                    Label("Saved", systemImage: "checkmark.circle.fill")
                        .foregroundStyle(Theme.green.text)
                    Button("Show in Finder") { model.showExportedFiles() }
                        .buttonStyle(.link)
                }
                .font(.system(size: 11, weight: .medium))
            }
        }
    }
}

private struct FormatOptions: View {
    let model: ForgeModel

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            ForEach(IconFormat.allCases) { format in
                Toggle(isOn: Binding(get: { model.selectedFormats.contains(format) },
                                     set: { model.setFormat(format, isSelected: $0) })) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(verbatim: "\(format.name) (\(format.platform))")
                            .font(.system(size: 13))
                        SizesCaption(format: format)
                    }
                }
                .disabled(!model.availableFormats.contains(format))
            }
            Toggle(isOn: Binding(get: { model.addsMargin }, set: { model.setMargin($0) })) {
                Text("Add macOS-style margins to ICNS (artwork takes 824 of 1024 px)")
                    .font(.system(size: 12))
                    .lineLimit(1)
            }
            .disabled(!model.selectedFormats.contains(.icns))
            .padding(.leading, 22)
        }
        .toggleStyle(.checkbox)
        .disabled(model.isExporting)
        .tint(Theme.action)
    }
}

private struct SizesCaption: View {
    let format: IconFormat
    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        text
            .font(.system(size: 10))
            .foregroundStyle(isEnabled ? .secondary : .tertiary)
    }

    private var text: Text {
        switch format {
        case .ico: Text(verbatim: format.pixelSizes.map(String.init).joined(separator: ", ") + " px")
        case .icns: Text("16–1024 px (including @2x)")
        }
    }
}

/// Shows how the icon looks in the files.
private struct IconPreviews: View {
    let small: [ForgeModel.SizePreviews]
    let icns: RenderedIcon?

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Preview (small sizes at actual size)")
                .font(.system(size: 13, weight: .semibold))
                .accessibilityAddTraits(.isHeader)
            HStack(alignment: .bottom, spacing: 14) {
                smallSizes
                if let icns {
                    Divider()
                        .frame(height: 128)
                    VStack(spacing: 6) {
                        IconImage(icon: icns, side: 128)
                        caption(IconFormat.icns.name)
                    }
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Preview of the icon")
        }
    }

    /// A row for each format, above the sizes.
    private var smallSizes: some View {
        let sizes = Set(small.flatMap(\.icons).map(\.size)).sorted()
        return Grid(alignment: .bottom, horizontalSpacing: 14, verticalSpacing: 6) {
            ForEach(small, id: \.format) { previews in
                GridRow {
                    if small.count > 1 { caption(previews.format.name) }
                    ForEach(sizes, id: \.self) { size in
                        if let icon = previews.icons.first(where: { $0.size == size }) {
                            // One pixel of the icon for one point.
                            IconImage(icon: icon, side: CGFloat(size), interpolation: .none)
                        } else {
                            emptyCell
                        }
                    }
                }
            }
            GridRow {
                if small.count > 1 { emptyCell }
                ForEach(sizes, id: \.self) { caption("\($0)") }
            }
        }
    }

    private var emptyCell: some View { Color.clear.gridCellUnsizedAxes([.horizontal, .vertical]) }

    private func caption(_ text: String) -> some View {
        Text(verbatim: text)
            .font(.system(size: 10).monospacedDigit())
            .foregroundStyle(.secondary)
    }
}
