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
                Button("Open…") {
                    delegate.showWindow()
                    model.chooseImage()
                }
                .keyboardShortcut("o")
                .disabled(!model.canOpen)
                Button("Convert and Save…") {
                    delegate.showWindow()
                    model.export()
                }
                .keyboardShortcut("e")
                .disabled(!model.canExport)
            }
            // There is no help book to open.
            CommandGroup(replacing: .help) {}
        }
    }
}
