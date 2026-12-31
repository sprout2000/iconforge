import Foundation

/// Writes Windows icon files.
///
/// The 256 px image is stored as PNG and the smaller ones as bitmaps, as some Windows programs and
/// resource compilers can't read small images that are stored as PNG.
enum ICOEncoder {
    private static let headerSize = 6
    private static let entrySize = 16

    static func encode(_ icons: [RenderedIcon]) -> Data {
        let images = icons.map { $0.size >= 256 ? $0.png : bitmap($0) }

        var file = Data()
        file.appendLittleEndian(UInt16(0))
        file.appendLittleEndian(UInt16(1)) // An icon, not a cursor.
        file.appendLittleEndian(UInt16(icons.count))

        var offset = headerSize + entrySize * icons.count
        for (icon, image) in zip(icons, images) {
            // A 0 stands for 256.
            let side = UInt8(truncatingIfNeeded: icon.size)
            file.append(contentsOf: [side, side, 0, 0])
            file.appendLittleEndian(UInt16(1)) // Color planes.
            file.appendLittleEndian(UInt16(32)) // Bits per pixel.
            file.appendLittleEndian(UInt32(image.count))
            file.appendLittleEndian(UInt32(offset))
            offset += image.count
        }
        for image in images { file.append(image) }
        return file
    }

    /// A bitmap without its file header: BGRA colors, then a mask of the transparent pixels. Both start with
    /// the bottom row.
    private static func bitmap(_ icon: RenderedIcon) -> Data {
        let size = icon.size
        // Each row of the mask is padded to 32 bits.
        let maskRowSize = (size + 31) / 32 * 4

        var data = Data()
        data.appendLittleEndian(UInt32(40)) // The size of this header.
        data.appendLittleEndian(Int32(size))
        data.appendLittleEndian(Int32(size * 2)) // The colors and the mask.
        data.appendLittleEndian(UInt16(1)) // Color planes.
        data.appendLittleEndian(UInt16(32)) // Bits per pixel.
        data.appendLittleEndian(UInt32(0)) // Not compressed.
        data.appendLittleEndian(UInt32(size * size * 4 + maskRowSize * size))
        // The resolution and the palette, which aren't used.
        data.append(Data(count: 16))

        var mask = Data()
        for y in (0..<size).reversed() {
            var maskRow = [UInt8](repeating: 0, count: maskRowSize)
            for x in 0..<size {
                let pixel = (y * size + x) * 4
                let alpha = icon.rgba[pixel + 3]
                data.append(contentsOf: [icon.rgba[pixel + 2], icon.rgba[pixel + 1], icon.rgba[pixel], alpha])
                if alpha == 0 { maskRow[x / 8] |= 0x80 >> (x % 8) }
            }
            mask.append(contentsOf: maskRow)
        }
        return data + mask
    }
}
