import Foundation
import zlib

/// Finds damage that ImageIO ignores: it also returns an image if a part of the data is missing or wrong.
enum PNGChecker {
    static let signature = Data([0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A])

    /// Whether all chunks up to the end of the image are there, and those with the image have the right checksum.
    static func isComplete(_ data: Data) -> Bool {
        data.withUnsafeBytes { bytes in
            var offset = signature.count
            // Each chunk has a length, a type, the content, and a checksum of the type and the content.
            while offset + 12 <= bytes.count {
                let length = Int(bigEndian(bytes, at: offset))
                guard length <= bytes.count - offset - 12 else { return false }
                let checked = UnsafeRawBufferPointer(rebasing: bytes[offset + 4..<offset + 8 + length])
                let type = checked.prefix(4)
                // A small first letter means that the image can be shown without the chunk.
                if type[0] & 0x20 == 0, checksum(checked) != bigEndian(bytes, at: offset + 8 + length) { return false }
                if type.elementsEqual("IEND".utf8) { return true }
                offset += 12 + length
            }
            return false
        }
    }

    private static func bigEndian(_ bytes: UnsafeRawBufferPointer, at offset: Int) -> UInt32 {
        UInt32(bigEndian: bytes.loadUnaligned(fromByteOffset: offset, as: UInt32.self))
    }

    private static func checksum(_ bytes: UnsafeRawBufferPointer) -> UInt32 {
        UInt32(crc32_z(0, bytes.bindMemory(to: UInt8.self).baseAddress, bytes.count))
    }
}
