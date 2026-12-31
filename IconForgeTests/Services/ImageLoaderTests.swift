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

    @Test func otherFilesAreRefused() throws {
        let jpeg = try TestImages.bitmap(width: 16, height: 16, hasAlpha: false, type: .jpeg)
        for data in [jpeg, Data("Hello".utf8), Data()] {
            let url = try folder.write(data, as: "image.png")
            #expect(throws: ImageLoader.LoadError.unsupported) { try ImageLoader.load(url) }
        }
    }

    @Test func damagedFilesAreRefused() throws {
        let png = try TestImages.bitmap(width: 256, height: 256)
        for data in [png.prefix(20), png.prefix(png.count / 2), Data("<svg".utf8)] {
            let url = try folder.write(data, as: "image")
            #expect(throws: ImageLoader.LoadError.damaged) { try ImageLoader.load(url) }
        }
    }
}
