import XCTest
@testable import WorkToolsCore

final class NumberNormalizerTests: XCTestCase {
    func testConvertsChineseNumbers() {
        XCTAssertEqual(NumberNormalizer.normalize("一千二百"), "1200")
        XCTAssertEqual(NumberNormalizer.normalize("十"), "10")
    }

    func testPercent() {
        XCTAssertEqual(NumberNormalizer.normalize("百分之三十"), "30%")
    }

    func testDisabledIsPassthrough() {
        XCTAssertEqual(NumberNormalizer.normalize("一千二百", enabled: false), "一千二百")
    }

    func testLeavesPlainTextAlone() {
        XCTAssertEqual(NumberNormalizer.normalize("今天天气不错"), "今天天气不错")
    }

    func testCnNumberToNumber() {
        XCTAssertEqual(NumberNormalizer.cnNumberToNumber("一千二百"), 1200)
        XCTAssertNil(NumberNormalizer.cnNumberToNumber("abc"))
    }

    /// 与 Mac 版（WorkToolsMac/electron/lib/transcribe/normalize.js）行为对齐。
    func testMatchesMacReferenceBehavior() {
        XCTAssertEqual(NumberNormalizer.cnNumberToNumber("一百二十"), 120)
        XCTAssertEqual(NumberNormalizer.cnNumberToNumber("三千"), 3000)
        XCTAssertEqual(NumberNormalizer.cnNumberToNumber("十"), 10)
        XCTAssertEqual(NumberNormalizer.cnNumberToNumber("一万二千"), 12000)
        XCTAssertNil(NumberNormalizer.cnNumberToNumber("会议"))

        let out = NumberNormalizer.normalize("我们一共有一百二十个文件，下午三点开会。", enabled: true)
        XCTAssertTrue(out.contains("120"))
        XCTAssertTrue(out.contains("3"))

        // 语气词保留，不做删减。
        let filler = NumberNormalizer.normalize("嗯我们这个方案呢其实还行", enabled: true)
        XCTAssertTrue(filler.contains("嗯"))
        XCTAssertTrue(filler.contains("呢"))
    }
}
