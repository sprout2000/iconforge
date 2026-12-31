import Foundation

/// Completes the size of an SVG. If only one side is given, macOS takes the other from the `viewBox` without
/// scaling it, and if the units differ, it ignores them. Both also move the drawing.
enum SVGSize {
    /// Returns the data unchanged if macOS gets the size right, or if there isn't enough to go by.
    static func completed(_ data: Data) -> Data {
        guard let root = SVGDetector.root(of: data), let size = size(from: root.attributes),
              let document = try? XMLDocument(data: SVGDetector.trimmed(data),
                                              options: [.nodePreserveAll, .nodeLoadExternalEntitiesNever]),
              let element = document.rootElement()
        else { return data }
        for (name, value) in [("width", size.width), ("height", size.height)] {
            element.removeAttribute(forName: name)
            let attribute = XMLNode(kind: .attribute)
            attribute.name = name
            attribute.stringValue = "\(value)"
            element.addAttribute(attribute)
        }
        return document.xmlData
    }

    /// Nil if macOS gets it right.
    private static func size(from attributes: [String: String]) -> CGSize? {
        let width = attributes["width"].flatMap(Length.init)
        let height = attributes["height"].flatMap(Length.init)
        if let width, let height {
            return width.unit == height.unit ? nil : CGSize(width: width.pixels, height: height.pixels)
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
            "": 1, "px": 1, "in": 96, "cm": 96 / 2.54, "mm": 96 / 25.4, "pt": 96.0 / 72, "pc": 16,
        ]

        let unit: String
        let pixels: Double

        init?(_ text: String) {
            let text = text.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            let suffix = text.suffix(2)
            let name = Self.pixelsPerUnit[String(suffix)] == nil ? "" : String(suffix)
            guard let scale = Self.pixelsPerUnit[name], let number = Double(text.dropLast(name.count)),
                  number.isFinite, number > 0
            else { return nil }
            unit = name == "px" ? "" : name
            pixels = number * scale
        }
    }
}
