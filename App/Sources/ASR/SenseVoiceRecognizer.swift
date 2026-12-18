import Foundation
import SherpaOnnx
import WorkToolsCore

final class SenseVoiceRecognizer {
    private let recognizer: SherpaOnnxOfflineRecognizer

    enum RecognizerError: LocalizedError {
        case cannotCreate

        var errorDescription: String? {
            "识别模型初始化失败"
        }
    }

    init(model: URL, tokens: URL, language: String = "auto", numThreads: Int = 2) throws {
        let senseVoiceConfig = sherpaOnnxOfflineSenseVoiceModelConfig(
            model: model.path,
            language: language,
            useInverseTextNormalization: true
        )

        let modelConfig = sherpaOnnxOfflineModelConfig(
            tokens: tokens.path,
            numThreads: numThreads,
            provider: "cpu",
            debug: 0,
            senseVoice: senseVoiceConfig
        )

        let featConfig = sherpaOnnxFeatureConfig(
            sampleRate: 16_000,
            featureDim: 80
        )

        var config = sherpaOnnxOfflineRecognizerConfig(
            featConfig: featConfig,
            modelConfig: modelConfig,
            decodingMethod: "greedy_search",
            maxActivePaths: 4,
            hotwordsScore: 0,
            blankPenalty: 0
        )

        recognizer = SherpaOnnxOfflineRecognizer(config: &config)
    }

    func transcribe(_ pcm: PCM) throws -> String {
        let result = recognizer.decode(samples: pcm.samples, sampleRate: pcm.sampleRate)
        return SenseVoiceRecognizer.clean(result.text)
    }

    /// 剥掉 SenseVoice 的语言/情绪/事件标签，例如 `<|zh|><|NEUTRAL|><|Speech|>`。
    static func clean(_ raw: String) -> String {
        let stripped = raw.replacingOccurrences(
            of: "<\\|[^|]*\\|>",
            with: "",
            options: .regularExpression
        )
        return stripped.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
