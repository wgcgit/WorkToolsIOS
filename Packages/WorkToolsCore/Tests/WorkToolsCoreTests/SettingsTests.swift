import XCTest
@testable import WorkToolsCore

final class SettingsTests: XCTestCase {
    func testDefaults() {
        let s = AppSettings()
        XCTAssertTrue(s.normalizeNumbers)
        XCTAssertEqual(s.quality, .standard)
        XCTAssertTrue(s.terms.isEmpty)
    }

    func testCodableRoundTrip() throws {
        var s = AppSettings()
        s.normalizeNumbers = false
        s.quality = .high
        s.terms = [Term(correct: "张伟", aliases: ["章伟"])]
        let data = try JSONEncoder().encode(s)
        let back = try JSONDecoder().decode(AppSettings.self, from: data)
        XCTAssertEqual(back, s)
    }

    func testQualityDisplay() {
        XCTAssertEqual(AudioQuality.standard.displayName, "标准")
        XCTAssertEqual(AudioQuality.high.displayName, "高音质")
    }

    /// 老的 settings.json 缺字段时要能解码出来，不能整个丢掉用户的术语表。
    /// （以后给 AppSettings 加字段时尤其重要。）
    func testDecodesPartialJSONWithDefaults() throws {
        let json = Data("""
        { "normalizeNumbers": false }
        """.utf8)
        let s = try JSONDecoder().decode(AppSettings.self, from: json)
        XCTAssertFalse(s.normalizeNumbers)
        XCTAssertEqual(s.quality, .standard)
        XCTAssertTrue(s.terms.isEmpty)
    }

    func testDecodesEmptyObjectWithDefaults() throws {
        let s = try JSONDecoder().decode(AppSettings.self, from: Data("{}".utf8))
        XCTAssertEqual(s, AppSettings())
    }
}
