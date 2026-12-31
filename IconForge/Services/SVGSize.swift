import Foundation

/// Completes the size of an SVG. If only one side is given, macOS takes the other from the `viewBox` without
/// scaling it, and if the units differ, it ignores them. Both also move the drawing.
enum SVGSize {
    private static let sides: Set = ["width", "height"]

    /// Returns the data unchanged if macOS gets the size right, or if there isn't enough to go by.
    static func completed(_ data: Data) -> Data {
        guard let root = SVGDetector.root(of: data) else { return data }
        // macOS ignores the case of the names. If there are several spellings, the last one counts, but the order isn't
        // known here.
        let relevant = root.attributes.map { ($0.key.lowercased(), $0.value) }
            .filter { sides.contains($0.0) || ["style", "viewbox"].contains($0.0) }
        let attributes = Dictionary(relevant) { first, _ in first }
        guard relevant.allSatisfy({ attributes[$0.0] == $0.1 }), let size = size(from: attributes),
              let completed = setting(size, style: attributes["style"] ?? "", in: data),
              ImageLoader.vectorRepresentation(of: completed) != nil
        else { return data }
        return completed
    }

    /// Only changes the outermost tag, as Foundation refuses or changes some files that macOS can draw. The style is
    /// without entities, as these may contain any part of it.
    private static func setting(_ size: CGSize, style: String, in data: Data) -> Data? {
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

        let others = attributes.replacing(attribute) { match in
            let name = match.1.lowercased()
            return name == "style" || sides.contains(name) ? "" : match.0
        }
        // macOS stops reading the style at a mistake, so the size comes first.
        let declarations = ["width:\(size.width)px", "height:\(size.height)px"]
            + style.split(separator: ";", omittingEmptySubsequences: false)
            .filter { !sides.contains(name(ofDeclaration: $0)) }.map(String.init)
        let completed = " width=\"\(size.width)\" height=\"\(size.height)\""
            + " style=\"\(escaped(declarations.joined(separator: ";")))\"\(others)"
        text.replaceSubrange(attributes.startIndex..<attributes.endIndex, with: completed)
        return text.data(using: encoding)
    }

    /// Only has ASCII, which is the same in every encoding.
    private static func escaped(_ value: String) -> String {
        value.unicodeScalars.map { scalar in
            scalar.isASCII && !"&<\"".unicodeScalars.contains(scalar) ? String(scalar) : "&#\(scalar.value);"
        }.joined()
    }

    private static func name(ofDeclaration declaration: Substring) -> String {
        declaration.prefix { $0 != ":" }.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    }

    /// Nil if macOS gets it right.
    private static func size(from attributes: [String: String]) -> CGSize? {
        // macOS prefers the style, even if it can't use the value there.
        var attributes = attributes
        for declaration in (attributes["style"] ?? "").split(separator: ";", omittingEmptySubsequences: false) {
            // macOS doesn't read on after a mistake.
            guard declaration.contains(":") else { break }
            let name = name(ofDeclaration: declaration)
            let value = declaration.drop { $0 != ":" }.dropFirst()
            // macOS ignores an empty value.
            guard sides.contains(name), !value.allSatisfy(\.isWhitespace) else { continue }
            // Leaves out "!important".
            attributes[name] = String(value.prefix { $0 != "!" })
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

        private static let relativeUnits: Set = ["%", "em", "rem", "ex", "ch", "vw", "vh", "vmin", "vmax"]

        /// The same for equal units.
        let scale: Double
        let pixels: Double

        /// Like macOS, only needs a number at the start, and takes anything else that it doesn't know for pixels.
        init?(_ text: String) {
            let (number, unit) = text.withCString { start in
                var end: UnsafeMutablePointer<CChar>?
                let number = strtod(start, &end)
                return (number, end.map { String(cString: $0) } ?? "")
            }
            let name = unit.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            guard number.isFinite, number > 0, !Self.relativeUnits.contains(name) else { return nil }
            scale = Self.pixelsPerUnit[name] ?? 1
            pixels = number * scale
        }
    }
}
