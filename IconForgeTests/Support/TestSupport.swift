import Foundation
@testable import IconForge

/// Reads the numbers of a file at given offsets.
struct ByteReader {
    let bytes: [UInt8]

    init(_ data: Data) { bytes = Array(data) }

    func littleEndian(_ offset: Int, size: Int) -> Int {
        bytes[offset..<offset + size].reversed().reduce(0) { $0 << 8 | Int($1) }
    }

    func bigEndian(_ offset: Int, size: Int) -> Int {
        bytes[offset..<offset + size].reduce(0) { $0 << 8 | Int($1) }
    }

    func text(_ offset: Int, size: Int) -> String {
        String(decoding: bytes[offset..<offset + size], as: UTF8.self)
    }
}

extension RenderedIcon {
    /// Each pixel gets a different color. The top left one is transparent. The PNG is only a placeholder.
    static func sample(size: Int) -> RenderedIcon {
        let rgba = (0..<size * size).flatMap { index -> [UInt8] in
            let (x, y) = (index % size, index / size)
            return [UInt8(x % 256), UInt8(y % 256), 200, index == 0 ? 0 : 255]
        }
        return RenderedIcon(size: size, rgba: rgba, png: Data("PNG \(size)".utf8))
    }
}

extension SourceImage {
    static func sample(_ kind: Kind = .png(hasAlpha: true, isSRGB: true),
                       width: Double = 1024, height: Double = 1024) -> SourceImage {
        SourceImage(url: URL(fileURLWithPath: "/tmp/sample"), data: Data(), kind: kind, width: width, height: height)
    }
}
