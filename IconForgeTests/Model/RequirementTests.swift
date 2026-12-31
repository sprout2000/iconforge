import Foundation
import Testing
import UniformTypeIdentifiers
@testable import IconForge

struct RequirementTests {
    @Test(arguments: [
        (1024, 1024, .satisfied, [.ico, .icns]),
        // Slightly off square: the shorter side counts.
        (1024, 1023, .warning, [.ico]),
        (1023, 1024, .warning, [.ico]),
        (1023, 1023, .warning, [.ico]),
        (256, 256, .warning, [.ico]),
        (255, 255, .failed, []),
    ] as [(Double, Double, Requirement.Status, Set<IconFormat>)])
    func theResolutionDecidesTheFormats(width: Double, height: Double, status: Requirement.Status,
                                        formats: Set<IconFormat>) {
        let source = SourceImage.sample(width: width, height: height)
        #expect(Requirement.resolution.status(for: source) == status)
        #expect(source.availableFormats == formats)
    }

    @Test(arguments: [SourceImage.Kind.svg(), .png(hasAlpha: true, isSRGB: true)])
    func onlySquareImagesWork(kind: SourceImage.Kind) {
        let source = SourceImage.sample(kind, width: 2048, height: 1024)
        #expect(Requirement.square.status(for: source) == .failed)
        #expect(source.availableFormats.isEmpty)
    }

    @Test func transparencyAndColorSpaceAreRecommendations() {
        let source = SourceImage.sample(.png(hasAlpha: false, isSRGB: false))
        #expect(Requirement.transparency.status(for: source) == .warning)
        #expect(Requirement.colorSpace.status(for: source) == .warning)
        #expect(Requirement.vector.status(for: source) == nil)
        #expect(source.availableFormats == [.ico, .icns])
    }

    @Test func anSVGMayHaveAnySize() {
        let source = SourceImage.sample(.svg(), width: 16, height: 16.000_1)
        #expect(source.availableFormats == [.ico, .icns])
        #expect(Requirement.allCases.map { $0.status(for: source) }
            == [.satisfied, nil, nil, nil, .satisfied])
    }

    /// One pixel.
    private static let png = "data:image/png;base64,iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAIAAACQd1PeAA"
        + "AADElEQVR4nGNgYPgPAAEDAQAIicLsAAAAAElFTkSuQmCC"
    private static let xlink = #"xmlns:xlink="http://www.w3.org/1999/xlink""#

    private static func embedded(_ content: String, type: String = "svg+xml") -> String {
        let svg = #"<svg xmlns="http://www.w3.org/2000/svg" width="9" height="9">\#(content)</svg>"#
        return "data:image/\(type);base64," + Data(svg.utf8).base64EncodedString()
    }

    private static let percentEncoded = "data:image/svg+xml,%3Csvg%20xmlns='http://www.w3.org/2000/svg'%3E"
        + "%3Cimage%20href='\(png)'/%3E%3C/svg%3E"

    @Test(arguments: [
        (#"<image href="\#(png)"/>"#, .svg(.blurry)),
        (#"<image xlink:href=" \#(png)" \#(xlink)/>"#, .svg(.blurry)),
        (#"<image href="\#(embedded("<rect/>"))"/>"#, .svg()),
        (#"<image href="\#(embedded("<image href='\(png)'/>"))"/>"#, .svg(.blurry)),
        (#"<image href="\#(embedded("<image href='a.png'/>"))"/>"#, .svg(.missing)),
        (#"<image href="\#(percentEncoded)"/>"#, .svg(.blurry)),
        // Not encoded as a link needs it.
        (#"<image href="data:image/svg+xml,&lt;svg>&lt;/svg>"/>"#, .svg(.missing)),
        ("<image/>", .svg(.missing)),
        (#"<image href="photo.png"/>"#, .svg(.missing)),
        (#"<image href="data:image/png;base64,AAAA"/>"#, .svg(.missing)),
        (#"<image href="data:image/svg+xml;base64,AAAA"/>"#, .svg(.missing)),
        (#"<image href="\#(png)"/><image href="a.png"/>"#, .svg(.all)),
        // macOS goes by the content, and ignores the case of the names.
        (#"<image href="\#(png.replacing("png;", with: "svg+xml;"))"/>"#, .svg(.blurry)),
        (#"<image href="\#(png.replacing(";", with: "; "))"/>"#, .svg(.blurry)),
        (#"<image href="\#(png.replacing(",iVBOR", with: ",%69VB&#10; OR"))"/>"#, .svg(.blurry)),
        (#"<image href="data:image/svg+xml, %3Csvg%20xmlns='http://www.w3.org/2000/svg'/%3E"/>"#, .svg()),
        (#"<image href="\#(embedded("<rect/>", type: "png"))"/>"#, .svg()),
        (#"<image href="\#(embedded("<image/>").replacing(";", with: "; "))"/>"#, .svg(.missing)),
        (#"<Image HREF="\#(png)"/>"#, .svg(.blurry)),
        // Damaged at the end.
        (#"<image href="\#(embedded("<g"))"/>"#, .svg(.missing)),
        (#"<image href="\#(png.dropLast(24))"/>"#, .svg(.all)),
        // Which one counts depends on their order.
        (#"<image href="a.png" xlink:href="\#(png)" \#(xlink)/>"#, .svg(.all)),
        (#"<image xmlns:x="http://www.w3.org/1999/xlink" x:href="\#(png)"/>"#, .svg(.blurry)),
        (#"<x:image xmlns:x="urn:x" href="a.png"/>"#, .svg(.missing)),
        (#"<metadata><x:image xmlns:x="urn:x" href="a.png"/></metadata>"#, .svg()),
    ] as [(String, SourceImage.Kind)])
    func imagesInAnSVGAreReported(content: String, kind: SourceImage.Kind) throws {
        let folder = try TemporaryFolder()
        let svg = """
        <svg xmlns="http://www.w3.org/2000/svg" width="24" height="24"><rect width="9" height="9"/>\(content)</svg>
        """
        let source = try ImageLoader.load(folder.write(Data(svg.utf8), as: "image.svg"))
        #expect(source.kind == kind)
        #expect(source.availableFormats == [.ico, .icns])
    }

    /// macOS draws them at one pixel per unit.
    @Test(arguments: [
        (#"viewBox="0 0 24 24""#, "mask", .blurry),
        (#"viewBox="0 0 24 24""#, "FILTER", .blurry),
        (#"viewBox="0 0 24 24""#, "clipPath", []),
        (#"width="24" height="24" viewBox="0 0 1024 1024""#, "mask", []),
        (#"width="1024" height="1024" viewBox="0 0 24 24""#, "mask", .blurry),
        (#"width="1024" height="1024""#, "filter", []),
        (#"width="24" height="24""#, "filter", .blurry),
        (#"style="width:1024px;height:1024px""#, "mask", []),
    ] as [(String, String, SourceImage.SVGImages)])
    func masksAndFiltersMayBeBlurry(size: String, element: String, expected: SourceImage.SVGImages) {
        #expect(SVGDetector.images(in: Data("<svg \(size)><\(element)/></svg>".utf8)) == expected)
    }

    @Test(arguments: [UTType.png, .jpeg, .heic, .bmp, .gif, .tiff])
    func aBitmapThatIsCutOffIsReported(type: UTType) throws {
        let bitmap = try TestImages.bitmap(width: 400, height: 400, type: type)
        func images(_ data: Data) -> SourceImage.SVGImages {
            let link = "data:;base64," + data.base64EncodedString()
            return SVGDetector.images(in: Data("<svg><image href='\(link)'/></svg>".utf8))
        }
        #expect(images(bitmap) == .blurry)
        #expect(images(bitmap.dropLast(bitmap.count / 10)).contains(.missing))
        // Some cameras add data after the end.
        #expect(images(bitmap + [0, 0xFF, 0xDA, 0]) == .blurry)
    }

    @Test(arguments: [(100, .blurry), (1500, [])] as [(Int, SourceImage.SVGImages)])
    func withoutASizeTheContentCounts(side: Int, expected: SourceImage.SVGImages) {
        let svg = """
        <svg xmlns="http://www.w3.org/2000/svg"><mask id="a"><rect width="9" height="9"/></mask>\
        <rect width="\(side)" height="\(side)"/></svg>
        """
        #expect(SVGDetector.images(in: Data(svg.utf8)) == expected)
    }

    @Test func theLengthInABMPMayBeWrong() throws {
        var bitmap = try TestImages.bitmap(width: 40, height: 40, type: .bmp)
        bitmap.replaceSubrange(2..<6, with: [0xFF, 0xFF, 0xFF, 0])
        let link = "data:;base64," + bitmap.base64EncodedString()
        #expect(SVGDetector.images(in: Data("<svg><image href='\(link)'/></svg>".utf8)) == .blurry)
    }

    @Test func aTransparentBitmapIsNotMissing() throws {
        for type in [UTType.png, .gif, .tiff] {
            // Half a pixel is too little to be drawn.
            let link = "data:;base64," + (try TestImages.bitmap(width: 1, height: 1, type: type)).base64EncodedString()
            #expect(SVGDetector.images(in: Data("<svg><image href='\(link)'/></svg>".utf8)) == .blurry)
        }
    }

    @Test func anImageAfterRepeatedOnesIsFound() {
        let repeated = String(repeating: "<image href='&a;'/>", count: 20)
            + "<image href='&a;#1'/><image href='&a;#2'/><image href='&a;#3'/>"
        let svg = "<!DOCTYPE svg [<!ENTITY a \"\(Self.png)\">]><svg>\(repeated)<image href='a.png'/></svg>"
        #expect(SVGDetector.images(in: Data(svg.utf8)) == .all)
    }

    @Test func bitmapsAndMissingImagesAreWarnings() {
        let bitmap = SourceImage.sample(.svg(.blurry))
        #expect(Requirement.vector.status(for: bitmap) == .warning)
        #expect(!bitmap.missesImages)
        let missing = SourceImage.sample(.svg(.missing))
        #expect(Requirement.vector.status(for: missing) == .satisfied)
        #expect(missing.missesImages)
    }
}
