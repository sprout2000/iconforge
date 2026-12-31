import Foundation
import ImageIO

/// Recognizes an SVG by its outermost element, whatever the encoding or the prefix of the names, and finds what
/// isn't sharp or missing in it.
enum SVGDetector {
    struct Element {
        /// Without a prefix, and in lower case, as macOS ignores the case.
        let name: String
        let attributes: [String: String]
    }

    /// The beginning of the file is enough.
    static func isSVG(_ beginning: Data) -> Bool {
        if let root = root(of: beginning) { return root.name == "svg" }
        // Damaged before the first element is complete.
        let encoding = encoding(of: beginning)
        // The last character may be cut off.
        let length = encoding == .isoLatin1 ? beginning.count : beginning.count / 4 * 4
        guard let text = String(data: beginning.prefix(length), encoding: encoding) else { return false }
        // Only the mark, also as it looks in Latin-1, and empty lines may come first.
        let ignored = "\u{FEFF}ï»¿ \t\r\n".unicodeScalars
        return text.unicodeScalars.prefix { $0 != "<" }.allSatisfy(ignored.contains)
            && firstTag(of: text)?.name == "svg"
    }

    /// Good enough to find and change tags. Latin-1 stands for every encoding with ASCII letters, as each byte is a
    /// character there, so the others stay as they are.
    static func encoding(of data: Data) -> String.Encoding {
        // The mark or the first character, which is from ASCII, shows the order of the bytes in UTF-16.
        switch (data.first, data.dropFirst().first) {
        // Foundation doesn't recognize other kinds of UTF-32.
        case (0, 0): .utf32BigEndian
        case (0xFF, 0xFE), (_, 0): .utf16LittleEndian
        case (0xFE, 0xFF), (0, _): .utf16BigEndian
        default: .isoLatin1
        }
    }

    /// The outermost element as it's written, but the name as in `Element`. Also works if the file is damaged after it.
    static func firstTag(of text: String) -> (name: String, attributes: Substring)? {
        // Skips instructions, comments, and the DOCTYPE, which may contain other tags.
        let tag = #/
            ^(?> [^<]++ | <\?.*?\?> | <!--.*?-->
               | <!DOCTYPE (?> [^\["'>] | "[^"]*" | '[^']*'
                             | \[ (?> <!--.*?--> | <\?.*?\?> | [^\]"'] | "[^"]*" | '[^']*' )* \] )* > )*+
            <(?:[^\s<>\/:]+:)?(?<name> [^\s<>\/:]+ ) (?<attributes> (?> [^"'>] | "[^"]*" | '[^']*' )* )
        /#.dotMatchesNewlines().matchingSemantics(.unicodeScalar)
        return text.firstMatch(of: tag).map { ($0.name.lowercased(), $0.attributes) }
    }

    /// The outermost element.
    static func root(of data: Data) -> Element? {
        var root: Element?
        visitElements(of: data) { element in
            root = element
            return false
        }
        return root
    }

    /// What the `image` elements show, and whether there are masks or filters, even if they are hidden or never used.
    /// Also looks into embedded SVGs, up to a depth that is enough for real files.
    static func images(in data: Data, depth: Int = 3) -> SourceImage.SVGImages {
        let (links, hasEffects) = contents(of: data)
        var images: SourceImage.SVGImages = hasEffects ? .blurry : []
        for link in links where images != .all {
            autoreleasepool {
                switch EmbeddedImage(link: link) {
                case .bitmap(let isComplete): images.formUnion(isComplete ? .blurry : .all)
                case .svg(let svg): if depth > 0 { images.formUnion(Self.images(in: svg, depth: depth - 1)) }
                case nil: images.insert(.missing)
                }
            }
        }
        return images
    }

    /// Only collects the links, as XMLParser crashes if another one starts before it has finished.
    private static func contents(of data: Data) -> (links: [String], hasEffects: Bool) {
        // A small file can repeat a long link many times. NSString is much faster to compare than String here.
        var links: Set<NSString> = []
        var length = 0
        var root: Element?
        var hasEffects = false
        visitElements(of: data) { element in
            root = root ?? element
            if ["mask", "filter"].contains(element.name) { hasEffects = true }
            guard element.name == "image" else { return true }
            // Any prefix works, too. Of several links, the last one counts, but the order isn't known here.
            let found = element.attributes.filter { (":" + $0.key.lowercased()).hasSuffix(":href") }.values
            for link in (found.isEmpty ? [""] : Array(found)) as [NSString] {
                // Different links can only exceed the file if entities repeat most of them. That could fill the memory.
                guard link.length < 1000 || length + link.length <= data.count else { continue }
                if links.insert(link).inserted { length += link.length }
            }
            return true
        }
        return (links.map { $0 as String }, hasEffects && isSmall(data, root: root))
    }

    /// macOS draws masks and filters at one pixel per unit, and then scales them to the size of the icon.
    private static func isSmall(_ data: Data, root: Element?) -> Bool {
        // Without a size, macOS goes by the content.
        let side = root.flatMap(SVGSize.longerSide)
            ?? ImageLoader.vectorRepresentation(of: data).map { max($0.size.width, $0.size.height) }
        return (side ?? 0) < Double(IconFormat.icns.minimumPixelSize)
    }

    private enum EmbeddedImage {
        case bitmap(isComplete: Bool)
        case svg(Data)

        /// Is `nil` for links to other files, and for images that macOS can't draw.
        init?(link: String) {
            let link = link.trimmingCharacters(in: .whitespacesAndNewlines)
            // Nothing else may be loaded from here.
            guard link.lowercased().hasPrefix("data:"), let drawing = Self.drawing(of: link),
                  drawing.rgba != Self.missing?.rgba else { return nil }
            // Unlike macOS when it draws, URL is confused by spaces. Those that count are encoded.
            let compact = String(decoding: link.utf8.filter { ![0x20, 0x09, 0x0A, 0x0D].contains($0) }, as: UTF8.self)
            guard let url = URL(string: compact, encodingInvalidCharacters: true),
                  let data = try? Data(contentsOf: url) else { return nil }
            // Goes by the content, as the type in the link may be wrong.
            let isSVG = root(of: data)?.name == "svg"
            self = isSVG ? .svg(data) : .bitmap(isComplete: Self.isComplete(data))
        }

        /// macOS draws the part that it can read, and doesn't say that the rest is missing.
        private static func isComplete(_ bitmap: Data) -> Bool {
            if bitmap.starts(with: PNGChecker.signature) { return PNGChecker.isComplete(bitmap) }
            if bitmap.starts(with: [0xFF, 0xD8]) { return isCompleteJPEG(bitmap) }
            if bitmap.starts(with: "BM".utf8) { return isCompleteBMP(bitmap) }
            // ImageIO only notices after it has read the pixels, and not for every PNG, JPEG, or BMP.
            guard let source = CGImageSourceCreateWithData(bitmap as CFData, nil),
                  CGImageSourceCreateImageAtIndex(source, 0, nil)?.dataProvider?.data != nil else { return false }
            return CGImageSourceGetStatusAtIndex(source, 0) == .statusComplete
        }

        /// Doesn't use the length in the header, as some programs write a wrong one.
        private static func isCompleteBMP(_ bitmap: Data) -> Bool {
            let header = [UInt8](bitmap.prefix(34))
            // Of the old header with 12 bytes, and of compressed pixels, the length isn't known.
            guard header.count == 34, header[14] >= 40, [0, 3, 6].contains(header[30]) else { return true }
            func number(_ offset: Int, size: Int = 4) -> Int {
                header[offset..<offset + size].reversed().reduce(0) { $0 << 8 | Int($1) }
            }
            // The height is negative if the rows start at the top. Rows are filled up to 32 bits.
            let height = abs(Double(Int32(truncatingIfNeeded: number(22))))
            let row = (number(18) * number(28, size: 2) + 31) / 32 * 4
            return Double(bitmap.count) >= Double(number(10)) + Double(row) * height
        }

        /// If nothing but the end marker is missing, it counts as cut off, too.
        private static func isCompleteJPEG(_ bitmap: Data) -> Bool {
            // The pixels of a JPEG follow segments that say how long they are, and never contain the end marker.
            let bytes = [UInt8](bitmap)
            var offset = 2
            while offset + 3 < bytes.count, bytes[offset] == 0xFF {
                if bytes[offset + 1] == 0xDA {
                    return bitmap.range(of: Data([0xFF, 0xD9]), in: bitmap.startIndex + offset..<bitmap.endIndex) != nil
                }
                // Before a marker, there may be more of these.
                offset += bytes[offset + 1] == 0xFF ? 1 : 2 + (Int(bytes[offset + 2]) << 8 | Int(bytes[offset + 3]))
            }
            return false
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

    /// Goes on as long as `visit` returns true. Leaves out metadata, which isn't drawn.
    private static func visitElements(of data: Data, _ visit: @escaping (Element) -> Bool) {
        let parser = XMLParser(data: trimmed(data))
        parser.shouldProcessNamespaces = true
        let visitor = ElementVisitor(visit: visit)
        parser.delegate = visitor
        parser.parse()
    }

    /// XML may not start with an empty line, but macOS draws such files.
    private static func trimmed(_ data: Data) -> Data {
        let spaces: [UInt8] = [0x20, 0x09, 0x0A, 0x0D]
        guard let first = data.first, spaces.contains(first) else { return data }
        return Data(data.drop { spaces.contains($0) })
    }

    private final class ElementVisitor: NSObject, XMLParserDelegate {
        private let visit: (Element) -> Bool

        /// How many open elements are metadata or within it.
        private var metadataDepth = 0

        init(visit: @escaping (Element) -> Bool) { self.visit = visit }

        func parser(_ parser: XMLParser, didStartElement elementName: String, namespaceURI: String?,
                    qualifiedName: String?, attributes: [String: String]) {
            let name = elementName.lowercased()
            guard metadataDepth == 0, name != "metadata" else { return metadataDepth += 1 }
            if !visit(Element(name: name, attributes: attributes)) { parser.abortParsing() }
        }

        func parser(_ parser: XMLParser, didEndElement elementName: String, namespaceURI: String?,
                    qualifiedName: String?) {
            if metadataDepth > 0 { metadataDepth -= 1 }
        }
    }
}
