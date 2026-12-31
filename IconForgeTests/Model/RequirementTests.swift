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

    @Test(arguments: [SourceImage.Kind.svg(containsBitmap: false), .png(hasAlpha: true, isSRGB: true)])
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
        let source = SourceImage.sample(.svg(containsBitmap: false), width: 16, height: 16.000_1)
        #expect(source.availableFormats == [.ico, .icns])
        #expect(Requirement.allCases.map { $0.status(for: source) }
            == [.satisfied, nil, nil, nil, .satisfied])
    }

    private static let embedded = Data(#"<svg><image href="data:image/png;base64,AAAA"/></svg>"#.utf8)

    @Test(arguments: [
        (#"<image width="24" height="24" href="data:image/png;base64,AAAA"/>"#, Requirement.Status.warning),
        (#"<image xlink:href=" DATA:image/jpeg;base64,AAAA" xmlns:xlink="http://www.w3.org/1999/xlink"/>"#, .warning),
        (#"<image href="data:image/svg+xml;base64,AAAA"/>"#, .satisfied),
        (#"<image href="photo.png"/>"#, .satisfied),
        (#"<image href="a.png" xlink:href="data:image/png;base64,AAAA" xmlns:xlink="http://www.w3.org/1999/xlink"/>"#,
         .warning),
        (#"<image href="data:image/svg+xml;base64,\#(embedded.base64EncodedString())"/>"#, .warning),
        (#"<image href="data:image/svg+xml,%3Csvg%3E%3Cimage href='data:image/png,A'/%3E%3C/svg%3E"/>"#, .warning),
        (#"<metadata><x:image xmlns:x="urn:x" href="data:image/png;base64,AAAA"/></metadata>"#, .satisfied),
    ])
    func aBitmapInAnSVGIsReported(content: String, status: Requirement.Status) throws {
        let folder = try TemporaryFolder()
        let svg = """
        <svg xmlns="http://www.w3.org/2000/svg" width="24" height="24"><rect width="9" height="9"/>\(content)</svg>
        """
        let source = try ImageLoader.load(folder.write(Data(svg.utf8), as: "image.svg"))
        #expect(Requirement.vector.status(for: source) == status)
        #expect(source.availableFormats == [.ico, .icns])
    }
}
