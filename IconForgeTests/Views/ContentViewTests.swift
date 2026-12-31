import AppKit
import SwiftUI
import Testing
@testable import IconForge

@MainActor
struct ContentViewTests {
    /// The window has a fixed size, so everything must fit into it.
    @Test(arguments: ["en", "ja"], [NSAppearance.Name.aqua, .darkAqua])
    func theContentFits(language: String, appearance: NSAppearance.Name) async throws {
        let folder = try TemporaryFolder()
        let model = ForgeModel()
        let view = NSHostingView(rootView: ContentView(model: model)
            .environment(\.locale, Locale(identifier: language)))
        view.appearance = NSAppearance(named: appearance)
        #expect(view.fittingSize == ContentView.size)

        await model.open(try folder.write(TestImages.bitmap(width: 512, height: 512), as: "icon.png"))
        #expect(view.fittingSize == ContentView.size)

        // With every warning.
        let png = try TestImages.bitmap(width: 1, height: 1).base64EncodedString()
        let svg = """
        <svg xmlns="http://www.w3.org/2000/svg" width="24" height="24">
        <rect width="9" height="9"/><image href="data:image/png;base64,\(png)"/><image href="a.png"/></svg>
        """
        await model.open(try folder.write(Data(svg.utf8), as: "icon.svg"))
        #expect(model.image?.source.kind == .svg(containsBitmap: true, missesImages: true))
        #expect(view.fittingSize == ContentView.size)
    }
}
