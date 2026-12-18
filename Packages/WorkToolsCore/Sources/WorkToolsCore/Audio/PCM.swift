import Foundation

public struct PCM: Equatable, Sendable {
    public let sampleRate: Int
    public let samples: [Float]

    public init(sampleRate: Int, samples: [Float]) {
        self.sampleRate = sampleRate
        self.samples = samples
    }

    public func durationSeconds() -> Double {
        guard sampleRate > 0 else { return 0 }
        return Double(samples.count) / Double(sampleRate)
    }

    /// 切出一段（毫秒），越界自动收敛。
    public func slice(fromMs: Int, toMs: Int) -> PCM {
        let start = max(0, min(samples.count, Int(Double(fromMs) / 1000 * Double(sampleRate))))
        let end = max(start, min(samples.count, Int(Double(toMs) / 1000 * Double(sampleRate))))
        return PCM(sampleRate: sampleRate, samples: Array(samples[start..<end]))
    }
}
