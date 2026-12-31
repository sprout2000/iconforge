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
    private(set) var addsMargin = false
    /// The files of the last export of this image, with the current options.
    private(set) var exportedFiles: [URL] = []
    var errorMessage: String?

    @ObservationIgnored private let panels: FilePanels
    /// The files that are being opened and may still replace the image, oldest first.
    private var openings: [UUID] = []
    private var exportTask: Task<[URL], any Error>?
    @ObservationIgnored private var isQuitting = false

    init(panels: FilePanels = .system) {
        self.panels = panels
    }

    var availableFormats: Set<IconFormat> { image?.source.availableFormats ?? [] }
    /// How the ICNS file will look. Nil if it can't be created.
    var icnsPreview: RenderedIcon? {
        guard availableFormats.contains(.icns) else { return nil }
        return addsMargin ? image?.icnsWithMargin : image?.icns
    }
    var isOpening: Bool { !openings.isEmpty }
    var isExporting: Bool { exportTask != nil }
    /// Not while another image is about to replace the current one.
    var canExport: Bool { !selectedFormats.isEmpty && !isExporting && !isOpening }

    func chooseImage() async {
        guard !isExporting, let url = panels.chooseImage() else { return }
        await open(url)
    }

    /// Keeps the current image if the new one can't be opened. Does nothing during an export.
    func open(_ url: URL) async {
        guard !isExporting else { return }
        let opening = UUID()
        openings.append(opening)
        let result = await Task.detached(priority: .userInitiated) {
            Result {
                let source = try ImageLoader.load(url)
                let renderer = try IconRenderer(source)
                let preview = try renderer.icon(size: Self.previewSize)
                if source.isVector, preview.isBlank { throw IconRenderer.RenderError.blank }
                return try OpenedImage(source: source, preview: preview,
                                       sizes: renderer.icons(sizes: Self.shownSizes),
                                       icns: renderer.icon(size: Self.icnsPreviewSize),
                                       icnsWithMargin: renderer.icon(size: Self.icnsPreviewSize, addsMargin: true))
            }
        }.value
        // A later file may have been faster.
        guard let index = openings.firstIndex(of: opening) else { return }

        switch result {
        case .success(let opened):
            openings.removeSubrange(...index)
            image = opened
            selectedFormats = opened.source.availableFormats
            exportedFiles = []
        case .failure(let error):
            openings.remove(at: index)
            errorMessage = error.localizedDescription
        }
    }

    func setFormat(_ format: IconFormat, isSelected: Bool) {
        guard availableFormats.contains(format), !isExporting else { return }
        if isSelected { selectedFormats.insert(format) } else { selectedFormats.remove(format) }
        exportedFiles = []
    }

    func setMargin(_ addsMargin: Bool) {
        guard !isExporting else { return }
        self.addsMargin = addsMargin
        exportedFiles = []
    }

    func export() async {
        guard canExport, let source = image?.source else { return }
        let addsMargin = addsMargin
        let formats = IconFormat.allCases.filter(selectedFormats.contains)
        guard let folder = panels.chooseFolder(source.url.deletingLastPathComponent()) else { return }
        do {
            let existing = try IconExporter.existingFiles(for: formats, of: source, in: folder)
            guard existing.isEmpty || panels.confirmReplacing(existing) else { return }

            exportedFiles = []
            let task = Task.detached(priority: .userInitiated) {
                try IconExporter.export(source, as: formats, to: folder, addsMargin: addsMargin, replacing: existing)
            }
            exportTask = task
            defer { exportTask = nil }
            exportedFiles = try await task.value
        } catch {
            // The window may already be closed, so `finishExport` shows the error then.
            if !isQuitting { errorMessage = error.localizedDescription }
        }
    }

    /// Call it before the app quits. Returns what to wait for if an export is running.
    func finishExport() -> Task<Void, Never>? {
        guard let exportTask else { return nil }
        // Right away, as the export may fail before the new task starts.
        isQuitting = true
        return Task {
            do {
                _ = try await exportTask.value
            } catch {
                panels.showError(error.localizedDescription)
            }
        }
    }

    func showExportedFiles() {
        exportedFiles = exportedFiles.filter {
            FileManager.default.fileExists(atPath: $0.path(percentEncoded: false))
        }
        guard !exportedFiles.isEmpty else {
            errorMessage = String(localized: "The saved files aren’t there anymore. They may have been moved or deleted.")
            return
        }
        NSWorkspace.shared.activateFileViewerSelecting(exportedFiles)
    }
}
