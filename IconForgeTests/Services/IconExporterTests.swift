import CoreGraphics
import Foundation
import ImageIO
import Testing
@testable import IconForge

struct IconExporterTests {
    private let folder: TemporaryFolder

    init() throws { folder = try TemporaryFolder() }

    private func pixels(of image: CGImage) throws -> RenderedIcon {
        let size = image.width
        let sRGB = try #require(CGColorSpace(name: CGColorSpace.sRGB))
        let context = try #require(CGContext(data: nil, width: size, height: size, bitsPerComponent: 8,
                                             bytesPerRow: size * 4,
                                             space: sRGB,
                                             bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        context.draw(image, in: CGRect(x: 0, y: 0, width: size, height: size))
        let start = try #require(context.data)
        let data = UnsafeRawBufferPointer(start: start, count: size * size * 4)
        return RenderedIcon(size: size, rgba: Array(data), png: Data())
    }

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

            let pixels = try pixels(of: image)
            #expect(pixels.pixel(x: image.width / 4, y: image.height / 2) == [255, 0, 0, 255])
            #expect(pixels.pixel(x: image.width * 3 / 4, y: image.height / 2)[3] == 0)
        }
        #expect(sizes == Set(format.pixelSizes))
    }

    @Test func onlyICNSFilesGetTheMargin() throws {
        let source = try ImageLoader.load(folder.write(TestImages.svg(), as: "icon.svg"))
        let plainFiles = try IconExporter.export(source, as: IconFormat.allCases, to: folder.url)
        let plain = try plainFiles.map { try Data(contentsOf: $0) }
        let files = try IconExporter.export(source, as: IconFormat.allCases, to: folder.url, addsMargin: true,
                                            replacing: plainFiles)
        let margin = try files.map { try Data(contentsOf: $0) }
        #expect(margin[0] == plain[0])
        #expect(margin[1] != plain[1])
    }

    @Test func existingFilesAreReplaced() throws {
        let source = try ImageLoader.load(folder.write(TestImages.svg(), as: "icon.svg"))
        let existing = try folder.write(Data("old".utf8), as: "icon.ico")
        #expect(throws: (any Error).self) { try IconExporter.export(source, as: [.ico], to: folder.url) }
        #expect(try Data(contentsOf: existing) == Data("old".utf8))

        let replaceable = try IconExporter.existingFiles(for: IconFormat.allCases, of: source, in: folder.url)
        #expect(replaceable.map(\.lastPathComponent) == ["icon.ico"])
        let files = try IconExporter.export(source, as: IconFormat.allCases, to: folder.url, replacing: replaceable)
        #expect(files.map(\.lastPathComponent) == ["icon.ico", "icon.icns"])
        #expect(try Data(contentsOf: existing).count > 1000)
    }

    @Test(arguments: [("Logo v1.2", "Logo v1.2.ico"), ("logo.PNG", "logo.ico"), ("logo.svg", "logo.ico")])
    func onlyTheExtensionOfAnImageIsRemoved(name: String, expected: String) throws {
        let source = try ImageLoader.load(folder.write(TestImages.svg(), as: name))
        #expect(IconExporter.destination(for: .ico, of: source, in: folder.url).lastPathComponent == expected)
    }

    @Test(arguments: [true, false], [true, false])
    func linksAreKept(originalExists: Bool, isRelative: Bool) throws {
        let manager = FileManager.default
        let source = try ImageLoader.load(folder.write(TestImages.svg(), as: "icon.svg"))
        let original = folder.url.appending(path: "original.ico")
        if originalExists { try Data("old".utf8).write(to: original) }
        let link = folder.url.appending(path: "icon.ico").path(percentEncoded: false)
        let target = isRelative ? "original.ico" : original.path(percentEncoded: false)
        try manager.createSymbolicLink(atPath: link, withDestinationPath: target)

        let replaceable = try IconExporter.existingFiles(for: [.ico], of: source, in: folder.url)
        #expect(replaceable.count == 1)
        _ = try IconExporter.export(source, as: [.ico], to: folder.url, replacing: replaceable)
        #expect(try manager.destinationOfSymbolicLink(atPath: link) == target)
        #expect(try Data(contentsOf: original).count > 1000)
    }

    @Test func aFolderIsNotReplaced() throws {
        let source = try ImageLoader.load(folder.write(TestImages.svg(), as: "icon.svg"))
        try FileManager.default.createDirectory(at: folder.url.appending(path: "icon.ico"),
                                                withIntermediateDirectories: false)
        #expect(throws: IconExporter.ExportError.folderInTheWay("icon.ico")) {
            try IconExporter.existingFiles(for: IconFormat.allCases, of: source, in: folder.url)
        }
    }
}
