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

        // With every warning, and small previews of both formats.
        let png = try TestImages.bitmap(width: 2, height: 2).base64EncodedString()
        let svg = """
        <svg xmlns="http://www.w3.org/2000/svg" width="24" height="24">
        <rect width="9" height="9"/><image href="data:image/png;base64,\(png)"/><image href="a.png"/></svg>
        """
        await model.open(try folder.write(Data(svg.utf8), as: "icon.svg"))
        model.setMargin(true)
        let image = try #require(model.image)
        #expect(image.source.kind == .svg(.all))
        #expect(model.sizePreviews.count == 2)
        #expect(view.fittingSize == ContentView.size)

        // The window hides what doesn't fit, so the panel is measured alone. The rest is padding and the drop zone.
        let panel = NSHostingView(rootView: ImagePanel(model: model, image: image)
            .frame(width: ContentView.size.width - 360)
            .environment(\.locale, Locale(identifier: language)))
        #expect(panel.fittingSize.height <= ContentView.size.height - 40)
    }

    @Test(arguments: [(24, "24"), (0.5, "0.5"), (99.9996, "100"), (24.123456, "24.123"), (123_456, "123456"),
                      (1_234_567.8, "1234568")])
    func wholeNumbersAreNotRounded(side: Double, expected: String) {
        let separator = Locale.current.decimalSeparator ?? "."
        #expect(ImagePanel.text(for: side) == expected.replacingOccurrences(of: ".", with: separator))
    }
}
