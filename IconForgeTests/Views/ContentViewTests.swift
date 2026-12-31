import AppKit
import SwiftUI
import Testing
@testable import IconForge

@MainActor
struct ContentViewTests {
    /// The window has a fixed size, so everything must fit into it.
    @Test(arguments: ["en", "ja"])
    func theContentFits(language: String) async throws {
        let folder = try TemporaryFolder()
        let model = ForgeModel()
        let view = NSHostingView(rootView: ContentView(model: model)
            .environment(\.locale, Locale(identifier: language)))
        #expect(view.fittingSize == ContentView.size)
        await model.open(try folder.write(TestImages.svg(), as: "icon.svg"))
        view.layoutSubtreeIfNeeded()
        #expect(view.fittingSize == ContentView.size)
    }
}
