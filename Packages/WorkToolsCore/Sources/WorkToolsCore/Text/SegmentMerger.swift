import Foundation

public enum SegmentMerger {
    /// 最长公共子串（后缀 DP）。
    public static func longestCommonSubstring(
        _ a: String,
        _ b: String
    ) -> (length: Int, startA: Int, startB: Int) {
        let ac = Array(a), bc = Array(b)
        if ac.isEmpty || bc.isEmpty { return (0, -1, -1) }
        var dp = [Int](repeating: 0, count: bc.count + 1)
        var best = 0, startA = -1, startB = -1
        for i in 1...ac.count {
            var prevDiag = 0
            for j in 1...bc.count {
                let tmp = dp[j]
                if ac[i - 1] == bc[j - 1] {
                    dp[j] = prevDiag + 1
                    if dp[j] > best {
                        best = dp[j]
                        startA = i - dp[j]
                        startB = j - dp[j]
                    }
                } else {
                    dp[j] = 0
                }
                prevDiag = tmp
            }
        }
        return (best, startA, startB)
    }

    /// 去掉 next 开头与 prev 尾部重复的部分。
    public static func stripOverlap(
        _ prev: String,
        _ next: String,
        minLen: Int = 4,
        maxLen: Int = 20
    ) -> String {
        guard !prev.isEmpty, !next.isEmpty else { return next }
        let window = max(60, minLen * 6)
        let tail = String(prev.suffix(window))
        let head = String(next.prefix(window))
        let (length, startA, startB) = longestCommonSubstring(tail, head)
        guard length >= minLen, length <= maxLen else { return next }
        guard startB == 0 else { return next }
        guard startA + length == tail.count else { return next }
        let rest = String(next.dropFirst(length))
        return rest.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? next : rest
    }

    /// 合并识别段：相邻段去掉重叠重复，段间空一行。
    public static func mergeSegments(_ segments: [String], minLen: Int = 4) -> String {
        var paragraphs: [String] = []
        var prev = ""
        for raw in segments {
            let seg = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            if seg.isEmpty { continue }
            paragraphs.append(
                stripOverlap(prev, seg, minLen: minLen)
                    .trimmingCharacters(in: .whitespacesAndNewlines)
            )
            prev = seg
        }
        return paragraphs.joined(separator: "\n\n")
    }
}
