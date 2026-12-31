import AppKit
import ImageIO

/// Opens images and finds out what the requirements ask for.
enum ImageLoader {
    enum LoadError: LocalizedError, Equatable {
        case unsupported
        case damaged
        case tooLarge
        case blank

        var errorDescription: String? {
            switch self {
            case .unsupported: String(localized: "This file isn’t a PNG or SVG image.")
            case .damaged: String(localized: "This image can’t be read. The file may be damaged.")
            case .tooLarge:
                String(localized: """
                This SVG can’t be read. It may contain more data than macOS supports, such as images of more than \
                about 7 MB in total, or be damaged.
                """)
            case .blank: String(localized: "Nothing is visible in this SVG. macOS may not support what it uses.")
            }
        }
    }

    /// In bytes. macOS can't read an SVG if its long attributes, such as images and paths, exceed this together.
    private static let readableAttributes = 10_000_000

    /// Enough to recognize an SVG, even after long comments.
    private static let beginningSize = 1 << 20

    /// Goes by what the file contains, as its name may be wrong.
    static func load(_ url: URL) throws -> SourceImage {
        let url = try original(of: url)
        // Other files, such as videos, may be too large to read as a whole.
        let beginning = try beginning(of: url)
        let isPNG = beginning.starts(with: PNGChecker.signature)
        guard isPNG || SVGDetector.isSVG(beginning) else { throw LoadError.unsupported }

        let data = try Data(contentsOf: url)
        return try isPNG ? png(data, url: url) : svg(data, url: url)
    }

    private static func beginning(of url: URL) throws -> Data {
        // Fails with better messages than FileHandle. The content isn't touched: if the volume is gone by then, reading
        // mapped memory crashes.
        _ = try Data(contentsOf: url, options: .alwaysMapped)
        return try FileHandle(forReadingFrom: url).read(upToCount: beginningSize) ?? Data()
    }

    /// Follows an alias from the Finder, also if a symbolic link leads to it. The system follows other links by itself.
    private static func original(of url: URL) throws -> URL {
        // Symbolic links count as aliases, too.
        let file = url.resolvingSymlinksInPath()
        guard (try? file.resourceValues(forKeys: [.isAliasFileKey]))?.isAliasFile == true else { return url }
        return try URL(resolvingAliasFileAt: file, options: .withoutUI)
    }

    /// Reads the drawing of an SVG file.
    static func vectorRepresentation(of data: Data) -> NSImageRep? {
        guard let representation = NSImage(data: data)?.representations.first,
              !(representation is NSBitmapImageRep),
              representation.size.width > 0, representation.size.height > 0
        else { return nil }
        return representation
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
        guard let size = vectorRepresentation(of: data)?.size else {
            throw data.count > readableAttributes ? LoadError.tooLarge : .damaged
        }
        return SourceImage(url: url, data: data, kind: .svg(SVGDetector.images(in: data)),
                           width: size.width, height: size.height)
    }

    private static func png(_ data: Data, url: URL) throws -> SourceImage {
        guard let mayHaveAlpha = PNGChecker.hasAlpha(data),
              let source = CGImageSourceCreateWithData(data as CFData, nil),
              let image = CGImageSourceCreateImageAtIndex(source, 0, nil)
        else { throw LoadError.damaged }

        let properties = properties(of: source)
        let isTurned = orientation(in: properties) >= 5
        let profile = properties[kCGImagePropertyProfileName] as? String
        // ImageIO adds an alpha channel to some images that have none, but knows which chunks it had to ignore.
        let hasAlpha = mayHaveAlpha && ![.none, .noneSkipFirst, .noneSkipLast].contains(image.alphaInfo)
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
