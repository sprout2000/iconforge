import Foundation
import zlib

/// Finds damage that ImageIO ignores: it also returns an image if a part of the data is missing or wrong.
enum PNGChecker {
    static let signature = Data([0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A])

    /// Whether all chunks up to the end of the image are there, those with the image have the right checksum, and
    /// they contain every pixel.
    static func isComplete(_ data: Data) -> Bool { hasAlpha(data) != nil }

    /// Whether the file can hold transparency. ImageIO also adds an alpha channel to some images that have none. Nil if
    /// the image isn't complete.
    static func hasAlpha(_ data: Data) -> Bool? {
        data.withUnsafeBytes { bytes in
            var offset = signature.count
            var pixels: PixelCounter?
            var isFromXcode = false
            var hasAlpha = false
            // Each chunk has a length, a type, the content, and a checksum of the type and the content.
            while offset + 12 <= bytes.count {
                let length = Int(bigEndian(bytes, at: offset))
                guard length <= bytes.count - offset - 12 else { return nil }
                let checked = UnsafeRawBufferPointer(rebasing: bytes[offset + 4..<offset + 8 + length])
                let type = checked.prefix(4)
                let content = UnsafeRawBufferPointer(rebasing: checked.dropFirst(4))
                // A small first letter means that the image can be shown without the chunk.
                if type[0] & 0x20 == 0, checksum(checked) != bigEndian(bytes, at: offset + 8 + length) { return nil }

                switch String(decoding: type, as: UTF8.self) {
                case "CgBI": isFromXcode = true
                case "IHDR":
                    pixels = PixelCounter(header: content, hasZlibHeader: !isFromXcode)
                    // Gray or RGB with alpha.
                    hasAlpha = content.count == 13 && [4, 6].contains(content[9])
                // Transparent colors, or the alpha of each color in a palette.
                case "tRNS": hasAlpha = true
                case "IDAT": pixels?.add(content)
                case "IEND": return pixels?.isComplete == true ? hasAlpha : nil
                default: break
                }
                offset += 12 + length
            }
            return nil
        }
    }

    fileprivate static func bigEndian(_ bytes: UnsafeRawBufferPointer, at offset: Int) -> UInt32 {
        UInt32(bigEndian: bytes.loadUnaligned(fromByteOffset: offset, as: UInt32.self))
    }

    private static func checksum(_ bytes: UnsafeRawBufferPointer) -> UInt32 {
        UInt32(crc32_z(0, bytes.bindMemory(to: UInt8.self).baseAddress, bytes.count))
    }
}

/// Decompresses the pixels only to count their bytes.
private final class PixelCounter {
    /// A Double, as the size in a damaged file may be too large for an Int.
    private let expected: Double
    private var stream = z_stream()
    private var buffer = [UInt8](repeating: 0, count: 1 << 16)

    var isComplete: Bool { Double(stream.total_out) >= expected }

    /// Xcode leaves out the header of the compressed data in the PNG files of iOS apps.
    init?(header: UnsafeRawBufferPointer, hasZlibHeader: Bool) {
        guard header.count == 13, let channels = [0: 1, 2: 3, 3: 1, 4: 2, 6: 4][header[9]] else { return nil }
        let width = Int(PNGChecker.bigEndian(header, at: 0)), height = Int(PNGChecker.bigEndian(header, at: 4))
        guard width > 0, height > 0 else { return nil }
        let bitsPerPixel = channels * Int(header[8])

        // An interlaced image consists of seven smaller ones, each with every nth pixel from a starting point.
        let passes: [(x: Int, y: Int, dx: Int, dy: Int)] = header[12] == 0 ? [(0, 0, 1, 1)] : [
            (0, 0, 8, 8), (4, 0, 8, 8), (0, 4, 4, 8), (2, 0, 4, 4), (0, 2, 2, 4), (1, 0, 2, 2), (0, 1, 1, 2),
        ]
        var expected = 0.0
        for pass in passes where width > pass.x {
            let columns = (width - pass.x + pass.dx - 1) / pass.dx
            let rows = (height - pass.y + pass.dy - 1) / pass.dy
            // Each row starts with a byte for its filter.
            expected += Double(rows) * Double((columns * bitsPerPixel + 7) / 8 + 1)
        }
        self.expected = expected
        let windowBits = hasZlibHeader ? MAX_WBITS : -MAX_WBITS
        guard inflateInit2_(&stream, windowBits, ZLIB_VERSION, Int32(MemoryLayout<z_stream>.size)) == Z_OK
        else { return nil }
    }

    deinit { inflateEnd(&stream) }

    func add(_ content: UnsafeRawBufferPointer) {
        guard let start = content.bindMemory(to: UInt8.self).baseAddress else { return }
        stream.next_in = UnsafeMutablePointer(mutating: start)
        stream.avail_in = UInt32(content.count)
        var status = Z_OK
        repeat {
            buffer.withUnsafeMutableBufferPointer { output in
                stream.next_out = output.baseAddress
                stream.avail_out = UInt32(output.count)
                status = inflate(&stream, Z_NO_FLUSH)
            }
            // If the buffer isn't full, the rest is in the next chunk.
        } while status == Z_OK && stream.avail_out == 0 && !isComplete
    }
}
