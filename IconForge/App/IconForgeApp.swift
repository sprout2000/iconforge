import SwiftUI

@main
struct IconForgeApp: App {
    @NSApplicationDelegateAdaptor private var delegate: AppDelegate

    private var model: ForgeModel { delegate.model }

    var body: some Scene {
        // The app quits when its only window is closed.
        Window("IconForge", id: "main") {
            ContentView(model: model)
        }
        .windowResizability(.contentSize)
        .commands {
            CommandGroup(replacing: .newItem) {
                Button("Open…") { Task { await model.chooseImage() } }
                    .keyboardShortcut("o")
                    .disabled(model.isExporting)
                Button("Convert and Save…") { Task { await model.export() } }
                    .keyboardShortcut("e")
                    .disabled(!model.canExport)
            }
        }
    }
}
