import Foundation
import UniformTypeIdentifiers

/// Writes the icon files, named after the image.
enum IconExporter {
    enum ExportError: LocalizedError, Equatable {
        case folderInTheWay(String)

        var errorDescription: String? {
            switch self {
            case .folderInTheWay(let name):
                String(localized: "There is a folder named “\(name)”. Move or rename it, or choose another location.")
            }
        }
    }

    static func destination(for format: IconFormat, of source: SourceImage, in folder: URL) -> URL {
        // The end of a name such as “Logo v1.2” isn't an extension.
        let isImage = UTType(filenameExtension: source.url.pathExtension)?.conforms(to: .image) ?? false
        let name = (isImage ? source.url.deletingPathExtension() : source.url).lastPathComponent
        return folder.appending(path: "\(name).\(format.fileExtension)")
    }

    /// The files that an export would replace, also links whose original is missing.
    static func existingFiles(for formats: [IconFormat], of source: SourceImage, in folder: URL) throws -> [URL] {
        try formats.map { destination(for: $0, of: source, in: folder) }.filter { file in
            let path = file.path(percentEncoded: false)
            var isFolder: ObjCBool = false
            if FileManager.default.fileExists(atPath: path, isDirectory: &isFolder), isFolder.boolValue {
                throw ExportError.folderInTheWay(file.lastPathComponent)
            }
            return isTaken(path)
        }
    }

    /// Only replaces the given files, and fails if there are others right before writing. Nothing is written unless
    /// all formats could be created. Only ICNS files get the margin.
    static func export(_ source: SourceImage, as formats: [IconFormat], to folder: URL, addsMargin: Bool = false,
                       replacing replaceable: [URL] = []) throws -> [URL] {
        let renderer = try IconRenderer(source)
        func hasMargin(_ format: IconFormat) -> Bool { addsMargin && format.allowsMargin }
        // Formats without the margin share their images.
        let sharedSizes = Set(formats.filter { !hasMargin($0) }.flatMap(\.pixelSizes))
        let shared = try renderer.icons(sizes: sharedSizes.sorted())
        let files = try formats.map { format in
            let icons = hasMargin(format)
                ? try renderer.icons(sizes: format.pixelSizes, addsMargin: true)
                : shared.filter { format.pixelSizes.contains($0.size) }
            return (url: destination(for: format, of: source, in: folder), data: encode(icons, as: format))
        }
        for file in files { try write(file.data, to: file.url, replaces: replaceable.contains(file.url)) }
        return files.map(\.url)
    }

    /// Doesn't follow links, so a link whose original is missing counts as a file, too.
    private static func isTaken(_ path: String) -> Bool {
        (try? FileManager.default.attributesOfItem(atPath: path)) != nil
    }

    /// Follows links, also if the last one leads to a missing file, so that they are kept.
    private static func original(of file: URL) throws -> URL {
        var path = file.path(percentEncoded: false)
        // Links may lead to each other.
        for _ in 0..<32 {
            guard let target = try? FileManager.default.destinationOfSymbolicLink(atPath: path) else {
                return URL(filePath: path)
            }
            let folder = (path as NSString).deletingLastPathComponent
            let next = (target.hasPrefix("/") ? target : "\(folder)/\(target)") as NSString
            // The system has to resolve the folder: “..” means something else after a link.
            guard let resolved = realpath(next.deletingLastPathComponent, nil) else {
                throw POSIXError(POSIXErrorCode(rawValue: errno) ?? .ENOENT)
            }
            defer { free(resolved) }
            path = "\(String(cString: resolved))/\(next.lastPathComponent)"
        }
        throw POSIXError(.ELOOP)
    }

    /// Leaves the rest to the system: it only shows complete files, and takes care of their permissions.
    private static func write(_ data: Data, to file: URL, replaces: Bool) throws {
        let file = replaces ? try original(of: file) : file
        let path = file.path(percentEncoded: false)
        guard replaces else { return try create(data, at: file) }
        if isTaken(path) {
            // Otherwise, the system would notice too late, and leave a temporary file. `isDeletableFile` doesn't
            // notice if an access control list forbids it.
            if access(path, _DELETE_OK) != 0 {
                throw CocoaError(.fileWriteNoPermission, userInfo: [NSFilePathErrorKey: path])
            }
        }
        try data.write(to: file, options: .atomic)
    }

    /// Fails if a file with that name has appeared after the question, even while this one is written.
    private static func create(_ data: Data, at file: URL) throws {
        let path = file.path(percentEncoded: false)
        let exists = CocoaError(.fileWriteFileExists, userInfo: [NSFilePathErrorKey: path])
        if isTaken(path) { throw exists }
        let temporary = file.deletingLastPathComponent().appending(path: ".\(UUID().uuidString)")
        let temporaryPath = temporary.path(percentEncoded: false)
        do {
            try data.write(to: temporary, options: .withoutOverwriting)
            guard renamex_np(temporaryPath, path, UInt32(RENAME_EXCL)) != 0 else { return }
            if errno == EEXIST { throw exists }
            guard errno == ENOTSUP || errno == EINVAL else { throw renamingError() }
            // Volumes such as exFAT can't do this in one step, so an empty file takes the name first.
            let placeholder = open(path, O_CREAT | O_EXCL | O_WRONLY, 0o666)
            guard placeholder >= 0 else { throw errno == EEXIST ? exists : renamingError() }
            close(placeholder)
            guard rename(temporaryPath, path) == 0 else {
                let error = renamingError()
                unlink(path)
                throw error
            }
        } catch {
            unlink(temporaryPath)
            // The message is about the name that the user knows.
            throw (error as? CocoaError).map { CocoaError($0.code, userInfo: [NSFilePathErrorKey: path]) } ?? error
        }
    }

    private static func renamingError() -> CocoaError {
        CocoaError([EACCES, EPERM].contains(errno) ? .fileWriteNoPermission : .fileWriteUnknown)
    }

    static func encode(_ icons: [RenderedIcon], as format: IconFormat) -> Data {
        switch format {
        case .ico: ICOEncoder.encode(icons)
        case .icns: ICNSEncoder.encode(icons)
        }
    }
}
