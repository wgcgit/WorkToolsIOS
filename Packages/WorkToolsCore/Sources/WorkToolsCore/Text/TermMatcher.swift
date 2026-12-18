import Foundation

public struct Term: Codable, Equatable, Hashable {
    public var correct: String
    public var aliases: [String]

    public init(correct: String, aliases: [String] = []) {
        self.correct = correct
        self.aliases = aliases
    }
}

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

public enum TermMatcher {
    /// 在文本里找疑似写错的术语（只标出来，不自动替换）。
    public static func findIssues(
        _ text: String,
        terms: [Term],
        threshold: Double = 0.72
    ) -> [TermIssue] {
        guard !text.isEmpty, !terms.isEmpty else { return [] }
        let chars = Array(text)
        var issues: [TermIssue] = []
        var taken = Set<Int>()

        for term in terms {
            let correct = term.correct.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !correct.isEmpty else { continue }
            let termSyll = Pinyin.syllables(correct)
            let len = correct.count
            guard len > 0, !termSyll.isEmpty else { continue }
            guard chars.count >= len else { continue }

            for i in 0...(chars.count - len) {
                var overlap = false
                for k in i..<(i + len) where taken.contains(k) { overlap = true; break }
                if overlap { continue }
                let window = String(chars[i..<(i + len)])
                if window == correct { continue }
                if term.aliases.contains(where: { $0.trimmingCharacters(in: .whitespacesAndNewlines) == window }) { continue }
                // 直接用窗口字符算音节：不能从压缩过的 textSyll 里按字符下标切
                // （textSyll 已剔掉非汉字，下标与 chars 不对齐）
                let winSyll = Pinyin.syllables(window)
                let score = Pinyin.similarity(winSyll, termSyll)
                if score >= threshold {
                    issues.append(TermIssue(
                        start: i, end: i + len, text: window,
                        suggestion: correct, term: correct,
                        score: (score * 1000).rounded() / 1000
                    ))
                    for k in i..<(i + len) { taken.insert(k) }
                    break
                }
            }
        }
        return issues.sorted { $0.start < $1.start }
    }
}
