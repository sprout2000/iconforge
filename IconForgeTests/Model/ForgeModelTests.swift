import Foundation
import Testing
@testable import IconForge

@MainActor
struct ForgeModelTests {
    private let folder: TemporaryFolder

    init() throws { folder = try TemporaryFolder() }

    private func model(folder: URL? = nil, replaces: Bool = true) -> ForgeModel {
        ForgeModel(panels: FilePanels(chooseImage: { nil }, chooseFolder: { _ in folder },
                                      confirmReplacing: { _ in replaces }))
    }

    private func exists(_ name: String) -> Bool {
        FileManager.default.fileExists(atPath: folder.url.appending(path: name).path(percentEncoded: false))
    }

    @Test func openingAnImageSelectsWhatItAllows() async throws {
        let model = model()
        #expect(!model.canExport)
        await model.open(try folder.write(TestImages.bitmap(width: 512, height: 512), as: "small.png"))
        #expect(model.selectedFormats == [.ico])
        #expect(model.image?.preview.size == ForgeModel.previewSize)
        #expect(model.image?.sizes.map(\.size) == ForgeModel.shownSizes)

        model.setFormat(.icns, isSelected: true)
        #expect(model.selectedFormats == [.ico])
        model.setFormat(.ico, isSelected: false)
        #expect(!model.canExport)

        await model.open(try folder.write(TestImages.svg(), as: "icon.svg"))
        #expect(model.selectedFormats == [.ico, .icns])
    }

    @Test func aFailureKeepsTheImage() async throws {
        let model = model()
        await model.open(try folder.write(TestImages.svg(), as: "icon.svg"))
        await model.open(try folder.write(Data("Hello".utf8), as: "text.txt"))
        #expect(model.errorMessage == ImageLoader.LoadError.unsupported.localizedDescription)
        #expect(model.image?.source.url.lastPathComponent == "icon.svg")
    }

    @Test func theSelectedFormatsAreExported() async throws {
        let model = model(folder: folder.url)
        await model.open(try folder.write(TestImages.svg(), as: "icon.svg"))
        model.setFormat(.ico, isSelected: false)
        await model.export()
        #expect(model.exportedFiles.map(\.lastPathComponent) == ["icon.icns"])
        #expect(!model.isExporting)
        #expect(exists("icon.icns"))
        #expect(!exists("icon.ico"))
    }

    @Test func changingTheMarginNeedsANewExport() async throws {
        let model = model(folder: folder.url)
        await model.open(try folder.write(TestImages.svg(), as: "icon.svg"))
        await model.export()
        let file = folder.url.appending(path: "icon.icns")
        let plain = try Data(contentsOf: file)
        #expect(!model.exportedFiles.isEmpty)

        model.addsMargin = true
        #expect(model.exportedFiles.isEmpty)
        await model.export()
        #expect(try Data(contentsOf: file) != plain)
    }

    @Test(arguments: [true, false])
    func changingAnOptionDuringAnExportHidesItsResult(changesMargin: Bool) async throws {
        let model = model(folder: folder.url)
        await model.open(try folder.write(TestImages.svg(), as: "icon.svg"))
        let export = Task { await model.export() }
        while !model.isExporting { await Task.yield() }
        if changesMargin { model.addsMargin = true } else { model.setFormat(.ico, isSelected: false) }
        await export.value
        #expect(exists("icon.icns"))
        #expect(model.exportedFiles.isEmpty)
    }

    @Test func nothingIsReplacedWithoutConsent() async throws {
        let model = model(folder: folder.url, replaces: false)
        await model.open(try folder.write(TestImages.svg(), as: "icon.svg"))
        let existing = try folder.write(Data("old".utf8), as: "icon.ico")
        await model.export()
        #expect(model.exportedFiles.isEmpty)
        #expect(try Data(contentsOf: existing) == Data("old".utf8))
        #expect(!exists("icon.icns"))
    }

    @Test func aFailedExportIsReported() async throws {
        let model = model(folder: folder.url.appending(path: "missing"))
        await model.open(try folder.write(TestImages.svg(), as: "icon.svg"))
        await model.export()
        #expect(model.errorMessage != nil)
        #expect(model.exportedFiles.isEmpty)
        #expect(model.canExport)
    }
}
