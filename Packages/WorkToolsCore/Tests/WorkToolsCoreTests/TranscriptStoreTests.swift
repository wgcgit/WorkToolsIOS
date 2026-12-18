import XCTest
@testable import WorkToolsCore

final class TranscriptStoreTests: XCTestCase {
    private func sample(_ title: String = "示例", createdAt: Date = Date()) -> Transcript {
        Transcript(
            title: title,
            sourceName: "a.m4a",
            sourceDuration: 60,
            text: "正文",
            issues: [],
            segments: ["正文"],
            createdAt: createdAt,
            updatedAt: createdAt
        )
    }

    func testInMemorySaveAndRead() throws {
        let store = InMemoryTranscriptStore()
        try store.save(sample())
        XCTAssertEqual(try store.all().count, 1)
        XCTAssertEqual(try store.all().first?.title, "示例")
    }

    func testDeleteOne() throws {
        let store = InMemoryTranscriptStore()
        // 显式指定创建时间：all() 按 createdAt 倒序（最新在前）返回
        let t0 = Date(timeIntervalSince1970: 1_000)
        let t1 = Date(timeIntervalSince1970: 2_000)
        try store.save(sample("A", createdAt: t0))
        try store.save(sample("B", createdAt: t1))
        let first = try XCTUnwrap(try store.all().first)
        XCTAssertEqual(first.title, "B")
        try store.delete(id: first.id)
        XCTAssertEqual(try store.all().map(\.title), ["A"])
    }

    func testClearAll() throws {
        let store = InMemoryTranscriptStore()
        try store.save(sample("A"))
        try store.save(sample("B"))
        try store.clear()
        XCTAssertTrue(try store.all().isEmpty)
    }

    func testJSONFileRoundTrip() throws {
        let dir = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }
        let url = dir.appendingPathComponent("transcripts.json")
        let store = JSONFileTranscriptStore(url: url)
        try store.save(sample("落盘"))
        let reopened = JSONFileTranscriptStore(url: url)
        XCTAssertEqual(try reopened.all().first?.title, "落盘")
    }
}
