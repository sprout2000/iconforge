import Foundation

/// Recognizes an SVG by its outermost element, whatever the encoding or the prefix of the names.
enum SVGDetector {
    struct Element {
        let name: String
        let namespace: String
        let attributes: [String: String]
    }

    /// The beginning of the file is enough.
    static func isSVG(_ beginning: Data) -> Bool {
        if let root = root(of: beginning) { return root.name == "svg" }
        // Damaged before the first element is complete.
        let text = trimmed(beginning)
        return text.first == UInt8(ascii: "<") && text.range(of: Data("<svg".utf8)) != nil
    }

    /// The outermost element. The name is without a prefix.
    static func root(of data: Data) -> Element? { firstElement(of: data) { _ in true } }

    /// Whether an image is embedded that isn't an SVG itself. In place of images from other files, macOS only draws
    /// a red area.
    static func containsBitmap(_ data: Data) -> Bool {
        firstElement(of: data) { element in
            guard element.name == "image", ["", "http://www.w3.org/2000/svg"].contains(element.namespace),
                  let link = element.attributes.first(where: { $0.key == "href" || $0.key.hasSuffix(":href") })?.value
            else { return false }
            let start = link.trimmingCharacters(in: .whitespacesAndNewlines).prefix(14).lowercased()
            return start.hasPrefix("data:") && start != "data:image/svg"
        } != nil
    }

    private static func firstElement(of data: Data, where isWanted: @escaping (Element) -> Bool) -> Element? {
        let parser = XMLParser(data: trimmed(data))
        parser.shouldProcessNamespaces = true
        let finder = ElementFinder(isWanted: isWanted)
        parser.delegate = finder
        parser.parse()
        return finder.element
    }

    /// XML may not start with an empty line, but macOS draws such files.
    static func trimmed(_ data: Data) -> Data {
        Data(data.drop { [0x20, 0x09, 0x0A, 0x0D].contains($0) })
    }

    private final class ElementFinder: NSObject, XMLParserDelegate {
        private let isWanted: (Element) -> Bool
        private(set) var element: Element?

        init(isWanted: @escaping (Element) -> Bool) { self.isWanted = isWanted }

        func parser(_ parser: XMLParser, didStartElement elementName: String, namespaceURI: String?,
                    qualifiedName: String?, attributes: [String: String]) {
            let current = Element(name: elementName, namespace: namespaceURI ?? "", attributes: attributes)
            guard isWanted(current) else { return }
            element = current
            parser.abortParsing()
        }
    }
}
