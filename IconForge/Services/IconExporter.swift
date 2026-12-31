import Foundation

/// Writes the icon files, named after the image.
enum IconExporter {
    static func destination(for format: IconFormat, of source: SourceImage, in folder: URL) -> URL {
        folder.appending(path: source.url.deletingPathExtension().lastPathComponent)
            .appendingPathExtension(format.fileExtension)
    }

    /// Replaces files that exist. Nothing is written unless all formats could be created. Only ICNS files get
    /// the margin.
    static func export(_ source: SourceImage, as formats: [IconFormat], to folder: URL,
                       addsMargin: Bool = false) throws -> [URL] {
        let renderer = try IconRenderer(source)
        func hasMargin(_ format: IconFormat) -> Bool { addsMargin && format == .icns }
        // Formats without the margin share their images.
        let sharedSizes = Set(formats.filter { !hasMargin($0) }.flatMap(\.pixelSizes))
        let shared = try renderer.icons(sizes: sharedSizes.sorted())
        let files = try formats.map { format in
            let icons = hasMargin(format)
                ? try renderer.icons(sizes: format.pixelSizes, addsMargin: true)
                : shared.filter { format.pixelSizes.contains($0.size) }
            return (url: destination(for: format, of: source, in: folder), data: encode(icons, as: format))
        }
        for file in files { try file.data.write(to: file.url, options: .atomic) }
        return files.map(\.url)
    }

    static func encode(_ icons: [RenderedIcon], as format: IconFormat) -> Data {
        switch format {
        case .ico: ICOEncoder.encode(icons)
        case .icns: ICNSEncoder.encode(icons)
        }
    }
}
