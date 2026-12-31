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
        #expect(source.kind == .svg())
        #expect(source.width == 48)
        #expect(source.height == 24)
    }

    @Test(arguments: [String.Encoding.utf8, .utf16LittleEndian, .utf16BigEndian], ["", "\u{FEFF}"])
    func aDamagedSVGIsRecognized(encoding: String.Encoding, mark: String) throws {
        for svg in ["<svg width=\"24", "\n<svg width=\"24\" width=\"24\"/>"] {
            let data = try #require((mark + svg).data(using: encoding))
            #expect(throws: ImageLoader.LoadError.damaged) {
                try ImageLoader.load(folder.write(data, as: "image.svg"))
            }
        }
    }

    @Test func aTagMayHaveCapitals() throws {
        let svg = """
        <SVG xmlns="http://www.w3.org/2000/svg" width="48" viewBox="0 0 24 24"><rect width="24" height="24"/></SVG>
        """
        #expect(try ImageLoader.load(folder.write(Data(svg.utf8), as: "image.svg")).height == 48)
    }

    @Test(arguments: ["<!doctype html>", "<!DOCTYPE html>", "<!-- <svg> --><!doctype html>"])
    func aPageWithAnSVGIsUnsupported(doctype: String) throws {
        let page = Data("\(doctype)<html><body><svg width=\"24\" height=\"24\"></svg></body></html>".utf8)
        #expect(throws: ImageLoader.LoadError.unsupported) {
            try ImageLoader.load(folder.write(page, as: "page.html"))
        }
    }

    @Test func anSVGMayHaveAnotherEncodingOrPrefix() throws {
        let text = String(decoding: TestImages.svg(), as: UTF8.self)
        let prefixed = text.replacingOccurrences(of: "<svg xmlns", with: "<s:svg xmlns:s")
            .replacingOccurrences(of: "<rect", with: "<s:rect").replacingOccurrences(of: "</svg", with: "</s:svg")
        for data in [try #require(text.data(using: .utf16)), Data(prefixed.utf8), Data(("\n" + text).utf8)] {
            #expect(try ImageLoader.load(folder.write(data, as: "image.svg")).kind == .svg())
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

    @Test(arguments: [
        (#"width="48" viewBox="0 0 24 24""#, 48.0, 48.0),
        (#"height="48" viewBox="0 0 24 24""#, 48.0, 48.0),
        (#"width="auto" height="48" viewBox="0,0,24,24""#, 48.0, 48.0),
        (#"width="100%" height="48px" viewBox="0 0 24 24""#, 48.0, 48.0),
        (#"width="24" viewBox="0 0 48 24""#, 24.0, 12.0),
        (#"width="1in" height="96" viewBox="0 0 24 24""#, 96.0, 96.0),
        (#"width="48" viewbox="0 0 24 24""#, 48.0, 48.0),
        (#"Width="48" viewBox="0 0 24 24""#, 48.0, 48.0),
        (#"style="width:48px" viewBox="0 0 24 24""#, 48.0, 48.0),
        (#"style="fill:red; HEIGHT: 48PX !important;" viewBox="0 0 24 24""#, 48.0, 48.0),
        (#"style="width:48px;;fill:red;oops" viewBox="0 0 24 24""#, 48.0, 48.0),
        (#"style='font:&quot;a&quot;;width:48px' d="a > style='b'" viewBox="0 0 24 24""#, 48.0, 48.0),
        (#"style='font:"a";width:48px' viewBox="0 0 24 24""#, 48.0, 48.0),
        (#"style="oops;width:1in" width="30" height="30" viewBox="0 0 24 24""#, 30.0, 30.0),
        (#"width="48" viewBox="0 0 24 24" viewbox="0 0 24 24""#, 48.0, 48.0),
        (#"width="33 px" data-a="1" data-A="2" viewBox="0 0 24 24""#, 33.0, 33.0),
        (#"style="width:auto" width="30" height="48" viewBox="0 0 24 24""#, 48.0, 48.0),
        (#"style="width:1in;height:96px" viewBox="0 0 24 24""#, 96.0, 96.0),
        (#"viewBox="0 0 24 24""#, 24.0, 24.0),
        (#"height="1em" viewBox="0 0 24 24""#, 24.0, 24.0),
        (#"style="width:2rem" height="100%" viewBox="0 0 24 24""#, 24.0, 24.0),
        (#"width="1em" height="1em" viewBox="0 0 24 24""#, 1.0, 1.0),
        (#"height="48" viewBox="0-0 24 24""#, 48.0, 48.0),
        (#"height="48" viewBox=".5.5,24+24 5""#, 48.0, 48.0),
        (#"width="2ex" height="1em" viewBox="0 0 24 24""#, 24.0, 24.0),
        (#"width="100vw" height="100vh" viewBox="0 0 48 24""#, 48.0, 24.0),
        (#"width="100dvw" height="100dvh" viewBox="0 0 48 24""#, 48.0, 24.0),
        (#"width="1lh" height="30" viewBox="0 0 24 24""#, 30.0, 30.0),
        (#"style="width:1in/*c*/" height="96" viewBox="0 0 24 24""#, 96.0, 96.0),
        (#"width="101.6Q" height="1in" viewBox="0 0 24 24""#, 96.0, 96.0),
        (#"width="0.25in" height="0.25in""#, 24.0, 24.0),
        (#"style="width:18pt;height:18pt""#, 24.0, 24.0),
        (#"width="1in" height="1in" viewBox="0 0 24 24""#, 72.0, 72.0),
        (#"width="100%" height="100%" viewBox="0 0 24 24""#, 24.0, 24.0),
        (#"width="100%" height="50%" viewBox="0 0 24 24""#, 24.0, 24.0),
        (#"style="width:50.0%" height="100%" viewBox="0 0 48 24""#, 48.0, 24.0),
        (#"height="50%" viewBox="0 0 24 24""#, 24.0, 24.0),
        (#"width="50%" height="50.0%" viewBox="0 0 24 24""#, 12.0, 12.0),
    ])
    func theSizeOfAnSVGIsCompleted(attributes: String, width: Double, height: Double) throws {
        let svg = "<svg xmlns=\"http://www.w3.org/2000/svg\" \(attributes)><rect width=\"48\" height=\"24\"/></svg>"
        for encoding in [String.Encoding.utf8, .utf16] {
            // An empty line at the start only works in UTF-8.
            let text = encoding == .utf8 ? "\n" + svg : svg
            let data = try #require(text.data(using: encoding))
            let source = try ImageLoader.load(folder.write(data, as: "image.svg"))
            #expect(abs(source.width - width) < 0.001)
            #expect(abs(source.height - height) < 0.001)
            // The drawing starts in the corner.
            let icon = try IconRenderer(source).icon(size: 48)
            #expect(icon.pixel(x: 1, y: source.isSquare ? 1 : 13)[3] == 255)
        }
    }

    @Test(arguments: [
        ("UTF-16LE", String.Encoding.utf16LittleEndian, ""), ("UTF-16LE", .utf16LittleEndian, "\u{FEFF}"),
        ("UTF-16BE", .utf16BigEndian, ""), ("UTF-16BE", .utf16BigEndian, "\u{FEFF}"),
        ("UTF-32BE", .utf32BigEndian, ""),
    ])
    func theByteOrderIsKept(name: String, encoding: String.Encoding, mark: String) throws {
        let svg = """
        \(mark)<?xml version="1.0" encoding="\(name)"?>\
        <svg xmlns="http://www.w3.org/2000/svg" width="48" viewBox="0 0 24 24">\
        <rect width="24" height="24" fill="red"/></svg>
        """
        let source = try ImageLoader.load(folder.write(#require(svg.data(using: encoding)), as: "image.svg"))
        #expect(source.height == 48)
        #expect(try IconRenderer(source).icon(size: 48).pixel(x: 40, y: 24) == [255, 0, 0, 255])
    }

    @Test(arguments: [
        "width:48px;font-family:&quot;Arial&quot;;fill:red", "fill:red;&#10;width:36pt;&#10;height:48px",
        "fill:red;&#10;width:48px", "width:&w;;fill:red", "width:48px&#32;;fill:red",
        "&c;width:48px", "width:48px;&c;", "&c;height:48px;font-family:'é'",
        "width:48px;font-family:'é&lt;&amp;';fill:red",
    ])
    func theStyleKeepsOtherDeclarations(style: String) throws {
        let svg = """
        <!DOCTYPE svg [<!ENTITY w "48px"><!ENTITY c "fill:red;">]>
        <svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24" \
        style="\(style)"><rect width="24" height="24"/></svg>
        """
        let source = try ImageLoader.load(folder.write(Data(svg.utf8), as: "image.svg"))
        #expect(source.height == 48)
        #expect(try IconRenderer(source).icon(size: 48).pixel(x: 40, y: 24) == [255, 0, 0, 255])
    }

    @Test(arguments: [
        // The order of the attributes isn't known.
        #"width="48" viewBox="0 0 24 24" viewbox="0 0 48 24""#,
        // macOS gets these right.
        #"style="width: ;" width="96" height="48" viewBox="0 0 24 24""#,
        #"style="height:53px/*c*/" width="30" height="31" viewBox="0 0 24 24""#,
    ])
    func otherSVGsStayAsTheyAre(attributes: String) {
        let svg = Data(#"<svg xmlns="http://www.w3.org/2000/svg" \#(attributes)/>"#.utf8)
        #expect(SVGSize.completed(svg) == svg)
    }

    /// SVGs that were copied from a page often lack the declarations.
    @Test func prefixesMayLackADeclaration() throws {
        let svg = """
        <!-- é <svg> --><svg xmlns="http://www.w3.org/2000/svg" xmlns:b="urn:b" width="48" viewBox="0 0 24 24"\n>\
        <defs><rect id="a" width="24" height="24" fill="red" b:c="é" d:e=""/></defs><use xlink:href="#a"/></svg>
        """
        for encoding in [String.Encoding.utf8, .utf16] {
            let data = try #require(svg.data(using: encoding))
            let source = try ImageLoader.load(folder.write(data, as: "image.svg"))
            #expect(source.height == 48)
            #expect(try IconRenderer(source).icon(size: 48).pixel(x: 40, y: 24) == [255, 0, 0, 255])
        }
    }

    /// Completing the size keeps the drawing, whatever the DOCTYPE contains.
    @Test(arguments: [
        ("", "<rect width=\"24\" height=\"24\" fill=\"red\"/>"),
        ("[<!-- ]> <svg> ' --><?note ]?><!ENTITY c \"red\"><!ENTITY s '<svg width=\"1\">]'>]",
         "<rect width=\"24\" height=\"24\" fill=\"&c;\"/>"),
        ("[\n<!ENTITY c \"red\">\n]", "<rect width=\"24\" height=\"24\" fill=\"&c;\"/>"),
        ("", "<text>a &amp; b &lt;</text><rect width=\"24\" height=\"24\" fill=\"red\"/>"),
    ])
    func anSVGMayHaveADoctype(subset: String, content: String) throws {
        let doctype = "PUBLIC \"-//W3C//DTD SVG 1.1//EN\" \"http://www.w3.org/Graphics/SVG/1.1/DTD/svg11.dtd\""
        let svg = """
        <!DOCTYPE svg \(doctype) \(subset)>\
        <svg xmlns="http://www.w3.org/2000/svg" width="48" viewBox="0 0 24 24">\(content)</svg>
        """
        let source = try ImageLoader.load(folder.write(Data(svg.utf8), as: "image.svg"))
        #expect(source.height == 48)
        #expect(try IconRenderer(source).icon(size: 48).pixel(x: 40, y: 24) == [255, 0, 0, 255])
    }

    /// Each entity repeats the previous one ten times, for a million characters in the end.
    @Test func nestedEntitiesAreNotExpanded() throws {
        let entities = (1...5).map { level in
            "<!ENTITY e\(level) \"\(String(repeating: "&e\(level - 1);", count: 10))\">"
        }
        let svg = """
        <!DOCTYPE svg [<!ENTITY e0 "0123456789">\(entities.joined())]>
        <svg xmlns="http://www.w3.org/2000/svg" width="24" viewBox="0 0 24 24"><desc>&e5;</desc></svg>
        """
        let data = Data(svg.utf8)
        #expect(SVGSize.completed(data) == data)
        let url = try folder.write(data, as: "image.svg")
        #expect(throws: ImageLoader.LoadError.damaged) { try ImageLoader.load(url) }
    }

    @Test func anAliasIsFollowed() throws {
        let original = try folder.write(TestImages.svg(), as: "original.svg")
        let alias = folder.url.appending(path: "alias")
        try URL.writeBookmarkData(original.bookmarkData(options: .suitableForBookmarkFile), to: alias)
        let link = folder.url.appending(path: "link")
        try FileManager.default.createSymbolicLink(at: link, withDestinationURL: alias)
        for url in [alias, link] { #expect(try ImageLoader.load(url).url.lastPathComponent == "original.svg") }
        // Without an alias, the link keeps its name.
        try FileManager.default.removeItem(at: link)
        try FileManager.default.createSymbolicLink(at: link, withDestinationURL: original)
        #expect(try ImageLoader.load(link).url.lastPathComponent == "link")
    }

    /// macOS ignores a chunk with a wrong checksum.
    @Test func damagedTransparencyDoesNotCount() throws {
        var data = try TestImages.palette(hasAlpha: true, isInterlaced: false)
        let chunk = try #require(data.range(of: Data("tRNS".utf8)))
        data[chunk.upperBound + 1] ^= 0xFF
        #expect(try ImageLoader.load(folder.write(data, as: "image.png")).kind == .png(hasAlpha: false, isSRGB: true))
    }

    /// ImageIO adds an alpha channel to interlaced images with a palette.
    @Test(arguments: [true, false], [true, false])
    func aPaletteMayHaveAlpha(hasAlpha: Bool, isInterlaced: Bool) throws {
        let data = try TestImages.palette(hasAlpha: hasAlpha, isInterlaced: isInterlaced)
        let source = try ImageLoader.load(folder.write(data, as: "image.png"))
        #expect(source.kind == .png(hasAlpha: hasAlpha, isSRGB: true))
    }

    @Test func aPNGMayBeSplitAnywhere() throws {
        let png = try TestImages.bitmap(width: 300, height: 300)
        #expect(PNGChecker.isComplete(TestImages.changingImageData(of: png) { data in
            // The first one is empty.
            [Data()] + data.map { Data([$0]) }
        }))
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

    /// The limit is that of macOS.
    @Test func anSVGWithTooMuchDataIsRefused() throws {
        for (length, isReadable) in [(4_900_000, true), (5_100_000, false)] {
            let element = "<g id=\"\(String(repeating: "a", count: length))\"/>"
            let text = String(decoding: TestImages.svg(), as: UTF8.self)
                .replacingOccurrences(of: "<rect", with: "\(element)\(element)<rect")
            let url = try folder.write(Data(text.utf8), as: "image.svg")
            if isReadable {
                #expect(try ImageLoader.load(url).isSquare)
            } else {
                #expect(throws: ImageLoader.LoadError.tooLarge) { try ImageLoader.load(url) }
            }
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
        let damaged = [png.prefix(20), png.prefix(png.count / 2), shortened, changed, misleading,
                       TestImages.withoutLastPixels(png), Data("<svg".utf8)]
        for data in damaged {
            let url = try folder.write(data, as: "image")
            #expect(throws: ImageLoader.LoadError.damaged) { try ImageLoader.load(url) }
        }
    }
}

private extension CocoaError {
    var isFileReadingError: Bool { (256..<512).contains(code.rawValue) }
}
