import AppKit

/// Lets a running export finish before the app quits.
@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    let model = ForgeModel()

    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        guard let export = model.finishExport() else { return .terminateNow }
        Task {
            await export.value
            sender.reply(toApplicationShouldTerminate: true)
        }
        return .terminateLater
    }
}
