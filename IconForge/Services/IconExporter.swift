import Foundation

/// Writes the icon files, named after the image.
enum IconExporter {
    static func destination(for format: IconFormat, of source: SourceImage, in folder: URL) -> URL {
        folder.appending(path: source.url.deletingPathExtension().lastPathComponent)
            .appendingPathExtension(format.fileExtension)
    }

    /// Replaces files that exist. Nothing is written unless all formats could be created.
    static func export(_ source: SourceImage, as formats: [IconFormat], to folder: URL) throws -> [URL] {
        let sizes = Set(formats.flatMap(\.pixelSizes)).sorted()
        let icons = try IconRenderer.render(source, sizes: sizes)
        let files = formats.map { format in
            (url: destination(for: format, of: source, in: folder), data: encode(icons, as: format))
        }
        for file in files { try file.data.write(to: file.url, options: .atomic) }
        return files.map(\.url)
    }

    static func encode(_ icons: [RenderedIcon], as format: IconFormat) -> Data {
        let icons = icons.filter { format.pixelSizes.contains($0.size) }
        return switch format {
        case .ico: ICOEncoder.encode(icons)
        case .icns: ICNSEncoder.encode(icons)
        }
    }
}
