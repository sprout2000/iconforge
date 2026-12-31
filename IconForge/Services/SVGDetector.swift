import Foundation

/// Recognizes an SVG by its outermost element, whatever the encoding or the prefix of the names, and finds the images
/// in it.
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
    static func root(of data: Data) -> Element? {
        var root: Element?
        visitElements(of: data) { element in
            root = element
            return false
        }
        return root
    }

    /// What the `image` elements show. Also looks into embedded SVGs, up to a depth that is enough for real files.
    static func images(in data: Data, depth: Int = 3) -> SourceImage.SVGImages {
        var images: SourceImage.SVGImages = []
        for link in imageLinks(in: data) where images != .all {
            autoreleasepool {
                switch EmbeddedImage(link: link) {
                case .bitmap: images.insert(.bitmap)
                case .svg(let svg): if depth > 0 { images.formUnion(Self.images(in: svg, depth: depth - 1)) }
                case nil: images.insert(.missing)
                }
            }
        }
        return images
    }

    /// Only collects the links, as XMLParser crashes if another one starts before it has finished.
    private static func imageLinks(in data: Data) -> [String] {
        var links: [String] = []
        var length = 0
        visitElements(of: data) { element in
            // macOS ignores the case.
            guard element.name.lowercased() == "image",
                  ["", "http://www.w3.org/2000/svg"].contains(element.namespace) else { return true }
            // If there are both, the last one counts, but the order isn't known here.
            let found = element.attributes.filter { ["href", "xlink:href"].contains($0.key.lowercased()) }.values
            links += found.isEmpty ? [""] : Array(found)
            // Only an entity that repeats a long link can exceed the file, and could fill the memory.
            length += found.reduce(0) { $0 + ($1 as NSString).length }
            return length <= data.count
        }
        return links
    }

    private enum EmbeddedImage {
        case bitmap
        case svg(Data)

        /// Is `nil` for links to other files, and for images that macOS can't draw.
        init?(link: String) {
            let link = link.trimmingCharacters(in: .whitespacesAndNewlines)
            // Nothing else may be loaded from here.
            guard link.lowercased().hasPrefix("data:"), let drawing = Self.drawing(of: link),
                  drawing.rgba != Self.missing?.rgba else { return nil }
            // Goes by the content, as the type in the link may be wrong.
            if let url = URL(string: link, encodingInvalidCharacters: true), let data = try? Data(contentsOf: url),
               root(of: data)?.name.lowercased() == "svg" {
                self = .svg(data)
            } else {
                // Nothing appears if the end of the data is missing.
                guard !drawing.isBlank else { return nil }
                self = .bitmap
            }
        }

        /// The crossed red box.
        private static let missing = drawing(of: "")

        /// Lets macOS draw the image by itself, since its rules for links and damaged data aren't documented.
        private static func drawing(of link: String) -> RenderedIcon? {
            let size = 24
            let image = XMLElement(name: "image")
            image.setAttributesWith(["width": "\(size)", "height": "\(size)", "preserveAspectRatio": "none",
                                     "xlink:href": link])
            let svg = """
            <svg xmlns="http://www.w3.org/2000/svg" xmlns:xlink="http://www.w3.org/1999/xlink" \
            width="\(size)" height="\(size)">\(image.xmlString)</svg>
            """
            let source = SourceImage(url: URL(filePath: "/"), data: Data(svg.utf8), kind: .svg(),
                                     width: Double(size), height: Double(size))
            return try? IconRenderer(source).icon(size: size)
        }
    }

    /// Goes on as long as `visit` returns true.
    private static func visitElements(of data: Data, _ visit: @escaping (Element) -> Bool) {
        let parser = XMLParser(data: trimmed(data))
        parser.shouldProcessNamespaces = true
        let visitor = ElementVisitor(visit: visit)
        parser.delegate = visitor
        parser.parse()
    }

    /// XML may not start with an empty line, but macOS draws such files.
    static func trimmed(_ data: Data) -> Data {
        let spaces: [UInt8] = [0x20, 0x09, 0x0A, 0x0D]
        guard let first = data.first, spaces.contains(first) else { return data }
        return Data(data.drop { spaces.contains($0) })
    }

    private final class ElementVisitor: NSObject, XMLParserDelegate {
        private let visit: (Element) -> Bool

        init(visit: @escaping (Element) -> Bool) { self.visit = visit }

        func parser(_ parser: XMLParser, didStartElement elementName: String, namespaceURI: String?,
                    qualifiedName: String?, attributes: [String: String]) {
            let element = Element(name: elementName, namespace: namespaceURI ?? "", attributes: attributes)
            if !visit(element) { parser.abortParsing() }
        }
    }
}
