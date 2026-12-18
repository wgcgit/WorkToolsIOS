import XCTest
@testable import WorkToolsCore

final class TermMatcherTests: XCTestCase {
    func testSyllablesSplitChineseText() {
        XCTAssertEqual(Pinyin.syllables("张伟"), ["zhang", "wei"])
    }

    /// 拼音表是 SPM 资源（Resources/pinyin-table.json）。
    /// `.copy` 会把文件平铺到 bundle 根目录，所以这里用不带 subdirectory 的查找。
    /// 资源没打进来时，syllables 会静默返回空数组 —— 这条断言把那种情况暴露出来。
    func testPinyinTableResourceIsBundled() {
        XCTAssertNotNil(
            Bundle.module.url(forResource: "pinyin-table", withExtension: "json"),
            "拼音表资源没打进 bundle，Package.swift 的 resources 声明或资源文件本身有问题"
        )
        XCTAssertFalse(Pinyin.syllables("张伟").isEmpty)
    }

    func testSyllablesKeepsNonChineseOut() {
        XCTAssertEqual(Pinyin.syllables("hello"), [])
    }

    func testFindsMisspelledTerm() {
        let terms = [Term(correct: "张伟", aliases: [])]
        let issues = TermMatcher.findIssues("今天张伪来开会", terms: terms)
        XCTAssertEqual(issues.count, 1)
        XCTAssertEqual(issues.first?.text, "张伪")
        XCTAssertEqual(issues.first?.suggestion, "张伟")
    }

    func testExactMatchIsNotAnIssue() {
        let terms = [Term(correct: "张伟", aliases: [])]
        XCTAssertTrue(TermMatcher.findIssues("张伟来了", terms: terms).isEmpty)
    }

    func testAliasIsNotAnIssue() {
        let terms = [Term(correct: "张伟", aliases: ["章伟"])]
        XCTAssertTrue(TermMatcher.findIssues("章伟来了", terms: terms).isEmpty)
    }

    func testNoTermsNoIssues() {
        XCTAssertTrue(TermMatcher.findIssues("随便什么话", terms: []).isEmpty)
    }

    /// 混排文本里窗口音节的下标必须对齐。
    ///
    /// Mac 版（terms.js）用 `textSyll.slice(i, i + len)` 按字符下标切音节数组，
    /// 但那边的音节数组把连续非汉字合并成一个 token，下标会错位，
    /// 实测 "张伟abc张伪" 在 Mac 上误报 [3,5,"bc"]（把 "bc" 当成错词）。
    /// 这里按窗口字符重算音节，位置必须落在真正的错词上。
    func testMixedLatinWindowAlignment() {
        let terms = [Term(correct: "张伟", aliases: [])]
        let issues = TermMatcher.findIssues("张伟abc张伪", terms: terms)
        XCTAssertEqual(issues.count, 1)
        XCTAssertEqual(issues.first?.start, 5)
        XCTAssertEqual(issues.first?.text, "张伪")
    }
}
