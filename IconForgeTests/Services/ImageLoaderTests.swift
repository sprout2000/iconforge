import CoreGraphics
import Foundation
import Testing
@testable import IconForge

struct ImageLoaderTests {
    private let folder: TemporaryFolder

    init() throws { folder = try TemporaryFolder() }

    @Test(arguments: [
        (true, CGColorSpace.sRGB as String, true),
        (false, CGColorSpace.sRGB as String, true),
        (true, CGColorSpace.displayP3 as String, false),
        (true, CGColorSpace.linearSRGB as String, false),
        (true, CGColorSpace.adobeRGB1998 as String, false),
    ])
    func aPNGIsExamined(hasAlpha: Bool, colorSpace: String, isSRGB: Bool) throws {
        let data = try TestImages.bitmap(width: 40, height: 30, hasAlpha: hasAlpha, colorSpace: colorSpace as CFString)
        let source = try ImageLoader.load(folder.write(data, as: "image.png"))
        #expect(source.kind == .png(hasAlpha: hasAlpha, isSRGB: isSRGB))
        #expect(source.width == 40)
        #expect(source.height == 30)
    }

    @Test func anSVGIsRecognizedByItsContent() throws {
        let source = try ImageLoader.load(folder.write(TestImages.svg(width: 48, height: 24), as: "image.txt"))
        #expect(source.kind == .svg)
        #expect(source.width == 48)
        #expect(source.height == 24)
    }

    @Test func anSVGMayHaveAnotherEncodingOrPrefix() throws {
        let text = String(decoding: TestImages.svg(), as: UTF8.self)
        let prefixed = text.replacingOccurrences(of: "<svg xmlns", with: "<s:svg xmlns:s")
            .replacingOccurrences(of: "<rect", with: "<s:rect").replacingOccurrences(of: "</svg", with: "</s:svg")
        for data in [try #require(text.data(using: .utf16)), Data(prefixed.utf8), Data(("\n" + text).utf8)] {
            #expect(try ImageLoader.load(folder.write(data, as: "image.svg")).kind == .svg)
        }
    }

    @Test func aPNGIsTurnedAsItSays() throws {
        let data = try TestImages.bitmap(width: 64, height: 32, orientation: 6)
        let source = try ImageLoader.load(folder.write(data, as: "image.png"))
        #expect(source.width == 32)
        #expect(source.height == 64)
        #expect(source.kind == .png(hasAlpha: true, isSRGB: true))
        // The red left half is now at the top.
        let icon = try IconRenderer(source).icon(size: 64)
        #expect(icon.pixel(x: 32, y: 16) == [255, 0, 0, 255])
        #expect(icon.pixel(x: 32, y: 48)[3] == 0)
    }

    @Test func otherFilesAreRefused() throws {
        let jpeg = try TestImages.bitmap(width: 16, height: 16, hasAlpha: false, type: .jpeg)
        let pdf = Data("%PDF-1.4 <svg>".utf8)
        let html = Data("<html><svg/></html>".utf8)
        for data in [jpeg, pdf, html, Data("Hello".utf8), Data()] {
            let url = try folder.write(data, as: "image.png")
            #expect(throws: ImageLoader.LoadError.unsupported) { try ImageLoader.load(url) }
        }
    }

    /// Not one about saving.
    @Test func theErrorIsAboutReading() throws {
        let file = try folder.write(TestImages.svg(), as: "image.svg")
        try FileManager.default.setAttributes([.posixPermissions: 0], ofItemAtPath: file.path(percentEncoded: false))
        for url in [file, folder.url] {
            let error = #expect(throws: CocoaError.self) { try ImageLoader.load(url) }
            #expect(error?.isFileReadingError == true)
        }
    }

    @Test func damagedFilesAreRefused() throws {
        let png = try TestImages.bitmap(width: 256, height: 256)
        // Without some bytes in the middle, and with a wrong one.
        let shortened = png.prefix(png.count / 2) + png.dropFirst(png.count / 2 + 10)
        var changed = png
        changed[png.count / 2] ^= 0xFF
        // The name of the last chunk doesn't mean that the file is complete.
        let misleading = png.prefix(png.count / 2) + Data("IEND".utf8)
        for data in [png.prefix(20), png.prefix(png.count / 2), shortened, changed, misleading, Data("<svg".utf8)] {
            let url = try folder.write(data, as: "image")
            #expect(throws: ImageLoader.LoadError.damaged) { try ImageLoader.load(url) }
        }
    }
}

private extension CocoaError {
    var isFileReadingError: Bool { (256..<512).contains(code.rawValue) }
}
