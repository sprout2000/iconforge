import CoreGraphics
import Foundation
import ImageIO
import Testing
@testable import IconForge

struct IconExporterTests {
    private let folder: TemporaryFolder
    private let source: SourceImage

    init() throws {
        folder = try TemporaryFolder()
        source = try ImageLoader.load(folder.write(TestImages.svg(), as: "icon.svg"))
    }

    private func pixels(of image: CGImage) throws -> RenderedIcon {
        let size = image.width
        let sRGB = try #require(CGColorSpace(name: CGColorSpace.sRGB))
        let context = try #require(CGContext(data: nil, width: size, height: size, bitsPerComponent: 8,
                                             bytesPerRow: size * 4,
                                             space: sRGB,
                                             bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        context.draw(image, in: CGRect(x: 0, y: 0, width: size, height: size))
        let start = try #require(context.data)
        let data = UnsafeRawBufferPointer(start: start, count: size * size * 4)
        return RenderedIcon(size: size, rgba: Array(data), png: Data())
    }

    /// macOS itself must be able to read the files.
    @Test(arguments: IconFormat.allCases)
    func macOSReadsEverySize(format: IconFormat) throws {
        let source = try ImageLoader.load(folder.write(TestImages.svg(), as: "my.icon.svg"))
        let files = try IconExporter.export(source, as: [format], to: folder.url)
        #expect(files.map(\.lastPathComponent) == ["my.icon.\(format.fileExtension)"])

        let file = try #require(files.first)
        let images = try #require(CGImageSourceCreateWithURL(file as CFURL, nil))
        var sizes: Set<Int> = []
        for index in 0..<CGImageSourceGetCount(images) {
            let image = try #require(CGImageSourceCreateImageAtIndex(images, index, nil))
            sizes.insert(image.width)

            let pixels = try pixels(of: image)
            #expect(pixels.pixel(x: image.width / 4, y: image.height / 2) == [255, 0, 0, 255])
            #expect(pixels.pixel(x: image.width * 3 / 4, y: image.height / 2)[3] == 0)
        }
        #expect(sizes == Set(format.pixelSizes))
    }

    @Test func onlyICNSFilesGetTheMargin() throws {
        let plainFiles = try IconExporter.export(source, as: IconFormat.allCases, to: folder.url)
        let plain = try plainFiles.map { try Data(contentsOf: $0) }
        let files = try IconExporter.export(source, as: IconFormat.allCases, to: folder.url, addsMargin: true,
                                            replacing: plainFiles)
        let margin = try files.map { try Data(contentsOf: $0) }
        #expect(margin[0] == plain[0])
        #expect(margin[1] != plain[1])
    }

    @Test func existingFilesAreReplaced() throws {
        let existing = try folder.write(Data("old".utf8), as: "icon.ico")
        let error = #expect(throws: CocoaError.self) {
            try IconExporter.export(source, as: [.ico], to: folder.url)
        }
        #expect(error?.code == .fileWriteFileExists)
        #expect(try Data(contentsOf: existing) == Data("old".utf8))
        #expect(try FileManager.default.contentsOfDirectory(atPath: folder.url.path(percentEncoded: false)).sorted()
            == ["icon.ico", "icon.svg"])

        let replaceable = try IconExporter.existingFiles(for: IconFormat.allCases, of: source, in: folder.url)
        #expect(replaceable.map(\.lastPathComponent) == ["icon.ico"])
        let files = try IconExporter.export(source, as: IconFormat.allCases, to: folder.url, replacing: replaceable)
        #expect(files.map(\.lastPathComponent) == ["icon.ico", "icon.icns"])
        #expect(try Data(contentsOf: existing).count > 1000)
    }

    @Test(arguments: [("Logo v1.2", "Logo v1.2.ico"), ("logo.PNG", "logo.ico"), ("logo.svg", "logo.ico")])
    func onlyTheExtensionOfAnImageIsRemoved(name: String, expected: String) throws {
        let source = try ImageLoader.load(folder.write(TestImages.svg(), as: name))
        #expect(IconExporter.destination(for: .ico, of: source, in: folder.url).lastPathComponent == expected)
    }

    @Test(arguments: [true, false], [true, false])
    func linksAreKept(originalExists: Bool, isRelative: Bool) throws {
        let manager = FileManager.default
        let original = folder.url.appending(path: "original.ico")
        if originalExists { try Data("old".utf8).write(to: original) }
        let link = folder.url.appending(path: "icon.ico").path(percentEncoded: false)
        let target = isRelative ? "original.ico" : original.path(percentEncoded: false)
        try manager.createSymbolicLink(atPath: link, withDestinationPath: target)

        let replaceable = try IconExporter.existingFiles(for: [.ico], of: source, in: folder.url)
        #expect(replaceable.count == 1)
        _ = try IconExporter.export(source, as: [.ico], to: folder.url, replacing: replaceable)
        #expect(try manager.destinationOfSymbolicLink(atPath: link) == target)
        #expect(try Data(contentsOf: original).count > 1000)
    }

    @Test func aLinkIsFollowedFromItsRealFolder() throws {
        let manager = FileManager.default
        for path in ["real/icons", "real/b", "b"] {
            try manager.createDirectory(at: folder.url.appending(path: path), withIntermediateDirectories: true)
        }
        // Seen from the link to the folder, “..” would be another folder.
        let other = try folder.write(Data("other".utf8), as: "b/original.ico")
        let icons = folder.url.appending(path: "icons")
        try manager.createSymbolicLink(atPath: icons.path(percentEncoded: false), withDestinationPath: "real/icons")
        try manager.createSymbolicLink(atPath: icons.appending(path: "icon.ico").path(percentEncoded: false),
                                       withDestinationPath: "../b/original.ico")

        let replaceable = try IconExporter.existingFiles(for: [.ico], of: source, in: icons)
        _ = try IconExporter.export(source, as: [.ico], to: icons, replacing: replaceable)
        #expect(try Data(contentsOf: folder.url.appending(path: "real/b/original.ico")).count > 1000)
        #expect(try Data(contentsOf: other) == Data("other".utf8))
    }

    /// One icon would replace the other. The original may be missing, or be the other file.
    @Test(arguments: [("original", "original"), ("original", "Original"), (nil, "icon.ico")], [true, false])
    func linksToTheSameFileAreRefused(targets: (ico: String?, icns: String), originalExists: Bool) throws {
        let icons = try makeIconsFolder()
        if originalExists {
            try Data("old".utf8).write(to: icons.appending(path: targets.ico ?? "icon.ico"))
        }
        for (name, target) in [("icon.ico", targets.ico), ("icon.icns", targets.icns)] {
            guard let target else { continue }
            try FileManager.default.createSymbolicLink(atPath: icons.appending(path: name).path(percentEncoded: false),
                                                       withDestinationPath: target)
        }
        #expect(throws: IconExporter.ExportError.sameFile("icon.ico", "icon.icns")) {
            try IconExporter.existingFiles(for: IconFormat.allCases, of: source, in: icons)
        }
        // A single format is fine.
        #expect(try IconExporter.existingFiles(for: [.icns], of: source, in: icons).count == 1)
    }

    @Test func linksToEachOtherAreNotReplaced() throws {
        let link = folder.url.appending(path: "icon.ico")
        try FileManager.default.createSymbolicLink(atPath: link.path(percentEncoded: false),
                                                   withDestinationPath: "icon.ico")
        #expect(throws: POSIXError.self) {
            try IconExporter.export(source, as: [.ico], to: folder.url, replacing: [link])
        }
    }

    /// Also when they are replaced.
    @Test func filesInheritPermissions() throws {
        let icons = try makeIconsFolder()
        let path = icons.path(percentEncoded: false)
        try chmod("+a", "everyone allow read,write,delete,file_inherit", path)
        for replaceable in [[], [icons.appending(path: "icon.ico")]] {
            let files = try IconExporter.export(source, as: [.ico], to: icons, replacing: replaceable)
            let list = try #require(acl_get_file(files[0].path(percentEncoded: false), ACL_TYPE_EXTENDED))
            acl_free(UnsafeMutableRawPointer(list))
        }
        #expect(try FileManager.default.contentsOfDirectory(atPath: path) == ["icon.ico"])
    }

    @Test func tagsAndCommentsAreKept() throws {
        let file = try folder.write(Data("old".utf8), as: "icon.ico")
        let path = file.path(percentEncoded: false)
        try (file as NSURL).setResourceValue(["Red"], forKey: .tagNamesKey)
        let comment = "com.apple.metadata:kMDItemFinderComment"
        // The last one is a custom icon.
        for name in [comment, "com.apple.ResourceFork"] { try #require(setxattr(path, name, "old", 3, 0, 0) == 0) }
        _ = try IconExporter.export(source, as: [.ico], to: folder.url, replacing: [file])
        #expect(try Data(contentsOf: file).count > 1000)
        #expect(try URL(filePath: path).resourceValues(forKeys: [.tagNamesKey]).tagNames == ["Red"])
        #expect(getxattr(path, comment, nil, 0, 0, 0) == 3)
        #expect(getxattr(path, "com.apple.ResourceFork", nil, 0, 0, 0) == -1)
    }

    @Test func aReadOnlyFileIsReplaced() throws {
        let file = try folder.write(Data("old".utf8), as: "icon.ico")
        let path = file.path(percentEncoded: false)
        try FileManager.default.setAttributes([.posixPermissions: 0o444], ofItemAtPath: path)
        _ = try IconExporter.export(source, as: [.ico], to: folder.url, replacing: [file])
        #expect(try Data(contentsOf: file).count > 1000)
        #expect(try FileManager.default.attributesOfItem(atPath: path)[.posixPermissions] as? Int == 0o444)
    }

    @Test func aRefusedReplacementLeavesTheOldFile() throws {
        let icons = try makeIconsFolder()
        let file = try folder.write(Data("old".utf8), as: "icons/icon.icns")
        let path = icons.path(percentEncoded: false)
        try chmod("+a", "everyone deny delete", file.path(percentEncoded: false))
        try chmod("+a", "everyone deny delete,file_inherit", path)
        // Otherwise the files couldn't be deleted after the test.
        defer { try? chmod("-R", "-N", path) }

        let error = #expect(throws: CocoaError.self) {
            try IconExporter.export(source, as: [.icns], to: icons, replacing: [file])
        }
        #expect(error?.code == .fileWriteNoPermission)
        #expect(try Data(contentsOf: file) == Data("old".utf8))
        #expect(try FileManager.default.contentsOfDirectory(atPath: path) == ["icon.icns"])
    }

    @Test func aMissingFolderIsReported() {
        let missing = folder.url.appending(path: "a:b", directoryHint: .isDirectory)
        for replaceable in [[], [missing.appending(path: "icon.ico")]] {
            #expect(throws: IconExporter.ExportError.folderMissing("a/b")) {
                try IconExporter.export(source, as: [.ico], to: missing, replacing: replaceable)
            }
        }
    }

    @Test func aFolderThatForbidsWritingStaysEmpty() throws {
        let icons = try makeIconsFolder()
        let path = icons.path(percentEncoded: false)
        try chmod("+a", "everyone deny write,file_inherit", path)
        let error = #expect(throws: CocoaError.self) { try IconExporter.export(source, as: [.ico], to: icons) }
        #expect(error?.code == .fileWriteNoPermission)
        #expect(try FileManager.default.contentsOfDirectory(atPath: path).isEmpty)
    }

    @Test func aNameThatIsTooLongIsReported() throws {
        let name = String(repeating: "a", count: 251)
        let source = try ImageLoader.load(folder.write(TestImages.svg(), as: "\(name).svg"))
        let error = #expect(throws: CocoaError.self) { try IconExporter.export(source, as: [.icns], to: folder.url) }
        #expect(error?.code == .fileWriteInvalidFileName)
        #expect(try FileManager.default.contentsOfDirectory(atPath: folder.url.path(percentEncoded: false)).sorted()
            == ["\(name).svg", "icon.svg"])
    }

    @Test func aFolderIsNotReplaced() throws {
        let inTheWay = folder.url.appending(path: "icon.ico")
        try FileManager.default.createDirectory(at: inTheWay, withIntermediateDirectories: false)
        let content = try folder.write(Data("important".utf8), as: "icon.ico/important.txt")
        #expect(throws: IconExporter.ExportError.folderInTheWay("icon.ico")) {
            try IconExporter.existingFiles(for: IconFormat.allCases, of: source, in: folder.url)
        }
        // It may also appear after the question.
        #expect(throws: CocoaError.self) {
            try IconExporter.export(source, as: [.ico], to: folder.url, replacing: [inTheWay])
        }
        #expect(try Data(contentsOf: content) == Data("important".utf8))
    }

    private func makeIconsFolder() throws -> URL {
        let icons = folder.url.appending(path: "icons")
        try FileManager.default.createDirectory(at: icons, withIntermediateDirectories: false)
        return icons
    }

    private func chmod(_ arguments: String...) throws {
        let process = try Process.run(URL(filePath: "/bin/chmod"), arguments: arguments)
        process.waitUntilExit()
        try #require(process.terminationStatus == 0)
    }
}
