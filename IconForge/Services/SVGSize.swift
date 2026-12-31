import Foundation

/// Completes the size of an SVG. If only one side is given, macOS takes the other from the `viewBox` without
/// scaling it, and if the units differ, it ignores them. Both also move the drawing.
enum SVGSize {
    /// Entities are replaced by their content, as Foundation may write a DOCTYPE that can't be read again.
    private static let options: XMLNode.Options = [
        .nodePreserveWhitespace, .nodePreserveCDATA, .nodeLoadExternalEntitiesNever,
    ]

    /// Returns the data unchanged if macOS gets the size right, or if there isn't enough to go by.
    static func completed(_ data: Data) -> Data {
        guard let root = SVGDetector.root(of: data), let size = size(from: root.attributes),
              // Unlike `XMLDocument`, macOS refuses nested entities that would fill the memory.
              ImageLoader.vectorRepresentation(of: data) != nil,
              let document = document(from: SVGDetector.trimmed(data)),
              let element = document.rootElement()
        else { return data }
        document.dtd = nil
        for attribute in element.attributes ?? [] {
            guard let name = attribute.name else { continue }
            switch name.lowercased() {
            case "width", "height": element.removeAttribute(forName: name)
            case "style":
                attribute.stringValue = declarations(in: attribute.stringValue ?? "")
                    .filter { !["width", "height"].contains($0.name) }
                    .map { "\($0.name):\($0.value)" }.joined(separator: ";")
            default: break
            }
        }
        for (name, value) in [("width", size.width), ("height", size.height)] {
            guard let attribute = XMLNode.attribute(withName: name, stringValue: "\(value)") as? XMLNode
            else { return data }
            element.addAttribute(attribute)
        }
        let completed = document.xmlData
        return ImageLoader.vectorRepresentation(of: completed) == nil ? data : completed
    }

    /// Unlike macOS, `XMLDocument` refuses prefixes that aren't declared, as in some SVGs that were copied from a page.
    private static func document(from data: Data) -> XMLDocument? {
        if let document = try? XMLDocument(data: data, options: options) { return document }
        // Every byte is a character in Latin-1, so other encodings with ASCII letters stay as they are.
        let isUTF16 = data.starts(with: [0xFF, 0xFE]) || data.starts(with: [0xFE, 0xFF])
        let encoding: String.Encoding = isUTF16 ? .utf16 : .isoLatin1
        guard var text = String(data: data, encoding: encoding),
              // Comments may contain the name, too.
              let name = text.ranges(of: /<!--(?s:.*?)-->|<svg(?=[\s>\/])/).first(where: { text[$0] == "<svg" }),
              let end = text[name.upperBound...].firstIndex(of: ">")
        else { return nil }
        let root = text[name.upperBound..<end]
        // May also find words in the text, but declaring too much does no harm.
        let prefixes = Set(text.matches(of: /[\s<]([A-Za-z_][A-Za-z0-9_.\-]*):[A-Za-z_]/).map(\.1))
        let missing = prefixes.filter { !["xml", "xmlns"].contains($0) && !root.contains("xmlns:\($0)") }
        let declarations = missing.map { prefix in
            " xmlns:\(prefix)=\"\(prefix == "xlink" ? "http://www.w3.org/1999/xlink" : "urn:\(prefix)")\""
        }
        text.insert(contentsOf: declarations.joined(), at: name.upperBound)
        return text.data(using: encoding).flatMap { try? XMLDocument(data: $0, options: options) }
    }

    /// The names are in lowercase.
    private static func declarations(in style: String) -> [(name: String, value: String)] {
        style.split(separator: ";").compactMap { declaration in
            let parts = declaration.split(separator: ":", maxSplits: 1).map {
                $0.trimmingCharacters(in: .whitespacesAndNewlines)
            }
            return parts.count == 2 ? (parts[0].lowercased(), parts[1]) : nil
        }
    }

    /// Nil if macOS gets it right.
    private static func size(from attributes: [String: String]) -> CGSize? {
        // macOS ignores the case of the names, and prefers the style, even if it can't use the value there.
        var attributes = Dictionary(attributes.map { ($0.key.lowercased(), $0.value) }) { first, _ in first }
        for (name, value) in declarations(in: attributes["style"] ?? "") where ["width", "height"].contains(name) {
            attributes[name] = value.replacing(/\s*!\s*important$/.ignoresCase(), with: "")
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
