import Foundation
import Testing
@testable import IconForge

struct LocalizationTests {
    @Test(arguments: [
        ("Create ICO and ICNS from PNG / SVG", "PNG / SVG から ICO・ICNS を作成"),
        ("Drop a PNG or SVG\nhere", "PNG または SVG を\nここにドロップ"),
        ("Input requirements", "入力の要件"),
        ("Convert and Save…", "変換して保存…"),
    ])
    func theAppIsInJapanese(key: String, translation: String) throws {
        let app = Bundle(for: ForgeModel.self)
        let japanese = try #require(app.path(forResource: "ja", ofType: "lproj").flatMap(Bundle.init(path:)))
        #expect(japanese.localizedString(forKey: key, value: nil, table: nil) == translation)
    }
}
