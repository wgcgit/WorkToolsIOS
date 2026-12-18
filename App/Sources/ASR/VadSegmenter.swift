import Foundation
import SherpaOnnx
import WorkToolsCore

enum VadSegmenter {
    static let windowSize = 512

    enum VadError: LocalizedError {
        case cannotCreate

        var errorDescription: String? {
            "语音分段模型初始化失败"
        }
    }

    static func segment(
        _ pcm: PCM,
        model: URL,
        threshold: Float = 0.5,
        minSilenceMs: Int = 500,
        maxSegmentSec: Int = 30
    ) throws -> [PCM] {
        let sileroConfig = sherpaOnnxSileroVadModelConfig(
            model: model.path,
            threshold: threshold,
            minSilenceDuration: Float(minSilenceMs) / 1000,
            minSpeechDuration: 0.25,
            windowSize: windowSize,
            maxSpeechDuration: Float(maxSegmentSec)
        )
        var vadModelConfig = sherpaOnnxVadModelConfig(
            sileroVad: sileroConfig,
            sampleRate: Int32(pcm.sampleRate),
            numThreads: 1,
            provider: "cpu",
            debug: 0
        )

        let vad = SherpaOnnxVoiceActivityDetectorWrapper(
            config: &vadModelConfig,
            buffer_size_in_seconds: 120
        )

        let samples = pcm.samples
        var offset = 0
        while offset < samples.count {
            let end = min(offset + windowSize, samples.count)
            vad.acceptWaveform(samples: Array(samples[offset..<end]))
            offset = end
        }
        vad.flush()

        var result: [PCM] = []
        while !vad.isEmpty() {
            let segment = vad.front()
            vad.pop()
            guard !segment.samples.isEmpty else { continue }
            result.append(PCM(sampleRate: pcm.sampleRate, samples: segment.samples))
        }
        return result
    }
}
