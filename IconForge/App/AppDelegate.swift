import AppKit

/// Lets a running export finish before the app quits.
@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    let model = ForgeModel()

    /// The menu also works while the window is in the Dock.
    func showWindow() {
        for window in NSApp.windows where window.isMiniaturized { window.deminiaturize(nil) }
    }

    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        guard let export = model.finishExport() else { return .terminateNow }
        Task {
            await export.value
            sender.reply(toApplicationShouldTerminate: true)
        }
        return .terminateLater
    }
}
