import Foundation

/// 术语表条目：正确写法 + 常见误写别名。
///
/// 定义照抄实施计划 Task A4 Step 5（A4 的 `TermMatcher.swift` 里有一份同名定义；
/// 合并时保留本文件、删除那份）。
public struct Term: Codable, Equatable, Hashable {
    public var correct: String
    public var aliases: [String]

    public init(correct: String, aliases: [String] = []) {
        self.correct = correct
        self.aliases = aliases
    }
}
