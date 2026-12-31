import AppKit
import ImageIO
import UniformTypeIdentifiers

/// Draws an image at the sizes of an icon, in sRGB. An SVG is drawn anew at each size, so it stays sharp.
struct IconRenderer {
    enum RenderError: LocalizedError {
        case failed
        case blank

        var errorDescription: String? {
            switch self {
            case .failed: String(localized: "The image couldn’t be drawn.")
            case .blank: String(localized: "Nothing is visible in this SVG. macOS may not support what it uses.")
            }
        }
    }

    /// The part of the side that the artwork takes in macOS icons, as in Apple's templates.
    private static let artworkScale = 824.0 / 1024

    private let aspect: Double
    private let draw: (CGContext, CGRect) -> Void

    /// Reads the image once for all sizes.
    init(_ source: SourceImage) throws {
        // Otherwise, the edges of an image that is slightly off would be half transparent.
        aspect = source.isSquare ? 1 : source.width / source.height
        draw = try Self.drawing(of: source)
    }

    func icons(sizes: some Sequence<Int>, addsMargin: Bool = false) throws -> [RenderedIcon] {
        try sizes.map { try icon(size: $0, addsMargin: addsMargin) }
    }

    private static func drawing(of source: SourceImage) throws -> (CGContext, CGRect) -> Void {
        switch source.kind {
        case .svg:
            guard let representation = ImageLoader.vectorRepresentation(of: source.data) else {
                throw RenderError.failed
            }
            return { context, rect in
                NSGraphicsContext.saveGraphicsState()
                NSGraphicsContext.current = NSGraphicsContext(cgContext: context, flipped: false)
                representation.draw(in: rect)
                NSGraphicsContext.restoreGraphicsState()
            }
        case .png:
            guard let image = ImageLoader.bitmap(of: source.data) else { throw RenderError.failed }
            return { context, rect in context.draw(image, in: rect) }
        }
    }

    /// An image that isn't square is centered. The margin is transparent.
    func icon(size: Int, addsMargin: Bool = false) throws -> RenderedIcon {
        guard let colorSpace = CGColorSpace(name: CGColorSpace.sRGB),
              let context = CGContext(data: nil, width: size, height: size, bitsPerComponent: 8,
                                      bytesPerRow: size * 4, space: colorSpace,
                                      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
        else { throw RenderError.failed }
        context.interpolationQuality = .high

        let side = Double(size)
        // Whole pixels keep the edges sharp.
        let margin = addsMargin ? (side * (1 - Self.artworkScale) / 2).rounded() : 0
        let artwork = side - 2 * margin
        let fitted = CGSize(width: artwork * min(1, aspect), height: artwork / max(1, aspect))
        draw(context, CGRect(x: (side - fitted.width) / 2, y: (side - fitted.height) / 2,
                             width: fitted.width, height: fitted.height))

        guard let image = context.makeImage() else { throw RenderError.failed }
        // The pixels belong to the context.
        let rgba = try withExtendedLifetime(context) {
            guard let pixels = context.data else { throw RenderError.failed }
            return Array(UnsafeRawBufferPointer(start: pixels, count: size * size * 4))
        }
        return RenderedIcon(size: size, rgba: unpremultiplied(rgba), png: try Self.png(image))
    }

    private static func png(_ image: CGImage) throws -> Data {
        let data = NSMutableData()
        guard let destination = CGImageDestinationCreateWithData(data, UTType.png.identifier as CFString, 1, nil)
        else { throw RenderError.failed }
        CGImageDestinationAddImage(destination, image, nil)
        guard CGImageDestinationFinalize(destination) else { throw RenderError.failed }
        return data as Data
    }
}
