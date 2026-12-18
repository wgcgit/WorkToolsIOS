import Foundation

public enum Pinyin {
    /// 拼音表。SPM 的 `.copy("Resources/pinyin-table.json")` 会把文件**平铺**到
    /// bundle 根目录（不是 Resources/ 子目录），所以这里不带 subdirectory 查找。
    /// 已实测确认（Linux + swift 6.3.3）。
    private static let table: [Character: String] = {
        guard let url = Bundle.module.url(forResource: "pinyin-table", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let obj = try? JSONSerialization.jsonObject(with: data) as? [String: String]
        else { return [:] }
        var map: [Character: String] = [:]
        map.reserveCapacity(obj.count)
        for (k, v) in obj { if let ch = k.first { map[ch] = v } }
        return map
    }()

    /// 文本 → 音节数组（无声调）。非汉字不产生音节。
    public static func syllables(_ text: String) -> [String] {
        text.compactMap { table[$0] }
    }

    /// 音节序列相似度 0~1。
    public static func similarity(_ a: [String], _ b: [String]) -> Double {
        if a.isEmpty && b.isEmpty { return 1 }
        let maxLen = max(a.count, b.count)
        if maxLen == 0 { return 0 }
        return 1.0 - Double(syllableDistance(a, b)) / Double(maxLen)
    }

    /// 音节序列编辑距离。
    public static func syllableDistance(_ a: [String], _ b: [String]) -> Int {
        if a.isEmpty { return b.count }
        if b.isEmpty { return a.count }
        var dp = [Int](repeating: 0, count: b.count + 1)
        for j in 0...b.count { dp[j] = j }
        for i in 1...a.count {
            var prev = dp[0]
            dp[0] = i
            for j in 1...b.count {
                let tmp = dp[j]
                let cost = a[i - 1] == b[j - 1] ? 0 : 1
                dp[j] = min(dp[j - 1] + 1, dp[j] + 1, prev + cost)
                prev = tmp
            }
        }
        return dp[b.count]
    }
}
