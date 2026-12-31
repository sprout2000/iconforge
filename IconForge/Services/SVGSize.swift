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
        let encoding: String.Encoding = switch Array(data.prefix(2)) {
        case [0xFF, 0xFE], [0xFE, 0xFF]: .utf16
        // Without a mark, the first character is still from ASCII.
        case let start where start.last == 0: .utf16LittleEndian
        case let start where start.first == 0: .utf16BigEndian
        // Every byte is a character in Latin-1, so other encodings with ASCII letters stay as they are.
        default: .isoLatin1
        }
        // Skips instructions, comments, and the DOCTYPE, which may contain other tags.
        let rootTag = #/
            ^(?> [^<]++ | <\?.*?\?> | <!--.*?-->
               | <!DOCTYPE (?> [^\["'>] | "[^"]*" | '[^']*'
                             | \[ (?> <!--.*?--> | [^\]"'] | "[^"]*" | '[^']*' )* \] )* > )*+
            <(?:[^\s<>\/:]+:)?svg (?<attributes> (?> [^"'>] | "[^"]*" | '[^']*' )* )>
        /#.dotMatchesNewlines().matchingSemantics(.unicodeScalar)
        let attribute = /([^\s=]+)\s*=\s*(?:"([^"]*)"|'([^']*)')/.matchingSemantics(.unicodeScalar)
        guard var text = String(data: data, encoding: encoding),
              let attributes = text.firstMatch(of: rootTag)?.attributes else { return nil }

        // macOS prefers the style to the attributes. It stops reading at a mistake, so the size comes first.
        let sizes = "width:\(size.width)px;height:\(size.height)px;"
        let style = attributes.matches(of: attribute).first { $0.1.lowercased() == "style" }
        if let value = style?.2 ?? style?.3 {
            let others = value.split(separator: ";").filter { !sides.contains(name(ofDeclaration: $0)) }
            text.replaceSubrange(value.startIndex..<value.endIndex, with: sizes + others.map { $0 + ";" }.joined())
        } else {
            text.insert(contentsOf: " style=\"\(sizes)\"", at: attributes.startIndex)
        }
        return text.data(using: encoding)
    }

    private static func name(ofDeclaration declaration: Substring) -> String {
        declaration.prefix { $0 != ":" }.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    }

    /// Nil if macOS gets it right.
    private static func size(from attributes: [String: String]) -> CGSize? {
        // macOS ignores the case of the names, and prefers the style, even if it can't use the value there.
        var attributes = Dictionary(attributes.map { ($0.key.lowercased(), $0.value) }) { first, _ in first }
        for declaration in (attributes["style"] ?? "").split(separator: ";") {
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
