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
        let plain: Previews
        let withMargin: Previews
    }

    /// How the files will look.
    struct Previews: Equatable, Sendable {
        /// Smallest first.
        let sizes: [RenderedIcon]
        let icns: RenderedIcon
    }

    /// The small sizes that a file contains.
    struct SizePreviews: Equatable {
        let format: IconFormat
        /// Smallest first.
        let icons: [RenderedIcon]
    }

    /// Says which file couldn't be opened, as there may be several.
    private struct OpenError: LocalizedError {
        let file: String
        let cause: any Error

        var errorDescription: String? {
            let message = cause.localizedDescription
            // Errors from macOS often have the name.
            return message.contains(file) ? message : "\(file)\n\(message)"
        }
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
    /// The messages to show one after another, as an open one can't change.
    private var errorMessages: [String] = []
    var errorMessage: String? { errorMessages.first }

    @ObservationIgnored private let panels: FilePanels
    /// The files that are being opened and may still replace the image, oldest first.
    private var openings: [UUID] = []
    private var exportTask: Task<Void, Never>?
    @ObservationIgnored private var isQuitting = false
    /// Whether a system dialog is waiting for an answer.
    private var isAsking = false

    init(panels: FilePanels = .system) {
        self.panels = panels
    }

    var availableFormats: Set<IconFormat> { image?.source.availableFormats ?? [] }
    /// How the ICNS file will look. Nil if it can't be created.
    var icnsPreview: RenderedIcon? {
        availableFormats.contains(.icns) ? previews(of: .icns)?.icns : nil
    }
    /// The small sizes as in the files. Only has both formats if they look different.
    var sizePreviews: [SizePreviews] {
        let formats: [IconFormat] = switch selectedFormats {
        case [.icns]: [.icns]
        case [.ico, .icns] where addsMargin: [.ico, .icns]
        default: [.ico]
        }
        return formats.compactMap { format in
            previews(of: format).map { previews in
                SizePreviews(format: format, icons: previews.sizes.filter { format.pixelSizes.contains($0.size) })
            }
        }
    }
    private func previews(of format: IconFormat) -> Previews? {
        addsMargin && format.allowsMargin ? image?.withMargin : image?.plain
    }
    var isOpening: Bool { !openings.isEmpty }
    var isExporting: Bool { exportTask != nil }
    /// Not while another image is about to replace the current one.
    var canExport: Bool { !selectedFormats.isEmpty && !isExporting && !isOpening && !isShowingDialog }
    var canOpen: Bool { !isExporting && !isShowingDialog }
    private var isShowingDialog: Bool { isAsking || errorMessage != nil }

    /// Asks right away, as other tasks can't go on while a dialog is shown from within a task.
    @discardableResult
    func chooseImage() -> Task<Void, Never>? {
        guard canOpen, let url = ask(panels.chooseImage) else { return nil }
        // An earlier file may have failed meanwhile. The message would look as if it was about the new one.
        errorMessages = []
        return open { url }
    }

    func report(_ message: String) {
        errorMessages.append(message)
        // The commands wait until the message is closed, so it must be visible.
        panels.showWindow()
    }

    /// Goes on to the next message if there is one.
    func dismissError() {
        if !errorMessages.isEmpty { errorMessages.removeFirst() }
    }

    private func ask<Answer>(_ question: () -> Answer) -> Answer {
        panels.showWindow()
        isAsking = true
        defer { isAsking = false }
        return question()
    }

    func open(_ url: URL) async { await open { url }?.value }

    /// Keeps the current image if the new one can't be opened. Does nothing during an export or a dialog.
    /// The file may arrive later, but its turn counts from now. Returns what to wait for.
    @discardableResult
    func open(file: @escaping @Sendable () async throws -> URL) -> Task<Void, Never>? {
        guard !isExporting, !isAsking else { return nil }
        let opening = UUID()
        openings.append(opening)
        let loading = Task.detached(priority: .userInitiated) {
            let url = try await file()
            do { return try Self.load(url) } catch { throw OpenError(file: url.lastPathComponent, cause: error) }
        }
        return Task { finish(opening, with: await loading.result) }
    }

    private nonisolated static func load(_ url: URL) throws -> OpenedImage {
        let source = try ImageLoader.load(url)
        let renderer = try IconRenderer(source)
        let preview = try renderer.icon(size: previewSize)
        if source.isVector, preview.isBlank { throw ImageLoader.LoadError.blank }
        func previews(addsMargin: Bool) throws -> Previews {
            try Previews(sizes: renderer.icons(sizes: shownSizes, addsMargin: addsMargin),
                         icns: renderer.icon(size: icnsPreviewSize, addsMargin: addsMargin))
        }
        return try OpenedImage(source: source, preview: preview,
                               plain: previews(addsMargin: false), withMargin: previews(addsMargin: true))
    }

    private func finish(_ opening: UUID, with result: Result<OpenedImage, any Error>) {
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
            report(error.localizedDescription)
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

    /// Asks right away, like `chooseImage`. Returns what to wait for if an export starts.
    @discardableResult
    func export() -> Task<Void, Never>? {
        guard canExport, let source = image?.source else { return nil }
        let addsMargin = addsMargin
        let formats = IconFormat.allCases.filter(selectedFormats.contains)
        guard let folder = ask({ panels.chooseFolder(source.url.deletingLastPathComponent()) }) else { return nil }
        let existing: [URL]
        do {
            existing = try IconExporter.existingFiles(for: formats, of: source, in: folder)
        } catch {
            report(error.localizedDescription)
            return nil
        }
        guard existing.isEmpty || ask({ panels.confirmReplacing(existing) }) else { return nil }

        exportedFiles = []
        let task = Task.detached(priority: .userInitiated) {
            try IconExporter.export(source, as: formats, to: folder, addsMargin: addsMargin, replacing: existing)
        }
        let export = Task {
            defer { exportTask = nil }
            do {
                exportedFiles = try await task.value
            } catch {
                // The window may already be closed.
                if isQuitting {
                    panels.showError(error.localizedDescription)
                } else {
                    report(error.localizedDescription)
                }
            }
        }
        exportTask = export
        return export
    }

    /// Call it before the app quits. Returns what to wait for if an export is running.
    func finishExport() -> Task<Void, Never>? {
        guard let exportTask else { return nil }
        isQuitting = true
        return exportTask
    }

    func showExportedFiles() {
        exportedFiles = exportedFiles.filter {
            FileManager.default.fileExists(atPath: $0.path(percentEncoded: false))
        }
        guard !exportedFiles.isEmpty else {
            report(String(localized: "The saved files aren’t there anymore. They may have been moved or deleted."))
            return
        }
        NSWorkspace.shared.activateFileViewerSelecting(exportedFiles)
    }
}
