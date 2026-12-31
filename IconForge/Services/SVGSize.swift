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
        let attribute = /([^\s=]+)\s*=\s*(?:"([^"]*)"|'([^']*)')/.matchingSemantics(.unicodeScalar)
        let encoding = SVGDetector.encoding(of: data)
        guard var text = String(data: data, encoding: encoding),
              let attributes = SVGDetector.firstTag(of: text)?.attributes else { return nil }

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
        let attributes = applyingStyle(to: attributes)
        let width = attributes["width"].flatMap(Length.init), height = attributes["height"].flatMap(Length.init)
        let box = attributes["viewbox"].flatMap(box)
        switch (width?.pixels, height?.pixels) {
        case (let pixelWidth?, let pixelHeight?):
            // Units are smaller for macOS, but it only scales the drawing if there is a `viewBox`.
            if width?.scale == height?.scale, box != nil || width?.scale == 1 { return nil }
            return CGSize(width: pixelWidth, height: pixelHeight)
        case (let pixelWidth?, nil):
            return box.map { CGSize(width: pixelWidth, height: pixelWidth * $0.height / $0.width) }
        case (nil, let pixelHeight?):
            return box.map { CGSize(width: pixelHeight * $0.width / $0.height, height: pixelHeight) }
        case (nil, nil):
            // macOS takes a relative length for pixels, and a percentage for a part of the `viewBox`, or all of it if
            // there is none. That only keeps the shape if both are equal.
            return (width?.unit ?? Length.all) == (height?.unit ?? Length.all) ? nil : box
        }
    }

    /// macOS prefers the style, even if it can't use the value there.
    private static func applyingStyle(to attributes: [String: String]) -> [String: String] {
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
        return attributes
    }

    /// Like macOS, also starts a new number at a sign or a second point, and ignores what follows the four numbers.
    private static func box(_ text: String) -> CGSize? {
        text.withCString { start in
            var position = start
            var numbers: [Double] = []
            for _ in 0..<4 {
                position += strspn(position, " \t\r\n,")
                var end: UnsafeMutablePointer<CChar>?
                let number = strtod(position, &end)
                guard let end, end != position, number.isFinite else { return nil }
                numbers.append(number)
                position = UnsafePointer(end)
            }
            return numbers[2] > 0 && numbers[3] > 0 ? CGSize(width: numbers[2], height: numbers[3]) : nil
        }
    }

    /// In the coordinates of the drawing.
    static func longerSide(of root: SVGDetector.Element) -> Double? {
        let names = root.attributes.map { ($0.key.lowercased(), $0.value) }
        let attributes = applyingStyle(to: Dictionary(names) { first, _ in first })
        if let box = attributes["viewbox"].flatMap(box) { return max(box.width, box.height) }
        return sides.compactMap { attributes[$0].flatMap(Length.init)?.pixels }.max()
    }

    private struct Length {
        private static let pixelsPerUnit = [
            "px": 1, "in": 96, "cm": 96 / 2.54, "mm": 96 / 25.4, "pt": 96.0 / 72, "pc": 16,
        ]

        private static let relativeUnits: Set = ["%", "em", "rem", "ex", "ch", "vw", "vh", "vmin", "vmax"]

        /// The unit of a side that isn't given.
        static let all = percentage(100)

        private static func percentage(_ number: Double) -> String { "\(number)%" }

        /// With the number if it's a percentage.
        let unit: String
        /// The same for equal units.
        let scale: Double
        /// Nil if it depends on something else, such as the font.
        let pixels: Double?

        /// Like macOS, only needs a number at the start, and takes anything else that it doesn't know for pixels.
        init?(_ text: String) {
            let (number, rest) = text.withCString { start in
                var end: UnsafeMutablePointer<CChar>?
                let number = strtod(start, &end)
                return (number, end.map { String(cString: $0) } ?? "")
            }
            guard number.isFinite, number > 0 else { return nil }
            let name = rest.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            unit = name == "%" ? Self.percentage(number) : name
            scale = Self.pixelsPerUnit[name] ?? 1
            pixels = Self.relativeUnits.contains(name) ? nil : number * scale
        }
    }
}
