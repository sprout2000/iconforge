import Foundation

/// The compression of the small images in ICNS files.
///
/// A control byte below 128 is followed by that many bytes plus one to copy. Any other is followed by one
/// byte to repeat, 3 times for 128 and up to 130 times for 255.
enum RunLengthEncoder {
    private static let runLengths = 3...130
    private static let maximumCopyLength = 128

    static func encode(_ bytes: [UInt8]) -> Data {
        var data = Data()
        var copyStart = 0
        var index = 0

        func copy(upTo end: Int) {
            while copyStart < end {
                let count = min(end - copyStart, maximumCopyLength)
                data.append(UInt8(count - 1))
                data.append(contentsOf: bytes[copyStart..<copyStart + count])
                copyStart += count
            }
        }

        while index < bytes.count {
            let limit = min(bytes.count, index + runLengths.upperBound)
            let end = bytes[index..<limit].firstIndex { $0 != bytes[index] } ?? limit
            let count = end - index
            if runLengths.contains(count) {
                copy(upTo: index)
                data.append(UInt8(count - runLengths.lowerBound + 128))
                data.append(bytes[index])
                copyStart = end
            }
            index = end
        }
        copy(upTo: bytes.count)
        return data
    }
}
