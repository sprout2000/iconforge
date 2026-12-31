import Foundation

/// The image that the user chose, and what decides whether it can become an icon.
struct SourceImage: Equatable, Sendable {
    enum Kind: Equatable, Sendable {
        case png(hasAlpha: Bool, isSRGB: Bool)
        /// A bitmap inside isn't drawn anew at each size. In place of a missing image, there is a crossed red box or
        /// nothing.
        case svg(containsBitmap: Bool = false, missesImages: Bool = false)
    }

    let url: URL
    let data: Data
    let kind: Kind
    /// In pixels for a PNG, and in the units of the file for an SVG.
    let width: Double
    let height: Double

    var isVector: Bool { if case .svg = kind { true } else { false } }

    var missesImages: Bool { if case .svg(_, missesImages: true) = kind { true } else { false } }

    /// The size of an SVG may be a fraction, so it can be slightly off.
    var isSquare: Bool { abs(width - height) <= max(width, height) * 0.001 }

    /// The formats that the image is large enough for, even if it isn't square. The shorter side counts.
    var largeEnoughFormats: Set<IconFormat> {
        Set(IconFormat.allCases.filter { isVector || min(width, height) >= Double($0.minimumPixelSize) })
    }

    var availableFormats: Set<IconFormat> { isSquare ? largeEnoughFormats : [] }
}
