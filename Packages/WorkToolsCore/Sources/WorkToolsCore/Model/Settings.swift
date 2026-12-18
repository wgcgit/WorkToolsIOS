import Foundation

public enum AudioQuality: String, Codable, CaseIterable, Identifiable {
    case standard
    case high

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .standard: return "标准"
        case .high: return "高音质"
        }
    }

    public var detail: String {
        switch self {
        case .standard: return "16 kHz · 单声道 · 64 kbps"
        case .high: return "44.1 kHz · 立体声 · 192 kbps"
        }
    }
}

public struct AppSettings: Codable, Equatable {
    public var normalizeNumbers: Bool
    public var quality: AudioQuality
    public var terms: [Term]

    public init(
        normalizeNumbers: Bool = true,
        quality: AudioQuality = .standard,
        terms: [Term] = []
    ) {
        self.normalizeNumbers = normalizeNumbers
        self.quality = quality
        self.terms = terms
    }

    /// 手动实现解码：缺字段时用默认值兜底，而不是整个解码失败。
    ///
    /// 合成出来的 `init(from:)` 会要求每个字段都在 JSON 里，
    /// 以后给 `AppSettings` 加字段时，老的 settings.json 会解码失败，
    /// 用户的术语表就丢了。Mac 版 `loadSettings()` 是 `{...DEFAULTS, ...stored}`
    /// 浅合并，行为一致。
    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.normalizeNumbers = try container.decodeIfPresent(Bool.self, forKey: .normalizeNumbers) ?? true
        self.quality = try container.decodeIfPresent(AudioQuality.self, forKey: .quality) ?? .standard
        self.terms = try container.decodeIfPresent([Term].self, forKey: .terms) ?? []
    }
}
