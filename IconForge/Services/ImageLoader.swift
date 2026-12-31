import AppKit
import ImageIO

/// Opens images and finds out what the requirements ask for.
enum ImageLoader {
    enum LoadError: LocalizedError, Equatable {
        case unsupported
        case damaged
        case blank

        var errorDescription: String? {
            switch self {
            case .unsupported: String(localized: "This file isn’t a PNG or SVG image.")
            case .damaged: String(localized: "This image can’t be read. The file may be damaged.")
            case .blank: String(localized: "Nothing is visible in this SVG. macOS may not support what it uses.")
            }
        }
    }

    /// Enough to recognize an SVG, even after long comments.
    private static let beginningSize = 1 << 20

    /// Goes by what the file contains, as its name may be wrong.
    static func load(_ url: URL) throws -> SourceImage {
        let url = try original(of: url)
        // Other files, such as videos, may be too large to read as a whole.
        let beginning = try Data(Data(contentsOf: url, options: .alwaysMapped).prefix(beginningSize))
        let isPNG = beginning.starts(with: PNGChecker.signature)
        guard isPNG || SVGDetector.isSVG(beginning) else { throw LoadError.unsupported }

        let data = try Data(contentsOf: url)
        return try isPNG ? png(data, url: url) : svg(data, url: url)
    }

    /// Follows an alias from the Finder. The system follows symbolic links by itself.
    private static func original(of url: URL) throws -> URL {
        let values = try? url.resourceValues(forKeys: [.isAliasFileKey, .isSymbolicLinkKey])
        guard values?.isAliasFile == true, values?.isSymbolicLink != true else { return url }
        return try URL(resolvingAliasFileAt: url, options: .withoutUI)
    }

    /// Reads the drawing of an SVG file.
    static func vectorRepresentation(of data: Data) -> NSImageRep? {
        guard let representation = NSImage(data: data)?.representations.first,
              !(representation is NSBitmapImageRep),
              representation.size.width > 0, representation.size.height > 0
        else { return nil }
        return representation
    }

    static func isBitmap(_ data: Data) -> Bool {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil) else { return false }
        return CGImageSourceCreateImageAtIndex(source, 0, nil) != nil
    }

    /// Turns the image if the file says so.
    static func bitmap(of data: Data) -> CGImage? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil),
              let image = CGImageSourceCreateImageAtIndex(source, 0, nil)
        else { return nil }
        guard orientation(in: properties(of: source)) != 1 else { return image }
        return CGImageSourceCreateThumbnailAtIndex(source, 0, [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: max(image.width, image.height),
        ] as CFDictionary)
    }

    private static func properties(of source: CGImageSource) -> [CFString: Any] {
        CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any] ?? [:]
    }

    /// From 1, which is upright, to 8. From 5, the width and height are swapped.
    private static func orientation(in properties: [CFString: Any]) -> Int {
        properties[kCGImagePropertyOrientation] as? Int ?? 1
    }

    private static func svg(_ data: Data, url: URL) throws -> SourceImage {
        let data = SVGSize.completed(data)
        guard let size = vectorRepresentation(of: data)?.size else { throw LoadError.damaged }
        return SourceImage(url: url, data: data, kind: .svg(SVGDetector.images(in: data)),
                           width: size.width, height: size.height)
    }

    private static func png(_ data: Data, url: URL) throws -> SourceImage {
        guard PNGChecker.isComplete(data),
              let source = CGImageSourceCreateWithData(data as CFData, nil),
              let image = CGImageSourceCreateImageAtIndex(source, 0, nil)
        else { throw LoadError.damaged }

        let properties = properties(of: source)
        let isTurned = orientation(in: properties) >= 5
        let profile = properties[kCGImagePropertyProfileName] as? String
        let hasAlpha = ![.none, .noneSkipFirst, .noneSkipLast].contains(image.alphaInfo)
        return SourceImage(url: url, data: data,
                           kind: .png(hasAlpha: hasAlpha, isSRGB: isSRGB(image.colorSpace, profile: profile)),
                           width: Double(isTurned ? image.height : image.width),
                           height: Double(isTurned ? image.width : image.height))
    }

    private static func isSRGB(_ colorSpace: CGColorSpace?, profile: String?) -> Bool {
        guard let colorSpace = colorSpace?.baseColorSpace ?? colorSpace, colorSpace.model == .rgb else { return false }
        // Colors without a profile are taken as sRGB.
        if colorSpace.name == CGColorSpace.sRGB || profile == nil { return true }
        // Profiles for sRGB have many names, so compare some colors. None is so strong that sRGB can't show it.
        guard let sRGB = CGColorSpace(name: CGColorSpace.sRGB) else { return false }
        let samples: [[CGFloat]] = [[0.6, 0.3, 0.3], [0.3, 0.6, 0.3], [0.3, 0.3, 0.6], [0.1, 0.1, 0.1], [0.5, 0.5, 0.5]]
        return samples.allSatisfy { sample in
            let color = CGColor(colorSpace: colorSpace, components: sample + [1])
            guard let converted = color?.converted(to: sRGB, intent: .relativeColorimetric, options: nil)?.components
            else { return false }
            return zip(sample, converted).allSatisfy { abs($0 - $1) < 0.01 }
        }
    }
}
