import Foundation
import Testing
@testable import IconForge

struct ICNSEncoderTests {
    /// The types and contents of the elements.
    private func elements(of data: Data) -> [(type: String, content: Data)] {
        let file = ByteReader(data)
        var elements: [(String, Data)] = []
        var offset = 8
        while offset < file.bytes.count {
            let length = file.bigEndian(offset + 4, size: 4)
            elements.append((file.text(offset, size: 4), Data(file.bytes[offset + 8..<offset + length])))
            offset += length
        }
        return elements
    }

    @Test func theFileHasEverySize() {
        let data = ICNSEncoder.encode(IconFormat.icns.pixelSizes.map(RenderedIcon.sample))
        let file = ByteReader(data)
        #expect(file.text(0, size: 4) == "icns")
        #expect(file.bigEndian(4, size: 4) == data.count)

        let elements = elements(of: data)
        #expect(elements.map(\.type)
            == ["ic04", "ic05", "ic11", "ic12", "ic07", "ic13", "ic08", "ic14", "ic09", "ic10"])
        #expect(elements.dropFirst(2).map { String(decoding: $0.content, as: UTF8.self) }
            == [32, 64, 128, 256, 256, 512, 512, 1024].map { "PNG \($0)" })
    }

    @Test(arguments: [16, 32])
    func smallImagesAreCompressedChannels(size: Int) throws {
        let icon = RenderedIcon.sample(size: size)
        let content = try #require(elements(of: ICNSEncoder.encode([icon])).first?.content)
        #expect(content.prefix(4) == Data("ARGB".utf8))

        // The last byte is only there for `iconutil`.
        #expect(content.last == 0)
        let channels = decodeRunLengths(content.dropFirst(4).dropLast())
        let count = size * size
        #expect(channels.count == count * 4)
        for (position, channel) in [3, 0, 1, 2].enumerated() {
            let expected = stride(from: channel, to: icon.rgba.count, by: 4).map { icon.rgba[$0] }
            #expect(Array(channels[position * count..<(position + 1) * count]) == expected)
        }
    }
}
