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
        #expect(model.sizePreviews.map(\.format) == [.ico])
        #expect(model.sizePreviews.first?.icons.map(\.size) == ForgeModel.shownSizes)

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
        #expect(model.errorMessage == "text.txt\n\(ImageLoader.LoadError.unsupported.localizedDescription)")
        // Another one that fails doesn't hide the first message.
        await model.open(try folder.write(Data("<svg".utf8), as: "damaged.svg"))
        #expect(model.errorMessage?.hasPrefix("text.txt\n") == true)
        model.dismissError()
        #expect(model.errorMessage?.hasPrefix("damaged.svg\n") == true)
        model.dismissError()
        #expect(model.errorMessage == nil)
        #expect(model.image?.source.url.lastPathComponent == "icon.svg")
    }

    @Test func theSelectedFormatsAreExported() async throws {
        let model = model(folder: folder.url)
        await model.open(try folder.write(TestImages.svg(), as: "icon.svg"))
        model.setFormat(.ico, isSelected: false)
        await model.export()?.value
        #expect(model.exportedFiles.map(\.lastPathComponent) == ["icon.icns"])
        #expect(!model.isExporting)
        #expect(exists("icon.icns"))
        #expect(!exists("icon.ico"))
    }

    @Test func changingTheMarginNeedsANewExport() async throws {
        let model = model(folder: folder.url)
        await model.open(try folder.write(TestImages.svg(), as: "icon.svg"))
        await model.export()?.value
        let file = folder.url.appending(path: "icon.icns")
        let plain = try Data(contentsOf: file)
        #expect(!model.exportedFiles.isEmpty)

        model.setMargin(true)
        #expect(model.exportedFiles.isEmpty)
        await model.export()?.value
        #expect(try Data(contentsOf: file) != plain)
    }

    @Test func nothingChangesDuringAnExport() async throws {
        let model = model(folder: folder.url)
        await model.open(try folder.write(TestImages.svg(), as: "icon.svg"))
        let export = try #require(model.export())
        #expect(model.isExporting)
        model.setMargin(true)
        model.setFormat(.ico, isSelected: false)
        await model.open(try folder.write(TestImages.svg(), as: "other.svg"))
        await export.value
        #expect(!model.addsMargin)
        #expect(model.image?.source.url.lastPathComponent == "icon.svg")
        #expect(model.exportedFiles.map(\.lastPathComponent) == ["icon.ico", "icon.icns"])
    }

    @Test func nothingIsExportedWhileAnImageIsOpening() async throws {
        let model = model(folder: folder.url)
        await model.open(try folder.write(TestImages.svg(), as: "icon.svg"))
        let other = try folder.write(TestImages.svg(), as: "other.svg")
        let opening = Task { await model.open(other) }
        while !model.isOpening { await Task.yield() }
        #expect(!model.canExport)
        await opening.value
        #expect(model.canExport)
        #expect(model.image?.source.url == other)
    }

    /// As with dropped files.
    @Test func theLatestFileWinsEvenIfItArrivesFirst() async throws {
        let model = model(folder: folder.url)
        let first = try folder.write(TestImages.svg(), as: "first.svg")
        let second = try folder.write(TestImages.svg(), as: "second.svg")
        let (arrival, continuation) = AsyncStream<Void>.makeStream()
        let slow = try #require(model.open {
            for await _ in arrival {}
            return first
        })
        #expect(model.isOpening)
        await model.open(second)
        continuation.finish()
        await slow.value
        #expect(!model.isOpening)
        #expect(model.image?.source.url == second)
    }

    @Test func aFailureDoesNotStopAnEarlierImage() async throws {
        let model = model()
        let image = try folder.write(TestImages.bitmap(width: 2048, height: 2048), as: "large.png")
        let text = try folder.write(Data("Hello".utf8), as: "text.txt")
        let opening = Task { await model.open(image) }
        while !model.isOpening { await Task.yield() }
        await model.open(text)
        await opening.value
        #expect(model.errorMessage != nil)
        #expect(model.image?.source.url == image)
    }

    @Test func aFailedExportHidesTheEarlierResult() async throws {
        var destination = folder.url
        let model = ForgeModel(panels: FilePanels(chooseImage: { nil }, chooseFolder: { _ in destination },
                                                  confirmReplacing: { _ in true }))
        await model.open(try folder.write(TestImages.svg(), as: "icon.svg"))
        await model.export()?.value
        #expect(!model.exportedFiles.isEmpty)
        destination = folder.url.appending(path: "missing")
        await model.export()?.value
        #expect(model.exportedFiles.isEmpty)
    }

    @Test(arguments: [true, false])
    func quittingWaitsForTheExport(fails: Bool) async throws {
        let destination = fails ? folder.url.appending(path: "missing") : folder.url
        var errors: [String] = []
        let model = ForgeModel(panels: FilePanels(chooseImage: { nil }, chooseFolder: { _ in destination },
                                                  confirmReplacing: { _ in true }, showError: { errors.append($0) }))
        await model.open(try folder.write(TestImages.svg(), as: "icon.svg"))
        let export = try #require(model.export())
        #expect(model.isExporting)
        let finishing = try #require(model.finishExport())
        await export.value
        await finishing.value
        #expect(errors.count == (fails ? 1 : 0))
        #expect(exists("icon.icns") == !fails)
        #expect(model.errorMessage == nil)
    }

    @Test func aBlankSVGIsRefused() async throws {
        let model = model()
        let svg = Data(#"<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24"/>"#.utf8)
        await model.open(try folder.write(svg, as: "blank.svg"))
        #expect(model.image == nil)
        #expect(model.errorMessage?.hasSuffix(ImageLoader.LoadError.blank.localizedDescription) == true)
    }

    @Test func missingFilesAreNotShown() async throws {
        let model = model(folder: folder.url)
        await model.open(try folder.write(TestImages.svg(), as: "icon.svg"))
        await model.export()?.value
        for file in model.exportedFiles { try FileManager.default.removeItem(at: file) }
        model.showExportedFiles()
        #expect(model.errorMessage != nil)
        #expect(model.exportedFiles.isEmpty)
    }

    @Test func nothingIsReplacedWithoutConsent() async throws {
        let model = model(folder: folder.url, replaces: false)
        await model.open(try folder.write(TestImages.svg(), as: "icon.svg"))
        let existing = try folder.write(Data("old".utf8), as: "icon.ico")
        await model.export()?.value
        #expect(model.exportedFiles.isEmpty)
        #expect(try Data(contentsOf: existing) == Data("old".utf8))
        #expect(!exists("icon.icns"))
    }

    @Test func aFailedExportIsReported() async throws {
        let model = model(folder: folder.url.appending(path: "missing"))
        await model.open(try folder.write(TestImages.svg(), as: "icon.svg"))
        await model.export()?.value
        #expect(model.errorMessage != nil)
        #expect(model.exportedFiles.isEmpty)
        // Not before the message is closed.
        #expect(!model.canExport)
        #expect(!model.canOpen)
        model.dismissError()
        #expect(model.canExport)
        #expect(model.canOpen)
    }

    @Test func aFileThatWasSavedBeforeAFailureIsNamed() async throws {
        let model = model(folder: folder.url)
        await model.open(try folder.write(TestImages.svg(), as: "icon.svg"))
        let locked = try folder.write(Data("old".utf8), as: "icon.icns").path(percentEncoded: false)
        try #require(chflags(locked, UInt32(UF_IMMUTABLE)) == 0)
        defer { chflags(locked, 0) }
        await model.export()?.value
        #expect(exists("icon.ico"))
        #expect(model.errorMessage?.contains("icon.ico") == true)
        #expect(model.exportedFiles.isEmpty)
    }

    @Test func nothingElseStartsWhileADialogIsShown() async throws {
        let image = try folder.write(TestImages.svg(), as: "icon.svg")
        var model: ForgeModel!
        var questions = 0
        func ask() {
            questions += 1
            #expect(!model.canOpen)
            #expect(!model.canExport)
            #expect(model.chooseImage() == nil)
            #expect(model.export() == nil)
        }
        model = ForgeModel(panels: FilePanels(chooseImage: { ask(); return image },
                                              chooseFolder: { _ in ask(); return folder.url },
                                              confirmReplacing: { _ in ask(); return true }))
        await model.chooseImage()?.value
        #expect(model.image?.source.url == image)
        _ = try folder.write(Data(), as: "icon.ico")
        await model.export()?.value
        #expect(questions == 3)
        #expect(model.exportedFiles.count == 2)
    }

    @Test(arguments: [true, false])
    func anErrorDuringTheOpenPanelIsKept(choosesAnother: Bool) async throws {
        let image = try folder.write(TestImages.svg(), as: "icon.svg")
        var model: ForgeModel!
        model = ForgeModel(panels: FilePanels(chooseImage: {
            model.report("The earlier file")
            return choosesAnother ? image : nil
        }, chooseFolder: { _ in nil }, confirmReplacing: { _ in false }))
        await model.chooseImage()?.value
        #expect(model.errorMessage == "The earlier file")
        #expect(model.image?.source.url == (choosesAnother ? image : nil))
    }

    @Test func namesAppearAsInTheFinder() async throws {
        let model = model()
        await model.open(try folder.write(Data("Hello".utf8), as: "a:b.txt"))
        #expect(model.errorMessage?.hasPrefix("a/b.txt\n") == true)
    }

    @Test func aDroppedFileThatNeverArrivesIsReported() async {
        let model = model()
        let error = CocoaError(.fileReadUnknown)
        await model.open { throw error }?.value
        #expect(model.errorMessage == String(localized: "Dropped file") + "\n" + error.localizedDescription)
    }

    /// It may be in the Dock.
    @Test func dialogsAndMessagesShowTheWindow() async throws {
        var count = 0
        let model = ForgeModel(panels: FilePanels(chooseImage: { nil }, chooseFolder: { _ in nil },
                                                  confirmReplacing: { _ in true }, showWindow: { count += 1 }))
        model.chooseImage()
        #expect(count == 1)
        await model.open(try folder.write(Data("Hello".utf8), as: "text.txt"))
        #expect(count == 2)
        model.dismissError()
        #expect(count == 2)
        await model.open(try folder.write(TestImages.svg(), as: "icon.svg"))
        #expect(count == 2)
        model.export()
        #expect(count == 3)
    }

    @Test func smallPreviewsHaveTheMarginOfTheFiles() async throws {
        let model = model()
        await model.open(try folder.write(TestImages.svg(), as: "icon.svg"))
        let image = try #require(model.image)
        #expect(image.plain != image.withMargin)
        let ico = ForgeModel.SizePreviews(format: .ico, icons: image.plain.sizes)
        func icns(_ previews: ForgeModel.Previews) -> ForgeModel.SizePreviews {
            // The file doesn't contain 24 and 48 px.
            .init(format: .icns, icons: previews.sizes.filter { [16, 32, 64].contains($0.size) })
        }
        #expect(model.sizePreviews == [ico])
        model.setMargin(true)
        #expect(model.sizePreviews == [ico, icns(image.withMargin)])
        model.setFormat(.ico, isSelected: false)
        #expect(model.sizePreviews == [icns(image.withMargin)])
        model.setMargin(false)
        #expect(model.sizePreviews == [icns(image.plain)])
        model.setFormat(.icns, isSelected: false)
        #expect(model.sizePreviews == [ico])
    }
}
