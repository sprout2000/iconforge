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
    }

    nonisolated static let previewSize = 512
    nonisolated static let shownSizes = [16, 24, 32, 48, 64, 128]

    private(set) var image: OpenedImage?
    private(set) var selectedFormats: Set<IconFormat> = []
    private(set) var isExporting = false
    /// The files of the last export of this image, with the current formats.
    private(set) var exportedFiles: [URL] = []
    var errorMessage: String?

    @ObservationIgnored private let panels: FilePanels
    /// Counts the files that were opened, so that a slow one can't replace a later one.
    @ObservationIgnored private var openCount = 0

    init(panels: FilePanels = .system) {
        self.panels = panels
    }

    var availableFormats: Set<IconFormat> { image?.source.availableFormats ?? [] }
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
                var icons = try IconRenderer.render(source, sizes: Self.shownSizes + [Self.previewSize])
                let preview = icons.removeLast()
                return OpenedImage(source: source, preview: preview, sizes: icons)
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
        let formats = IconFormat.allCases.filter(selectedFormats.contains)
        guard let folder = panels.chooseFolder(source.url.deletingLastPathComponent()) else { return }
        let existing = formats.map { IconExporter.destination(for: $0, of: source, in: folder) }
            .filter { FileManager.default.fileExists(atPath: $0.path(percentEncoded: false)) }
        guard existing.isEmpty || panels.confirmReplacing(existing) else { return }

        isExporting = true
        defer { isExporting = false }
        let number = openCount
        let result = await Task.detached(priority: .userInitiated) {
            Result { try IconExporter.export(source, as: formats, to: folder) }
        }.value

        switch result {
        case .success(let files):
            // Another image may have been opened in the meantime.
            if number == openCount { exportedFiles = files }
        case .failure(let error):
            errorMessage = error.localizedDescription
        }
    }

    func showExportedFiles() {
        NSWorkspace.shared.activateFileViewerSelecting(exportedFiles)
    }
}
