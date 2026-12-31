/// What the app asks of an image.
enum Requirement: CaseIterable, Identifiable, Sendable {
    case square
    case resolution
    case transparency
    case colorSpace
    case vector

    enum Status: Equatable, Sendable {
        case satisfied
        /// By itself, this doesn't rule out the image.
        case warning
        case failed
    }

    var id: Self { self }

    /// Nil if it doesn't apply to this kind of image.
    func status(for source: SourceImage) -> Status? {
        switch (self, source.kind) {
        case (.square, _):
            return source.isSquare ? .satisfied : .failed
        case (.vector, .svg(let containsBitmap, _)):
            return containsBitmap ? .warning : .satisfied
        case (.vector, .png), (_, .svg):
            return nil
        case (.resolution, .png):
            let supported = source.largeEnoughFormats
            if supported.isEmpty { return .failed }
            return supported.count == IconFormat.allCases.count ? .satisfied : .warning
        case (.transparency, .png(let hasAlpha, _)):
            return hasAlpha ? .satisfied : .warning
        case (.colorSpace, .png(_, let isSRGB)):
            return isSRGB ? .satisfied : .warning
        }
    }
}
