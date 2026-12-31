import Foundation

/// The image that the user chose, and what decides whether it can become an icon.
struct SourceImage: Equatable, Sendable {
    enum Kind: Equatable, Sendable {
        case png(hasAlpha: Bool, isSRGB: Bool)
        case svg
    }

    let url: URL
    let data: Data
    let kind: Kind
    /// In pixels for a PNG, and in the units of the file for an SVG.
    let width: Double
    let height: Double

    var isVector: Bool { kind == .svg }

    /// The size of an SVG may be a fraction, so it can be slightly off.
    var isSquare: Bool { abs(width - height) <= max(width, height) * 0.001 }

    var availableFormats: Set<IconFormat> {
        guard isSquare else { return [] }
        return Set(IconFormat.allCases.filter { isVector || Int(width) >= $0.minimumPixelSize })
    }
}
