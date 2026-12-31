import Foundation

extension URL {
    /// The name as the Finder shows it. On disk, a slash is stored as a colon.
    var shownName: String { lastPathComponent.replacingOccurrences(of: ":", with: "/") }
}
