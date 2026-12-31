import Foundation

/// Writes macOS icon files with the same kinds of images as `iconutil`.
enum ICNSEncoder {
    private struct Element {
        let type: String
        let size: Int
        var isPNG = true
    }

    /// Some sizes are there twice: once for standard displays, and once for Retina displays at half the size.
    private static let elements = [
        // macOS doesn't show these two reliably as PNG.
        Element(type: "ic04", size: 16, isPNG: false),
        Element(type: "ic05", size: 32, isPNG: false),
        Element(type: "ic11", size: 32), // 16 pt @2x
        Element(type: "ic12", size: 64), // 32 pt @2x
        Element(type: "ic07", size: 128),
        Element(type: "ic13", size: 256), // 128 pt @2x
        Element(type: "ic08", size: 256),
        Element(type: "ic14", size: 512), // 256 pt @2x
        Element(type: "ic09", size: 512),
        Element(type: "ic10", size: 1024), // 512 pt @2x
    ]

    /// Leaves out the elements whose size is missing in `icons`.
    static func encode(_ icons: [RenderedIcon]) -> Data {
        var body = Data()
        for element in elements {
            guard let icon = icons.first(where: { $0.size == element.size }) else { continue }
            body.append(chunk(element.type, element.isPNG ? icon.png : argb(icon)))
        }
        return chunk("icns", body)
    }

    /// The length includes the type and the length itself.
    private static func chunk(_ type: String, _ content: Data) -> Data {
        var data = Data(type.utf8)
        data.appendBigEndian(UInt32(content.count + 8))
        return data + content
    }

    /// The channels one after another, each compressed by itself.
    private static func argb(_ icon: RenderedIcon) -> Data {
        var data = Data("ARGB".utf8)
        for channel in [3, 0, 1, 2] {
            let values = stride(from: channel, to: icon.rgba.count, by: 4).map { icon.rgba[$0] }
            data.append(RunLengthEncoder.encode(values))
        }
        // `iconutil` doesn't read the last byte.
        return data + [0]
    }
}
