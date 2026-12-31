import AppKit
import Testing
@testable import IconForge

struct IconRendererTests {
    private let folder: TemporaryFolder

    init() throws { folder = try TemporaryFolder() }

    @Test(arguments: [true, false])
    func everySizeIsDrawn(isVector: Bool) throws {
        let data = try isVector ? TestImages.svg() : TestImages.bitmap(width: 1024, height: 1024)
        let source = try ImageLoader.load(folder.write(data, as: "image"))
        let sizes = [16, 48, 1024]
        let icons = try IconRenderer(source).icons(sizes: sizes)
        #expect(icons.map(\.size) == sizes)

        for icon in icons {
            // An SVG would be blurred at the edge if it was enlarged from its 24 px.
            #expect(icon.pixel(x: icon.size / 4, y: icon.size / 2) == [255, 0, 0, 255])
            #expect(icon.pixel(x: icon.size * 3 / 4, y: icon.size / 2)[3] == 0)
            let png = try #require(NSBitmapImageRep(data: icon.png))
            #expect(png.pixelsWide == icon.size)
            #expect(png.pixelsHigh == icon.size)
            #expect(png.hasAlpha)
        }
    }

    @Test func anSVGIsSharpAtLargeSizes() throws {
        let source = try ImageLoader.load(folder.write(TestImages.svg(), as: "image.svg"))
        let icon = try #require(IconRenderer(source).icons(sizes: [1024]).first)
        #expect(icon.pixel(x: 510, y: 512) == [255, 0, 0, 255])
        #expect(icon.pixel(x: 513, y: 512)[3] == 0)
    }

    @Test func theMarginIsTransparent() throws {
        let data = try TestImages.bitmap(width: 1024, height: 1024)
        let source = try ImageLoader.load(folder.write(data, as: "image.png"))
        let icon = try #require(IconRenderer(source).icons(sizes: [1024], addsMargin: true).first)
        #expect(icon.pixel(x: 98, y: 512)[3] == 0)
        #expect(icon.pixel(x: 101, y: 512) == [255, 0, 0, 255])
        #expect(icon.pixel(x: 300, y: 98)[3] == 0)
        #expect(icon.pixel(x: 300, y: 101) == [255, 0, 0, 255])
    }

    @Test(arguments: [16, 32, 64, 128])
    func theEdgesAreSharpWithAMargin(size: Int) throws {
        let source = try ImageLoader.load(folder.write(TestImages.svg(), as: "image.svg"))
        let icon = try IconRenderer(source).icon(size: size, addsMargin: true)
        let column = (0..<size).map { icon.pixel(x: size * 3 / 8, y: $0)[3] }
        #expect(Set(column) == [0, 255])
        #expect(column == column.reversed())
    }

    @Test func anImageThatIsSlightlyOffFillsTheSquare() throws {
        let data = try TestImages.bitmap(width: 1025, height: 1024, hasAlpha: false)
        let source = try ImageLoader.load(folder.write(data, as: "image.png"))
        #expect(source.isSquare)
        let icon = try IconRenderer(source).icon(size: 256)
        for y in [0, 255] { #expect(icon.pixel(x: 64, y: y)[3] == 255) }
    }

    /// Only as much as the transparent line covers of a pixel.
    @Test(arguments: [(16, 251), (256, 191)])
    func aTransparentLineAtTheEdgeIsAveraged(size: Int, alpha: Int) throws {
        let svg = """
        <svg xmlns="http://www.w3.org/2000/svg" width="1024" height="1024">\
        <rect x="1" y="1" width="1022" height="1022"/></svg>
        """
        let drawing = try ImageLoader.load(folder.write(Data(svg.utf8), as: "image.svg"))
        let png = try IconRenderer(drawing).icon(size: 1024).png
        let icon = try IconRenderer(ImageLoader.load(folder.write(png, as: "image.png"))).icon(size: size)
        for (x, y) in [(0, size / 2), (size - 1, size / 2), (size / 2, 0), (size / 2, size - 1)] {
            #expect(abs(Int(icon.pixel(x: x, y: y)[3]) - alpha) <= 2)
        }
    }

    @Test func otherColorSpacesAreConverted() throws {
        let data = try TestImages.bitmap(width: 64, height: 64, colorSpace: CGColorSpace.genericRGBLinear)
        let source = try ImageLoader.load(folder.write(data, as: "image.png"))
        let icon = try #require(IconRenderer(source).icons(sizes: [64]).first)
        let png = try #require(ImageLoader.bitmap(of: icon.png))
        #expect(png.colorSpace?.name == CGColorSpace.sRGB)
    }

    @Test func imagesThatAreNotSquareKeepTheirShape() throws {
        let data = try TestImages.bitmap(width: 200, height: 100, hasAlpha: false)
        let source = try ImageLoader.load(folder.write(data, as: "image.png"))
        let icon = try #require(IconRenderer(source).icons(sizes: [100]).first)
        #expect(icon.pixel(x: 25, y: 10)[3] == 0)
        #expect(icon.pixel(x: 25, y: 50) == [255, 0, 0, 255])
        #expect(icon.pixel(x: 25, y: 90)[3] == 0)
    }
}
