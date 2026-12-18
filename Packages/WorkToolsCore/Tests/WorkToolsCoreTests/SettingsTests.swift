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
}
