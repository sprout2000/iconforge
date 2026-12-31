import CoreGraphics
import Foundation
import ImageIO
import Testing
import UniformTypeIdentifiers
import zlib
@testable import IconForge

/// A folder for one test, removed afterwards.
final class TemporaryFolder {
    let url = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString, directoryHint: .isDirectory)

    init() throws { try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true) }

    deinit { try? FileManager.default.removeItem(at: url) }

    func write(_ data: Data, as name: String) throws -> URL {
        let file = url.appending(path: name)
        try data.write(to: file)
        return file
    }
}

enum TestImages {
    static func svg(width: Int = 24, height: Int = 24) -> Data {
        Data("""
        <svg xmlns="http://www.w3.org/2000/svg" width="\(width)" height="\(height)" viewBox="0 0 \(width) \(height)">
        <rect width="\(width / 2)" height="\(height)" fill="#ff0000"/>
        </svg>
        """.utf8)
    }

    /// The left half is red. The right half is clear, or black without alpha.
    static func bitmap(width: Int, height: Int, hasAlpha: Bool = true, colorSpace: CFString = CGColorSpace.sRGB,
                       type: UTType = .png, orientation: Int = 1) throws -> Data {
        let space = try #require(CGColorSpace(name: colorSpace))
        let alpha: CGImageAlphaInfo = hasAlpha ? .premultipliedLast : .noneSkipLast
        let context = try #require(CGContext(data: nil, width: width, height: height, bitsPerComponent: 8,
                                             bytesPerRow: 0, space: space, bitmapInfo: alpha.rawValue))
        context.setFillColor(try #require(CGColor(colorSpace: space, components: [1, 0, 0, 1])))
        context.fill(CGRect(x: 0, y: 0, width: width / 2, height: height))

        let data = NSMutableData()
        let destination = try #require(CGImageDestinationCreateWithData(data, type.identifier as CFString, 1, nil))
        CGImageDestinationAddImage(destination, try #require(context.makeImage()),
                                   [kCGImagePropertyOrientation: orientation] as CFDictionary)
        try #require(CGImageDestinationFinalize(destination))
        return data as Data
    }

    /// All chunks are right, but the compressed pixels end too early.
    static func withoutLastPixels(_ png: Data) -> Data {
        changingImageData(of: png) { [$0.prefix($0.count / 2)] }
    }

    /// A single pixel with a color from a palette.
    static func palette(hasAlpha: Bool, isInterlaced: Bool) throws -> Data {
        var pixels = [UInt8](repeating: 0, count: 100)
        var count = UInt(pixels.count)
        // The filter, and the index of the color.
        try #require(compress(&pixels, &count, [0, 0], 2) == Z_OK)
        let header: [UInt8] = [0, 0, 0, 1, 0, 0, 0, 1, 8, 3, 0, 0, isInterlaced ? 1 : 0]
        return PNGChecker.signature + chunk("IHDR", Data(header)) + chunk("PLTE", Data([255, 0, 0]))
            + (hasAlpha ? chunk("tRNS", Data([128])) : Data()) + chunk("IDAT", Data(pixels.prefix(Int(count))))
            + chunk("IEND", Data())
    }

    private static func chunk(_ type: String, _ content: Data) -> Data {
        let checked = Data(type.utf8) + content
        var result = Data()
        result.appendBigEndian(UInt32(content.count))
        result.append(checked)
        result.appendBigEndian(UInt32(crc32(0, Array(checked), UInt32(checked.count))))
        return result
    }

    /// Replaces the content of each IDAT chunk with one or more others.
    static func changingImageData(of png: Data, _ change: (Data) -> [Data]) -> Data {
        let file = ByteReader(png)
        var result = PNGChecker.signature
        var offset = result.count
        while offset < png.count {
            let length = file.bigEndian(offset, size: 4)
            let type = file.text(offset + 4, size: 4)
            let content = Data(png[offset + 8..<offset + 8 + length])
            for part in type == "IDAT" ? change(content) : [content] {
                result.append(chunk(type, part))
            }
            offset += 12 + length
        }
        return result
    }
}

extension RenderedIcon {
    func pixel(x: Int, y: Int) -> [UInt8] {
        let start = (y * size + x) * 4
        return Array(rgba[start..<start + 4])
    }
}
