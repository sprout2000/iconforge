import Foundation
import Testing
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

    private static func embedded(_ content: String) -> String {
        "data:image/svg+xml;base64," + Data("<svg>\(content)</svg>".utf8).base64EncodedString()
    }

    @Test(arguments: [
        (#"<image href="\#(png)"/>"#, .svg(containsBitmap: true)),
        (#"<image xlink:href=" \#(png)" \#(xlink)/>"#, .svg(containsBitmap: true)),
        (#"<image href="\#(embedded("<rect/>"))"/>"#, .svg()),
        (#"<image href="\#(embedded("<image href='\(png)'/>"))"/>"#, .svg(containsBitmap: true)),
        (#"<image href="\#(embedded("<image href='a.png'/>"))"/>"#, .svg(missesImages: true)),
        (#"<image href="data:image/svg+xml,%3Csvg%3E%3Cimage%20href='\#(png)'/%3E%3C/svg%3E"/>"#,
         .svg(containsBitmap: true)),
        // Not encoded as a link needs it.
        (#"<image href="data:image/svg+xml,&lt;svg>&lt;/svg>"/>"#, .svg(missesImages: true)),
        ("<image/>", .svg(missesImages: true)),
        (#"<image href="photo.png"/>"#, .svg(missesImages: true)),
        (#"<image href="data:image/png;base64,AAAA"/>"#, .svg(missesImages: true)),
        (#"<image href="data:image/svg+xml;base64,AAAA"/>"#, .svg(missesImages: true)),
        (#"<image href="\#(png)"/><image href="a.png"/>"#, .svg(containsBitmap: true, missesImages: true)),
        // Which one counts depends on their order.
        (#"<image href="a.png" xlink:href="\#(png)" \#(xlink)/>"#, .svg(containsBitmap: true, missesImages: true)),
        (#"<metadata><x:image xmlns:x="urn:x" href="a.png"/></metadata>"#, .svg()),
    ] as [(String, SourceImage.Kind)])
    func imagesInAnSVGAreReported(content: String, kind: SourceImage.Kind) throws {
        let folder = try TemporaryFolder()
        let svg = """
        <svg xmlns="http://www.w3.org/2000/svg" width="24" height="24"><rect width="9" height="9"/>\(content)</svg>
        """
        let source = try ImageLoader.load(folder.write(Data(svg.utf8), as: "image.svg"))
        #expect(source.kind == kind)
        #expect(source.missesImages == [.svg(missesImages: true), .svg(containsBitmap: true, missesImages: true)]
            .contains(kind))
        #expect(source.availableFormats == [.ico, .icns])
    }

    @Test func aBitmapInAnSVGIsAWarning() {
        #expect(Requirement.vector.status(for: .sample(.svg(containsBitmap: true))) == .warning)
        #expect(Requirement.vector.status(for: .sample(.svg(missesImages: true))) == .satisfied)
    }
}
