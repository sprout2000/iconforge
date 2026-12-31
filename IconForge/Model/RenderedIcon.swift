import Foundation

/// A square image, drawn at one of the sizes of an icon.
struct RenderedIcon: Equatable, Sendable {
    let size: Int
    /// 8 bits per channel in RGBA order, top row first. Colors aren't premultiplied by alpha.
    let rgba: [UInt8]
    let png: Data

    var isBlank: Bool { stride(from: 3, to: rgba.count, by: 4).allSatisfy { rgba[$0] == 0 } }
}

/// Undoes the premultiplication by alpha. Core Graphics can only draw with it, but icon files are without it.
func unpremultiplied(_ rgba: [UInt8]) -> [UInt8] {
    var result = rgba
    for pixel in stride(from: 0, to: result.count - 3, by: 4) {
        let alpha = Int(result[pixel + 3])
        guard alpha > 0, alpha < 255 else { continue }
        for channel in pixel..<pixel + 3 {
            result[channel] = UInt8(min(255, (Int(result[channel]) * 255 + alpha / 2) / alpha))
        }
    }
    return result
}
