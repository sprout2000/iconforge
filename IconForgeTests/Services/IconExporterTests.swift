import AppKit
import ImageIO
import Testing
@testable import IconForge

struct IconExporterTests {
    private let folder: TemporaryFolder

    init() throws { folder = try TemporaryFolder() }

    /// macOS itself must be able to read the files.
    @Test(arguments: IconFormat.allCases)
    func macOSReadsEverySize(format: IconFormat) throws {
        let source = try ImageLoader.load(folder.write(TestImages.svg(), as: "my.icon.svg"))
        let files = try IconExporter.export(source, as: [format], to: folder.url)
        #expect(files.map(\.lastPathComponent) == ["my.icon.\(format.fileExtension)"])

        let file = try #require(files.first)
        let images = try #require(CGImageSourceCreateWithURL(file as CFURL, nil))
        var sizes: Set<Int> = []
        for index in 0..<CGImageSourceGetCount(images) {
            let image = try #require(CGImageSourceCreateImageAtIndex(images, index, nil))
            sizes.insert(image.width)

            let bitmap = NSBitmapImageRep(cgImage: image)
            let left = try #require(bitmap.colorAt(x: image.width / 4, y: image.height / 2)?.usingColorSpace(.sRGB))
            let right = try #require(bitmap.colorAt(x: image.width * 3 / 4, y: image.height / 2))
            #expect(left.redComponent > 0.95 && left.greenComponent < 0.05 && left.alphaComponent == 1)
            #expect(right.alphaComponent == 0)
        }
        #expect(sizes == Set(format.pixelSizes))
    }

    @Test func existingFilesAreReplaced() throws {
        let source = try ImageLoader.load(folder.write(TestImages.svg(), as: "icon.svg"))
        let existing = try folder.write(Data("old".utf8), as: "icon.ico")
        let files = try IconExporter.export(source, as: IconFormat.allCases, to: folder.url)
        #expect(files.map(\.lastPathComponent) == ["icon.ico", "icon.icns"])
        #expect(try Data(contentsOf: existing).count > 1000)
    }
}
