import AppKit
import UniformTypeIdentifiers

/// The questions that the app asks with system dialogs. Tests replace the answers.
@MainActor
struct FilePanels {
    var chooseImage: @MainActor () -> URL?
    /// Starts in the given folder.
    var chooseFolder: @MainActor (URL) -> URL?
    var confirmReplacing: @MainActor ([URL]) -> Bool
    /// For errors that the window can't show.
    var showError: @MainActor (String) -> Void = { _ in }
    /// Brings the window back if it's in the Dock.
    var showWindow: @MainActor () -> Void = {}

    static let system = FilePanels(
        chooseImage: {
            let panel = NSOpenPanel()
            // Any file, as its name may be wrong. `ImageLoader` goes by the contents.
            panel.allowedContentTypes = [.data]
            return panel.runModal() == .OK ? panel.url : nil
        },
        chooseFolder: { folder in
            let panel = NSOpenPanel()
            panel.canChooseFiles = false
            panel.canChooseDirectories = true
            panel.canCreateDirectories = true
            panel.directoryURL = folder
            panel.message = String(localized: "Choose a folder for the icon files.")
            panel.prompt = String(localized: "Save")
            return panel.runModal() == .OK ? panel.url : nil
        },
        confirmReplacing: { files in
            let alert = NSAlert()
            alert.alertStyle = .warning
            alert.messageText = String(localized: "Replace the existing files?")
            alert.informativeText = files.map(\.lastPathComponent).joined(separator: "\n")
            alert.addButton(withTitle: String(localized: "Replace")).hasDestructiveAction = true
            alert.addButton(withTitle: String(localized: "Cancel"))
            return alert.runModal() == .alertFirstButtonReturn
        },
        showError: { message in
            let alert = NSAlert()
            alert.messageText = String(localized: "Something went wrong")
            alert.informativeText = message
            alert.runModal()
        },
        showWindow: {
            for window in NSApp.windows where window.isMiniaturized { window.deminiaturize(nil) }
        }
    )
}
