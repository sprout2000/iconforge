import Foundation

/// Recognizes an SVG by its outermost element, whatever the encoding or the prefix of the names.
enum SVGDetector {
    typealias Element = (name: String, attributes: [String: String])

    /// The beginning of the file is enough.
    static func isSVG(_ beginning: Data) -> Bool {
        if let root = root(of: beginning) { return root.name == "svg" }
        // Damaged before the first element is complete.
        let text = trimmed(beginning)
        return text.first == UInt8(ascii: "<") && text.range(of: Data("<svg".utf8)) != nil
    }

    /// The outermost element. The name is without a prefix.
    static func root(of data: Data) -> Element? { firstElement(of: data) }

    static func containsBitmap(_ data: Data) -> Bool { firstElement(of: data, named: "image") != nil }

    private static func firstElement(of data: Data, named name: String? = nil) -> Element? {
        let parser = XMLParser(data: trimmed(data))
        parser.shouldProcessNamespaces = true
        let finder = ElementFinder(name: name)
        parser.delegate = finder
        parser.parse()
        return finder.element
    }

    /// XML may not start with an empty line, but macOS draws such files.
    static func trimmed(_ data: Data) -> Data {
        Data(data.drop { [0x20, 0x09, 0x0A, 0x0D].contains($0) })
    }

    private final class ElementFinder: NSObject, XMLParserDelegate {
        /// Nil for any element.
        private let name: String?
        private(set) var element: Element?

        init(name: String?) { self.name = name }

        func parser(_ parser: XMLParser, didStartElement elementName: String, namespaceURI: String?,
                    qualifiedName: String?, attributes: [String: String]) {
            guard name == nil || name == elementName else { return }
            element = (elementName, attributes)
            parser.abortParsing()
        }
    }
}
