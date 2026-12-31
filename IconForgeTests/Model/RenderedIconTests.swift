import Testing
@testable import IconForge

struct RenderedIconTests {
    @Test func colorsNoLongerDependOnAlpha() {
        #expect(unpremultiplied([128, 64, 0, 128]) == [255, 128, 0, 128])
        #expect(unpremultiplied([10, 20, 30, 255]) == [10, 20, 30, 255])
        #expect(unpremultiplied([0, 0, 0, 0]) == [0, 0, 0, 0])
        // Rounding must not overflow.
        #expect(unpremultiplied([2, 1, 0, 1]) == [255, 255, 0, 1])
    }
}
