import Foundation

/// The image that the user chose, and what decides whether it can become an icon.
struct SourceImage: Equatable, Sendable {
    enum Kind: Equatable, Sendable {
        case png(hasAlpha: Bool, isSRGB: Bool)
        case svg(SVGImages = [])
    }

    /// What an SVG shows besides vectors.
    struct SVGImages: OptionSet, Sendable {
        let rawValue: Int

        /// Bitmaps, and what macOS turns into one before scaling it. They aren't drawn anew at each size.
        static let blurry = Self(rawValue: 1)
        /// In another file, or can't be read. macOS draws a crossed red box instead, or nothing.
        static let missing = Self(rawValue: 2)
        static let all: Self = [.blurry, .missing]
    }

    let url: URL
    let data: Data
    let kind: Kind
    /// In pixels for a PNG, and in the units of the file for an SVG.
    let width: Double
    let height: Double

    var isVector: Bool { if case .svg = kind { true } else { false } }

    var missesImages: Bool { if case .svg(let images) = kind { images.contains(.missing) } else { false } }

    /// The size of an SVG may be a fraction, so it can be slightly off.
    var isSquare: Bool { abs(width - height) <= max(width, height) * 0.001 }

    /// The formats that the image is large enough for, even if it isn't square. The shorter side counts.
    var largeEnoughFormats: Set<IconFormat> {
        Set(IconFormat.allCases.filter { isVector || min(width, height) >= Double($0.minimumPixelSize) })
    }

    var availableFormats: Set<IconFormat> { isSquare ? largeEnoughFormats : [] }
}
