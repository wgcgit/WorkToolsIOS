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
}
