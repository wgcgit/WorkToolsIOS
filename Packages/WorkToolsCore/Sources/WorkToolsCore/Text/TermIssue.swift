import Foundation

/// 术语表里疑似写错的一处（Task A4 定义，此处独立成文件以避免合并冲突）。
public struct TermIssue: Codable, Equatable {
    public var start: Int
    public var end: Int
    public var text: String
    public var suggestion: String
    public var term: String
    public var score: Double

    public init(start: Int, end: Int, text: String, suggestion: String, term: String, score: Double) {
        self.start = start
        self.end = end
        self.text = text
        self.suggestion = suggestion
        self.term = term
        self.score = score
    }
}
