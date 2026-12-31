import AppKit
import Observation

/// The state of the window: the chosen image, and what to create from it.
@MainActor
@Observable
final class ForgeModel {
    /// An image that was opened, with the sizes that the window shows.
    struct OpenedImage: Sendable {
        let source: SourceImage
        let preview: RenderedIcon
        /// Smallest first.
        let sizes: [RenderedIcon]
        let icns: RenderedIcon
        let icnsWithMargin: RenderedIcon
    }

    /// For 260 pt on a Retina display.
    nonisolated static let previewSize = 520
    /// For 128 pt on a Retina display.
    nonisolated static let icnsPreviewSize = 256
    nonisolated static let shownSizes = [16, 24, 32, 48, 64]

    private(set) var image: OpenedImage?
    private(set) var selectedFormats: Set<IconFormat> = []
    /// Whether ICNS files get a margin, as macOS icons usually have. Kept for the next image.
    var addsMargin = false {
        didSet { exportedFiles = [] }
    }
    private(set) var isExporting = false
    /// The files of the last export of this image, with the current options.
    private(set) var exportedFiles: [URL] = []
    var errorMessage: String?

    @ObservationIgnored private let panels: FilePanels
    /// Counts the files that were opened, so that a slow one can't replace a later one.
    @ObservationIgnored private var openCount = 0

    init(panels: FilePanels = .system) {
        self.panels = panels
    }

    var availableFormats: Set<IconFormat> { image?.source.availableFormats ?? [] }
    /// How the ICNS file will look. Nil if it can't be created.
    var icnsPreview: RenderedIcon? {
        guard availableFormats.contains(.icns) else { return nil }
        return addsMargin ? image?.icnsWithMargin : image?.icns
    }
    var canExport: Bool { !selectedFormats.isEmpty && !isExporting }

    func chooseImage() async {
        guard let url = panels.chooseImage() else { return }
        await open(url)
    }

    /// Keeps the current image if the new one can't be opened.
    func open(_ url: URL) async {
        openCount += 1
        let number = openCount
        let result = await Task.detached(priority: .userInitiated) {
            Result {
                let source = try ImageLoader.load(url)
                let renderer = try IconRenderer(source)
                return try OpenedImage(source: source, preview: renderer.icon(size: Self.previewSize),
                                       sizes: renderer.icons(sizes: Self.shownSizes),
                                       icns: renderer.icon(size: Self.icnsPreviewSize),
                                       icnsWithMargin: renderer.icon(size: Self.icnsPreviewSize, addsMargin: true))
            }
        }.value
        guard number == openCount else { return }

        switch result {
        case .success(let opened):
            image = opened
            selectedFormats = opened.source.availableFormats
            exportedFiles = []
        case .failure(let error):
            errorMessage = error.localizedDescription
        }
    }

    func setFormat(_ format: IconFormat, isSelected: Bool) {
        guard availableFormats.contains(format) else { return }
        if isSelected { selectedFormats.insert(format) } else { selectedFormats.remove(format) }
        exportedFiles = []
    }

    func export() async {
        guard canExport, let source = image?.source else { return }
        let selectedFormats = selectedFormats
        let addsMargin = addsMargin
        let formats = IconFormat.allCases.filter(selectedFormats.contains)
        guard let folder = panels.chooseFolder(source.url.deletingLastPathComponent()) else { return }
        let existing = formats.map { IconExporter.destination(for: $0, of: source, in: folder) }
            .filter { FileManager.default.fileExists(atPath: $0.path(percentEncoded: false)) }
        guard existing.isEmpty || panels.confirmReplacing(existing) else { return }

        isExporting = true
        defer { isExporting = false }
        let number = openCount
        let result = await Task.detached(priority: .userInitiated) {
            Result { try IconExporter.export(source, as: formats, to: folder, addsMargin: addsMargin) }
        }.value

        switch result {
        case .success(let files):
            // Another image may have been opened in the meantime, or the options may have changed.
            if number == openCount, selectedFormats == self.selectedFormats, addsMargin == self.addsMargin {
                exportedFiles = files
            }
        case .failure(let error):
            errorMessage = error.localizedDescription
        }
    }

    func showExportedFiles() {
        NSWorkspace.shared.activateFileViewerSelecting(exportedFiles)
    }
}
