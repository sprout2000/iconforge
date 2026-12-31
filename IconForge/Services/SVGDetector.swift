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
    static func root(of data: Data) -> Element? { firstElement(of: data) { _ in true } }

    static func containsBitmap(_ data: Data) -> Bool { firstElement(of: data) { $0 == "image" } != nil }

    private static func firstElement(of data: Data, where isWanted: @escaping (String) -> Bool) -> Element? {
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
        private let isWanted: (String) -> Bool
        private(set) var element: Element?

        init(isWanted: @escaping (String) -> Bool) { self.isWanted = isWanted }

        func parser(_ parser: XMLParser, didStartElement elementName: String, namespaceURI: String?,
                    qualifiedName: String?, attributes: [String: String]) {
            guard isWanted(elementName) else { return }
            element = (elementName, attributes)
            parser.abortParsing()
        }
    }
}
