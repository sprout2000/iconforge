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

    @Test func aBitmapInAnSVGIsReported() throws {
        let folder = try TemporaryFolder()
        let bitmap = try TestImages.bitmap(width: 16, height: 16).base64EncodedString()
        let svg = """
        <svg xmlns="http://www.w3.org/2000/svg" width="24" height="24">
        <image width="24" height="24" href="data:image/png;base64,\(bitmap)"/></svg>
        """
        let source = try ImageLoader.load(folder.write(Data(svg.utf8), as: "image.svg"))
        #expect(Requirement.vector.status(for: source) == .warning)
        #expect(source.availableFormats == [.ico, .icns])
    }
}
