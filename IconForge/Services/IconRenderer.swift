import AppKit
import ImageIO
import UniformTypeIdentifiers

/// Draws an image at the sizes of an icon, in sRGB. An SVG is drawn anew at each size, so it stays sharp.
enum IconRenderer {
    enum RenderError: LocalizedError {
        case failed

        var errorDescription: String? { String(localized: "The image couldn’t be drawn.") }
    }

    /// An image that isn't square is centered.
    static func render(_ source: SourceImage, sizes: some Sequence<Int>) throws -> [RenderedIcon] {
        let draw = try drawing(of: source)
        return try sizes.map { try render(size: $0, aspect: source.width / source.height, draw: draw) }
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

    private static func render(size: Int, aspect: Double, draw: (CGContext, CGRect) -> Void) throws -> RenderedIcon {
        guard let colorSpace = CGColorSpace(name: CGColorSpace.sRGB),
              let context = CGContext(data: nil, width: size, height: size, bitsPerComponent: 8,
                                      bytesPerRow: size * 4, space: colorSpace,
                                      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
        else { throw RenderError.failed }
        context.interpolationQuality = .high

        let side = Double(size)
        let fitted = CGSize(width: side * min(1, aspect), height: side / max(1, aspect))
        draw(context, CGRect(x: (side - fitted.width) / 2, y: (side - fitted.height) / 2,
                             width: fitted.width, height: fitted.height))

        guard let pixels = context.data, let image = context.makeImage() else { throw RenderError.failed }
        let rgba = Array(UnsafeRawBufferPointer(start: pixels, count: size * size * 4))
        return RenderedIcon(size: size, rgba: unpremultiplied(rgba), png: try png(image))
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
