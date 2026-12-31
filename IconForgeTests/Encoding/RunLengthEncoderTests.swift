import Foundation
import Testing
@testable import IconForge

/// The reverse of `RunLengthEncoder.encode`.
func decodeRunLengths(_ data: Data) -> [UInt8] {
    var bytes = Array(data)[...]
    var result: [UInt8] = []
    while let control = bytes.popFirst() {
        if control < 128 {
            result += bytes.prefix(Int(control) + 1)
            bytes = bytes.dropFirst(Int(control) + 1)
        } else if let value = bytes.popFirst() {
            result += [UInt8](repeating: value, count: Int(control) - 125)
        }
    }
    return result
}

struct RunLengthEncoderTests {
    @Test(arguments: [
        ([], []),
        ([7], [0, 7]),
        ([7, 7], [1, 7, 7]),
        ([7, 7, 7], [128, 7]),
        ([1, 2, 7, 7, 7, 3], [1, 1, 2, 128, 7, 0, 3]),
    ] as [([UInt8], [UInt8])])
    func knownBytes(input: [UInt8], output: [UInt8]) {
        #expect(Array(RunLengthEncoder.encode(input)) == output)
    }

    @Test(arguments: [127, 128, 129, 130, 131, 132, 133, 260, 1024])
    func longInputsAreSplit(count: Int) {
        let run = [UInt8](repeating: 9, count: count)
        let noRun = (0..<count).map { UInt8($0 % 251) }
        for bytes in [run, noRun, noRun + run, run + noRun] {
            #expect(decodeRunLengths(RunLengthEncoder.encode(bytes)) == bytes)
        }
    }
}
