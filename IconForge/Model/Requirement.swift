/// What the app asks of an image.
enum Requirement: CaseIterable, Identifiable, Sendable {
    case square
    case resolution
    case transparency
    case colorSpace
    case vector

    enum Status: Equatable, Sendable {
        case satisfied
        /// The image can still be used.
        case warning
        case failed
        /// Doesn't apply to this kind of image.
        case notApplicable
    }

    var id: Self { self }

    func status(for source: SourceImage) -> Status {
        switch (self, source.kind) {
        case (.square, _):
            return source.isSquare ? .satisfied : .failed
        case (.vector, .svg):
            return .satisfied
        case (.vector, .png), (_, .svg):
            return .notApplicable
        case (.resolution, .png):
            let shortSide = Int(min(source.width, source.height))
            let supported = IconFormat.allCases.filter { shortSide >= $0.minimumPixelSize }
            if supported.isEmpty { return .failed }
            return supported.count == IconFormat.allCases.count ? .satisfied : .warning
        case (.transparency, .png(let hasAlpha, _)):
            return hasAlpha ? .satisfied : .warning
        case (.colorSpace, .png(_, let isSRGB)):
            return isSRGB ? .satisfied : .warning
        }
    }
}
