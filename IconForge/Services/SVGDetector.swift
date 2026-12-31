import Foundation

/// Recognizes an SVG by its outermost element, whatever the encoding or the prefix of the names.
enum SVGDetector {
    /// The beginning of the file is enough.
    static func isSVG(_ beginning: Data) -> Bool {
        // XML may not start with an empty line, but macOS draws such files.
        let text = Data(beginning.drop { [0x20, 0x09, 0x0A, 0x0D].contains($0) })
        let parser = XMLParser(data: text)
        parser.shouldProcessNamespaces = true
        let finder = RootFinder()
        parser.delegate = finder
        parser.parse()
        if let root = finder.root { return root == "svg" }
        // Damaged before the first element is complete.
        return text.first == UInt8(ascii: "<") && text.range(of: Data("<svg".utf8)) != nil
    }

    private final class RootFinder: NSObject, XMLParserDelegate {
        private(set) var root: String?

        func parser(_ parser: XMLParser, didStartElement elementName: String, namespaceURI: String?,
                    qualifiedName: String?, attributes: [String: String]) {
            root = elementName
            parser.abortParsing()
        }
    }
}
