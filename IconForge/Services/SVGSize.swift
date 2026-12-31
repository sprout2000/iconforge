import Foundation

/// Completes the size of an SVG. If only one side is given, macOS takes the other from the `viewBox` without
/// scaling it, and if the units differ, it ignores them. Both also move the drawing.
enum SVGSize {
    private static let sides: Set = ["width", "height"]

    /// Returns the data unchanged if macOS gets the size right, or if there isn't enough to go by.
    static func completed(_ data: Data) -> Data {
        guard let root = SVGDetector.root(of: data), let size = size(from: root.attributes),
              let completed = setting(size, in: data), ImageLoader.vectorRepresentation(of: completed) != nil
        else { return data }
        return completed
    }

    /// Only changes the outermost tag, as Foundation refuses or changes some files that macOS can draw.
    private static func setting(_ size: CGSize, in data: Data) -> Data? {
        // The mark or the first character, which is from ASCII, shows the order of the bytes in UTF-16.
        let encoding: String.Encoding = switch (data.first, data.dropFirst().first) {
        // Foundation doesn't recognize other kinds of UTF-32.
        case (0, 0): .utf32BigEndian
        case (0xFF, 0xFE), (_, 0): .utf16LittleEndian
        case (0xFE, 0xFF), (0, _): .utf16BigEndian
        // Every byte is a character in Latin-1, so other encodings with ASCII letters stay as they are.
        default: .isoLatin1
        }
        // Skips instructions, comments, and the DOCTYPE, which may contain other tags.
        let rootTag = #/
            ^(?> [^<]++ | <\?.*?\?> | <!--.*?-->
               | <!DOCTYPE (?> [^\["'>] | "[^"]*" | '[^']*'
                             | \[ (?> <!--.*?--> | <\?.*?\?> | [^\]"'] | "[^"]*" | '[^']*' )* \] )* > )*+
            <(?:[^\s<>\/:]+:)?svg (?<attributes> (?> [^"'>] | "[^"]*" | '[^']*' )* )>
        /#.dotMatchesNewlines().matchingSemantics(.unicodeScalar)
        let attribute = /([^\s=]+)\s*=\s*(?:"([^"]*)"|'([^']*)')/.matchingSemantics(.unicodeScalar)
        guard var text = String(data: data, encoding: encoding),
              let attributes = text.firstMatch(of: rootTag)?.attributes else { return nil }

        var style = ""
        let others = attributes.replacing(attribute) { match in
            let name = match.1.lowercased()
            if name == "style" { style = String(match.2 ?? match.3 ?? "") }
            return name == "style" || sides.contains(name) ? "" : match.0
        }
        // macOS stops reading the style at a mistake, so the size comes first.
        // A semicolon may also end an entity. Those are replaced meanwhile by a character that XML doesn't allow.
        let masked = style.replacing(/&([^;&\s]+);/) { "&\($0.1)\0" }
        let declarations = ["width:\(size.width)px", "height:\(size.height)px"]
            + masked.split(separator: ";", omittingEmptySubsequences: false)
            .filter { !sides.contains(name(ofDeclaration: $0.replacing(/&[^\0]+\0/, with: ""))) }
            .map { $0.replacing("\0", with: ";") }
        let quote = style.contains("\"") ? "'" : "\""
        let completed = " width=\"\(size.width)\" height=\"\(size.height)\""
            + " style=\(quote)\(declarations.joined(separator: ";"))\(quote)\(others)"
        text.replaceSubrange(attributes.startIndex..<attributes.endIndex, with: completed)
        return text.data(using: encoding)
    }

    private static func name(ofDeclaration declaration: Substring) -> String {
        declaration.prefix { $0 != ":" }.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    }

    /// Nil if macOS gets it right.
    private static func size(from attributes: [String: String]) -> CGSize? {
        // macOS ignores the case of the names, and prefers the style, even if it can't use the value there.
        var attributes = Dictionary(attributes.map { ($0.key.lowercased(), $0.value) }) { first, _ in first }
        for declaration in (attributes["style"] ?? "").split(separator: ";", omittingEmptySubsequences: false) {
            // macOS doesn't read on after a mistake.
            guard declaration.contains(":") else { break }
            let name = name(ofDeclaration: declaration)
            guard sides.contains(name) else { continue }
            // Leaves out "!important".
            attributes[name] = String(declaration.drop { $0 != ":" }.dropFirst().prefix { $0 != "!" })
        }
        let width = attributes["width"].flatMap(Length.init)
        let height = attributes["height"].flatMap(Length.init)
        if let width, let height {
            return width.scale == height.scale ? nil : CGSize(width: width.pixels, height: height.pixels)
        }
        let box = (attributes["viewbox"] ?? "").split { $0.isWhitespace || $0 == "," }.compactMap { Double($0) }
        guard box.count == 4, box[2] > 0, box[3] > 0 else { return nil }
        if let width { return CGSize(width: width.pixels, height: width.pixels * box[3] / box[2]) }
        if let height { return CGSize(width: height.pixels * box[2] / box[3], height: height.pixels) }
        return nil
    }

    /// A length that doesn't depend on anything else, unlike a percentage.
    private struct Length {
        private static let pixelsPerUnit = [
            "px": 1, "in": 96, "cm": 96 / 2.54, "mm": 96 / 25.4, "pt": 96.0 / 72, "pc": 16,
        ]

        /// The same for equal units.
        let scale: Double
        let pixels: Double

        init?(_ text: String) {
            let text = text.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            let unit = Self.pixelsPerUnit[String(text.suffix(2))]
            guard let number = Double(unit == nil ? text : String(text.dropLast(2))), number.isFinite, number > 0
            else { return nil }
            scale = unit ?? 1
            pixels = number * scale
        }
    }
}
