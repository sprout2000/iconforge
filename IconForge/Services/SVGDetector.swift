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

    /// What the `image` elements of an SVG show.
    struct Images: Equatable {
        var containsBitmap = false
        /// macOS only draws embedded images that it can read, and mostly a crossed red box in place of others.
        var missesImages = false
    }

    /// Also looks into embedded SVGs, up to a depth that is enough for real files.
    static func images(in data: Data, depth: Int = 3) -> Images {
        var images = Images()
        for link in imageLinks(in: data) {
            switch EmbeddedImage(link: link) {
            case .bitmap:
                images.containsBitmap = true
            case .svg(let svg):
                guard depth > 0 else { continue }
                let inner = Self.images(in: svg, depth: depth - 1)
                images.containsBitmap = images.containsBitmap || inner.containsBitmap
                images.missesImages = images.missesImages || inner.missesImages
            case nil:
                images.missesImages = true
            }
        }
        return images
    }

    /// Only collects the links, as XMLParser crashes if another one starts before it has finished.
    private static func imageLinks(in data: Data) -> [String] {
        var links: [String] = []
        _ = firstElement(of: data) { element in
            guard element.name == "image", ["", "http://www.w3.org/2000/svg"].contains(element.namespace)
            else { return false }
            // There may be two links, with and without a prefix. The last one counts, but the order isn't known here.
            let found = element.attributes.filter { $0.key == "href" || $0.key.hasSuffix(":href") }.values
            links += found.isEmpty ? [""] : Array(found)
            return false
        }
        return links
    }

    private enum EmbeddedImage {
        case bitmap
        case svg(Data)

        /// Is `nil` for links to other files, and for data that can't be read.
        init?(link: String) {
            let parts = link.trimmingCharacters(in: .whitespacesAndNewlines).split(separator: ",", maxSplits: 1)
            guard parts.count == 2, parts[0].hasPrefix("data:"),
                  let data = Self.decoded(parts[1], isBase64: parts[0].lowercased().hasSuffix(";base64"))
            else { return nil }
            if parts[0].hasPrefix("data:image/svg") {
                guard root(of: data)?.name == "svg" else { return nil }
                self = .svg(data)
            } else {
                guard ImageLoader.bitmap(of: data) != nil else { return nil }
                self = .bitmap
            }
        }

        private static let allowedCharacters = CharacterSet.urlQueryAllowed.union(["#", "%", "[", "]"])

        private static func decoded(_ content: Substring, isBase64: Bool) -> Data? {
            if isBase64 {
                return Data(base64Encoded: content.removingPercentEncoding ?? String(content),
                            options: .ignoreUnknownCharacters)
            }
            // macOS refuses links with other characters, such as an SVG that is simply pasted.
            guard content.unicodeScalars.allSatisfy(allowedCharacters.contains) else { return nil }
            // Not as text, since it may be a bitmap.
            var bytes = Data()
            var rest = content.utf8[...]
            while let byte = rest.popFirst() {
                if byte == UInt8(ascii: "%"), rest.count >= 2,
                   let value = UInt8(String(decoding: rest.prefix(2), as: UTF8.self), radix: 16) {
                    bytes.append(value)
                    rest = rest.dropFirst(2)
                } else {
                    bytes.append(byte)
                }
            }
            return bytes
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
