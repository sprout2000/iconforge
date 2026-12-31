import AppKit
import ImageIO

/// Opens images and finds out what the requirements ask for.
enum ImageLoader {
    enum LoadError: LocalizedError, Equatable {
        case unsupported
        case damaged

        var errorDescription: String? {
            switch self {
            case .unsupported: String(localized: "This file isn’t a PNG or SVG image.")
            case .damaged: String(localized: "This image can’t be read. The file may be damaged.")
            }
        }
    }

    private static let pngSignature = Data([0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A])
    /// The type of the last chunk.
    private static let pngEnd = Data("IEND".utf8)

    /// Goes by what the file contains, as its name may be wrong.
    static func load(_ url: URL) throws -> SourceImage {
        let data = try Data(contentsOf: url)
        if data.starts(with: pngSignature) { return try png(data, url: url) }
        if data.range(of: Data("<svg".utf8)) != nil { return try svg(data, url: url) }
        throw LoadError.unsupported
    }

    /// Reads the drawing of an SVG file.
    static func vectorRepresentation(of data: Data) -> NSImageRep? {
        guard let representation = NSImage(data: data)?.representations.first,
              !(representation is NSBitmapImageRep),
              representation.size.width > 0, representation.size.height > 0
        else { return nil }
        return representation
    }

    static func bitmap(of data: Data) -> CGImage? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil) else { return nil }
        return CGImageSourceCreateImageAtIndex(source, 0, nil)
    }

    private static func svg(_ data: Data, url: URL) throws -> SourceImage {
        guard let size = vectorRepresentation(of: data)?.size else { throw LoadError.damaged }
        return SourceImage(url: url, data: data, kind: .svg, width: size.width, height: size.height)
    }

    private static func png(_ data: Data, url: URL) throws -> SourceImage {
        // ImageIO also opens a file that was cut off, but a part of the image is missing.
        guard data.range(of: pngEnd, options: .backwards) != nil,
              let source = CGImageSourceCreateWithData(data as CFData, nil),
              let image = CGImageSourceCreateImageAtIndex(source, 0, nil)
        else { throw LoadError.damaged }

        let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any]
        let profile = properties?[kCGImagePropertyProfileName] as? String
        let hasAlpha = ![.none, .noneSkipFirst, .noneSkipLast].contains(image.alphaInfo)
        return SourceImage(url: url, data: data,
                           kind: .png(hasAlpha: hasAlpha, isSRGB: isSRGB(image.colorSpace, profile: profile)),
                           width: Double(image.width), height: Double(image.height))
    }

    private static func isSRGB(_ colorSpace: CGColorSpace?, profile: String?) -> Bool {
        guard let colorSpace, colorSpace.model == .rgb || colorSpace.model == .indexed else { return false }
        if colorSpace.name == CGColorSpace.sRGB { return true }
        // Colors without a profile are taken as sRGB.
        guard let profile else { return true }
        return profile.hasPrefix("sRGB")
    }
}
