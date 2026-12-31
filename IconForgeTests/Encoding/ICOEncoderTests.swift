import Foundation
import Testing
@testable import IconForge

struct ICOEncoderTests {
    private let icons = IconFormat.ico.pixelSizes.map(RenderedIcon.sample)

    @Test func theDirectoryListsEveryImage() {
        let file = ByteReader(ICOEncoder.encode(icons))
        #expect(file.littleEndian(0, size: 2) == 0)
        #expect(file.littleEndian(2, size: 2) == 1)
        #expect(file.littleEndian(4, size: 2) == icons.count)

        var expectedOffset = 6 + 16 * icons.count
        for (index, icon) in icons.enumerated() {
            let entry = 6 + 16 * index
            #expect(file.littleEndian(entry, size: 1) == icon.size % 256)
            #expect(file.littleEndian(entry + 1, size: 1) == icon.size % 256)
            #expect(file.littleEndian(entry + 6, size: 2) == 32)
            #expect(file.littleEndian(entry + 12, size: 4) == expectedOffset)
            expectedOffset += file.littleEndian(entry + 8, size: 4)
        }
        #expect(file.bytes.count == expectedOffset)
    }

    @Test func onlyTheLargestImageIsPNG() {
        let data = ICOEncoder.encode(icons)
        #expect(data.suffix(7) == Data("PNG 256".utf8))
        #expect(data.range(of: Data("PNG 128".utf8)) == nil)
    }

    @Test(arguments: [16, 24, 48])
    func smallImagesAreBitmapsFromBottomToTop(size: Int) {
        let file = ByteReader(ICOEncoder.encode([.sample(size: size)]))
        let header = 22
        let colors = header + 40
        #expect(file.littleEndian(header, size: 4) == 40)
        #expect(file.littleEndian(header + 4, size: 4) == size)
        #expect(file.littleEndian(header + 8, size: 4) == size * 2)
        #expect(file.littleEndian(header + 14, size: 2) == 32)
        // The bottom left pixel is the first one.
        #expect(Array(file.bytes[colors..<colors + 4]) == [200, UInt8(size - 1), 0, 255])

        let mask = Array(file.bytes[(colors + size * size * 4)...])
        #expect(mask.count == (size + 31) / 32 * 4 * size)
        // Only the top left pixel is transparent. Its row is the last one.
        let topRow = mask.count - mask.count / size
        #expect(mask[topRow] == 0x80)
        #expect(mask.filter { $0 != 0 }.count == 1)
    }
}
