/// An icon file that the app can create.
enum IconFormat: String, CaseIterable, Identifiable, Sendable {
    case ico
    case icns

    var id: Self { self }

    var fileExtension: String { rawValue }

    /// The pixel sizes that the file contains, smallest first.
    var pixelSizes: [Int] {
        switch self {
        case .ico: [16, 24, 32, 48, 64, 128, 256]
        case .icns: [16, 32, 64, 128, 256, 512, 1024]
        }
    }

    /// Windows icons usually fill the whole square.
    var allowsMargin: Bool { self == .icns }

    /// A smaller PNG would have to be enlarged.
    var minimumPixelSize: Int { pixelSizes.max() ?? 0 }
}
