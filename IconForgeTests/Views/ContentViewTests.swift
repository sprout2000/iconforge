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
        let name = "\(language)-\(appearance == .aqua ? "light" : "dark")"
        #expect(view.fittingSize == ContentView.size)
        try saveSnapshot(of: view, as: "\(name)-empty.png")

        await model.open(try folder.write(TestImages.bitmap(width: 512, height: 512), as: "icon.png"))
        #expect(view.fittingSize == ContentView.size)
        try saveSnapshot(of: view, as: "\(name)-opened.png")
    }

    /// For looking at the window, such as after a run on GitHub. Only if `SNAPSHOT_FOLDER` is set.
    private func saveSnapshot(of view: NSView, as name: String) throws {
        guard let folder = ProcessInfo.processInfo.environment["SNAPSHOT_FOLDER"] else { return }
        view.frame.size = ContentView.size
        view.layoutSubtreeIfNeeded()
        let bitmap = try #require(NSBitmapImageRep(
            bitmapDataPlanes: nil, pixelsWide: Int(view.frame.width) * 2, pixelsHigh: Int(view.frame.height) * 2,
            bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
            colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0))
        bitmap.size = view.frame.size
        view.cacheDisplay(in: view.bounds, to: bitmap)
        let url = URL(filePath: folder, directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        try #require(bitmap.representation(using: .png, properties: [:])).write(to: url.appending(path: name))
    }
}
