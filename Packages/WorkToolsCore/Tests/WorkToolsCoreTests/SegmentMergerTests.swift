import XCTest
@testable import WorkToolsCore

final class SegmentMergerTests: XCTestCase {
    func testStripsRepeatedPrefix() {
        let prev = "今天我们来聊聊这个项目"
        let next = "这个项目的进度怎么样"
        // 与 Mac 版 merge.js 行为一致：公共子串是「这个项目」（4 字），
        // 只删掉这段完全重复的前缀，连接处的「的」保留。
        XCTAssertEqual(SegmentMerger.stripOverlap(prev, next), "的进度怎么样")
    }

    func testKeepsDistinctSegments() {
        XCTAssertEqual(
            SegmentMerger.stripOverlap("今天天气很好", "我们开始吧"),
            "我们开始吧"
        )
    }

    func testMergeJoinsWithBlankLine() {
        XCTAssertEqual(
            SegmentMerger.mergeSegments(["第一段", "第二段"]),
            "第一段\n\n第二段"
        )
    }

    func testMergeSkipsEmpty() {
        XCTAssertEqual(
            SegmentMerger.mergeSegments(["", "  ", "只有一句"]),
            "只有一句"
        )
    }

    // 整段都被吃光时保留原文，避免丢内容（Mac 版同款行为）。
    func testKeepsOriginalWhenWholeSegmentConsumed() {
        XCTAssertEqual(
            SegmentMerger.stripOverlap("进度怎么样", "进度怎么样"),
            "进度怎么样"
        )
    }

    // 公共子串未落在段首 → 不是重复前缀，不动。
    func testKeepsNextWhenOverlapNotAtHead() {
        XCTAssertEqual(
            SegmentMerger.stripOverlap("今天我们来聊聊这个项目", "那么这个项目如何"),
            "那么这个项目如何"
        )
    }
}
