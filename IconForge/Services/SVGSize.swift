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
              let document = try? XMLDocument(data: SVGDetector.trimmed(data), options: options),
              let element = document.rootElement()
        else { return data }
        document.dtd = nil
        for (name, value) in [("width", size.width), ("height", size.height)] {
            guard let attribute = XMLNode.attribute(withName: name, stringValue: "\(value)") as? XMLNode
            else { return data }
            element.removeAttribute(forName: name)
            element.addAttribute(attribute)
        }
        let completed = document.xmlData
        return ImageLoader.vectorRepresentation(of: completed) == nil ? data : completed
    }

    /// Nil if macOS gets it right.
    private static func size(from attributes: [String: String]) -> CGSize? {
        let width = attributes["width"].flatMap(Length.init)
        let height = attributes["height"].flatMap(Length.init)
        if let width, let height {
            return width.scale == height.scale ? nil : CGSize(width: width.pixels, height: height.pixels)
        }
        let box = (attributes["viewBox"] ?? "").split { $0.isWhitespace || $0 == "," }.compactMap { Double($0) }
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
