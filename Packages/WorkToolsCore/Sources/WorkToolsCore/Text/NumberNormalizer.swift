import Foundation

public enum NumberNormalizer {
    private static let digits: [Character: Int] = [
        "零": 0, "〇": 0, "一": 1, "壹": 1, "二": 2, "两": 2, "贰": 2,
        "三": 3, "叁": 3, "四": 4, "肆": 4, "五": 5, "伍": 5,
        "六": 6, "陆": 6, "七": 7, "柒": 7, "八": 8, "捌": 8,
        "九": 9, "玖": 9,
    ]

    private static let units: [Character: Int] = [
        "十": 10, "百": 100, "千": 1000,
    ]

    private static let bigUnits: [Character: Int] = [
        "万": 10_000, "亿": 100_000_000,
    ]

    /// 中文数字串 → 阿拉伯数字。无法解析返回 nil。
    public static func cnNumberToNumber(_ s: String) -> Int? {
        guard !s.isEmpty else { return nil }
        var total = 0
        var section = 0
        var current = 0
        var matched = false
        for ch in s {
            if let d = digits[ch] {
                current = d
                matched = true
            } else if let u = units[ch] {
                section += (current == 0 ? 1 : current) * u
                current = 0
                matched = true
            } else if let u = bigUnits[ch] {
                section = (section + current) * u
                total += section
                section = 0
                current = 0
                matched = true
            } else {
                return nil
            }
        }
        guard matched else { return nil }
        return total + section + current
    }

    /// 文本里的中文数字 → 阿拉伯数字。
    public static func normalize(_ text: String, enabled: Bool = true) -> String {
        guard enabled, !text.isEmpty else { return text }
        var out = text

        // 百分之X → X%
        out = replace(out, pattern: "百分之[零〇一壹二两贰三叁四肆五伍六陆七柒八捌九玖十拾百佰千仟万亿点]+") { match in
            let body = String(match.dropFirst(3))
            guard let v = cnNumberToNumber(body) else { return match }
            return "\(v)%"
        }

        // 纯中文数字串 → 阿拉伯数字
        out = replace(out, pattern: "[零〇一壹二两贰三叁四肆五伍六陆七柒八捌九玖十拾百佰千仟万亿]+") { match in
            guard let v = cnNumberToNumber(String(match)) else { return match }
            return String(v)
        }

        return out
    }

    /// 把文本里匹配 `pattern` 的子串交给 `transform`。
    private static func replace(
        _ text: String,
        pattern: String,
        transform: @escaping (String) -> String
    ) -> String {
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return text }
        let ns = text as NSString
        var result = ""
        var last = 0
        regex.enumerateMatches(in: text, range: NSRange(location: 0, length: ns.length)) { m, _, _ in
            guard let m else { return }
            result += ns.substring(with: NSRange(location: last, length: m.range.location - last))
            result += transform(ns.substring(with: m.range))
            last = m.range.location + m.range.length
        }
        result += ns.substring(from: last)
        return result
    }
}
