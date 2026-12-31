import AppKit
import ImageIO
import UniformTypeIdentifiers

/// Draws an image at the sizes of an icon, in sRGB. An SVG is drawn anew at each size, so it stays sharp.
struct IconRenderer {
    enum RenderError: LocalizedError {
        case failed

        var errorDescription: String? { String(localized: "The image couldn’t be drawn.") }
    }

    /// The part of the side that the artwork takes in macOS icons, as in Apple's templates.
    private static let artworkScale = 824.0 / 1024

    private let aspect: Double
    private let draw: (CGContext, CGRect) -> Void

    /// Reads the image once for all sizes.
    init(_ source: SourceImage) throws {
        aspect = source.width / source.height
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
        let artwork = addsMargin ? side * Self.artworkScale : side
        let fitted = CGSize(width: artwork * min(1, aspect), height: artwork / max(1, aspect))
        draw(context, CGRect(x: (side - fitted.width) / 2, y: (side - fitted.height) / 2,
                             width: fitted.width, height: fitted.height))

        guard let pixels = context.data, let image = context.makeImage() else { throw RenderError.failed }
        let rgba = Array(UnsafeRawBufferPointer(start: pixels, count: size * size * 4))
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
