import Foundation
import UniformTypeIdentifiers

/// Writes the icon files, named after the image.
enum IconExporter {
    enum ExportError: LocalizedError, Equatable {
        case folderInTheWay(String)
        case folderMissing(String)
        case sameFile(String, String)
        /// Only the first file was saved.
        case incomplete(saved: String, reason: String)

        var errorDescription: String? {
            switch self {
            case .folderInTheWay(let name):
                String(localized: "There is a folder named “\(name)”. Move or rename it, or choose another location.")
            case .folderMissing(let name):
                String(localized: "The folder “\(name)” isn’t there anymore. Choose another location.")
            case .sameFile(let first, let second):
                String(localized: """
                    “\(first)” and “\(second)” lead to the same file. Move one of them, or choose another location.
                    """)
            case .incomplete(let name, let reason):
                reason + "\n" + String(localized: "Only “\(name)” was saved.")
            }
        }
    }

    static func destination(for format: IconFormat, of source: SourceImage, in folder: URL) -> URL {
        // The end of a name such as “Logo v1.2” isn't an extension.
        let isImage = UTType(filenameExtension: source.url.pathExtension)?.conforms(to: .image) ?? false
        let name = (isImage ? source.url.deletingPathExtension() : source.url).lastPathComponent
        return folder.appending(path: "\(name).\(format.fileExtension)")
    }

    /// The files that an export would replace, also links whose original is missing. Fails if one icon would replace
    /// the other through a link.
    static func existingFiles(for formats: [IconFormat], of source: SourceImage, in folder: URL) throws -> [URL] {
        let files = formats.map { destination(for: $0, of: source, in: folder) }
        let existing = try files.filter { file in
            let path = file.path(percentEncoded: false)
            var isFolder: ObjCBool = false
            if FileManager.default.fileExists(atPath: path, isDirectory: &isFolder), isFolder.boolValue {
                throw ExportError.folderInTheWay(file.shownName)
            }
            return isTaken(path)
        }
        var names: [String: String] = [:]
        for file in files {
            // Links that can't be followed fail when they are replaced.
            guard let original = try? original(of: file) else { continue }
            let path = original.path(percentEncoded: false)
            let volume = try? original.deletingLastPathComponent()
                .resourceValues(forKeys: [.volumeSupportsCaseSensitiveNamesKey])
            let hasCase = volume?.volumeSupportsCaseSensitiveNames ?? false
            if let other = names.updateValue(file.shownName, forKey: hasCase ? path : path.lowercased()) {
                throw ExportError.sameFile(other, file.shownName)
            }
        }
        return existing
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
        var saved: [URL] = []
        for file in files {
            do {
                try write(file.data, to: file.url, replaces: replaceable.contains(file.url))
                saved.append(file.url)
            } catch {
                // Also if the volume is gone, and then the files that were saved are, too.
                guard isTaken(folder.path(percentEncoded: false)) else {
                    throw ExportError.folderMissing(folder.shownName)
                }
                guard let first = saved.first else { throw error }
                throw ExportError.incomplete(saved: first.shownName, reason: error.localizedDescription)
            }
        }
        return saved
    }

    /// Doesn't follow links, so a link whose original is missing counts as a file, too.
    private static func isTaken(_ path: String) -> Bool {
        (try? FileManager.default.attributesOfItem(atPath: path)) != nil
    }

    /// Follows links, also if the last one leads to a missing file, so that they are kept.
    private static func original(of file: URL) throws -> URL {
        var next = file.path(percentEncoded: false) as NSString
        // Links may lead to each other.
        for _ in 0..<32 {
            // The system has to resolve the folder: “..” means something else after a link.
            guard let resolved = realpath(next.deletingLastPathComponent, nil) else {
                throw POSIXError(POSIXErrorCode(rawValue: errno) ?? .ENOENT)
            }
            defer { free(resolved) }
            let folder = String(cString: resolved)
            let path = "\(folder)/\(next.lastPathComponent)"
            guard let target = try? FileManager.default.destinationOfSymbolicLink(atPath: path) else {
                return URL(filePath: path)
            }
            next = (target.hasPrefix("/") ? target : "\(folder)/\(target)") as NSString
        }
        throw POSIXError(.ELOOP)
    }

    /// Leaves the rest to the system: it only shows complete files, and takes care of their permissions.
    private static func write(_ data: Data, to file: URL, replaces: Bool) throws {
        guard replaces else { return try create(data, at: file) }
        let file = try original(of: file)
        let path = file.path(percentEncoded: false)
        // The system would notice too late, and leave a temporary file. `isDeletableFile` doesn't notice if an access
        // control list forbids it.
        if isTaken(path), access(path, _DELETE_OK) != 0 {
            throw CocoaError(.fileWriteNoPermission, userInfo: [NSFilePathErrorKey: path])
        }
        let notes = notes.map { (name: $0, value: attribute($0, of: path)) }
        try data.write(to: file, options: .atomic)
        // The icon is saved, even if this fails, as for read-only files.
        for note in notes where !note.value.isEmpty {
            setxattr(path, note.name, note.value, note.value.count, 0, 0)
        }
    }

    /// What the user adds to a file: its tags and comment. Other attributes may show the old icon in the Finder.
    private static let notes = ["com.apple.metadata:_kMDItemUserTags", "com.apple.metadata:kMDItemFinderComment"]

    /// Empty if there is none.
    private static func attribute(_ name: String, of path: String) -> [UInt8] {
        var value = [UInt8](repeating: 0, count: max(0, getxattr(path, name, nil, 0, 0, 0)))
        let count = getxattr(path, name, &value, value.count, 0, 0)
        return count == value.count ? value : []
    }

    /// Fails if a file with that name has appeared after the question, even while this one is written.
    private static func create(_ data: Data, at file: URL) throws {
        let path = file.path(percentEncoded: false)
        let temporary = file.deletingLastPathComponent().appending(path: ".\(UUID().uuidString)")
        let temporaryPath = temporary.path(percentEncoded: false)
        do {
            if isTaken(path) { throw CocoaError(.fileWriteFileExists) }
            // Does nothing once the file has its name.
            defer { unlink(temporaryPath) }
            try data.write(to: temporary, options: .withoutOverwriting)
            if renamex_np(temporaryPath, path, UInt32(RENAME_EXCL)) == 0 { return }
            guard errno == ENOTSUP || errno == EINVAL else { throw systemError() }
            // Volumes such as exFAT can't do this in one step, so an empty file takes the name first.
            let placeholder = open(path, O_CREAT | O_EXCL | O_WRONLY, 0o666)
            guard placeholder >= 0 else { throw systemError() }
            close(placeholder)
            if rename(temporaryPath, path) != 0 {
                let error = systemError()
                unlink(path)
                throw error
            }
        } catch let error as CocoaError {
            // The message is about the name that the user knows.
            throw CocoaError(error.code, userInfo: [NSFilePathErrorKey: path])
        }
    }

    private static func systemError() -> CocoaError {
        switch errno {
        case EEXIST: CocoaError(.fileWriteFileExists)
        case EACCES, EPERM: CocoaError(.fileWriteNoPermission)
        case ENAMETOOLONG: CocoaError(.fileWriteInvalidFileName)
        case ENOSPC: CocoaError(.fileWriteOutOfSpace)
        case EROFS: CocoaError(.fileWriteVolumeReadOnly)
        default: CocoaError(.fileWriteUnknown)
        }
    }

    static func encode(_ icons: [RenderedIcon], as format: IconFormat) -> Data {
        switch format {
        case .ico: ICOEncoder.encode(icons)
        case .icns: ICNSEncoder.encode(icons)
        }
    }
}
