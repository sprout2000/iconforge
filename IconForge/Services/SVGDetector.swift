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

    /// Whether a bitmap is embedded, also within embedded SVGs up to a depth that is enough for real files. In place
    /// of images from other files, macOS only draws a red area.
    static func containsBitmap(_ data: Data, depth: Int = 3) -> Bool {
        // XMLParser can't start within another one, so these have to wait.
        var embeddedSVGs: [Data] = []
        let bitmap = firstElement(of: data) { element in
            guard element.name == "image", ["", "http://www.w3.org/2000/svg"].contains(element.namespace)
            else { return false }
            // There may be two links, with and without a prefix.
            let links = element.attributes.filter { $0.key == "href" || $0.key.hasSuffix(":href") }.values
            let contents = links.compactMap(EmbeddedImage.init)
            embeddedSVGs += contents.compactMap(\.svg)
            return contents.contains { !$0.isSVG }
        }
        return bitmap != nil || depth > 0 && embeddedSVGs.contains { containsBitmap($0, depth: depth - 1) }
    }

    private struct EmbeddedImage {
        let isSVG: Bool
        /// Is `nil` for a bitmap or if it can't be decoded.
        let svg: Data?

        /// Is `nil` for links to other files.
        init?(link: String) {
            let parts = link.trimmingCharacters(in: .whitespacesAndNewlines).split(separator: ",", maxSplits: 1)
            guard parts.count == 2 else { return nil }
            let type = parts[0].lowercased()
            guard type.hasPrefix("data:") else { return nil }
            isSVG = type.hasPrefix("data:image/svg")
            guard isSVG else { svg = nil; return }
            let content = String(parts[1]).removingPercentEncoding ?? String(parts[1])
            svg = type.hasSuffix(";base64")
                ? Data(base64Encoded: content, options: .ignoreUnknownCharacters) : Data(content.utf8)
        }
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
