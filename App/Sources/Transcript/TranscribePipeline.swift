import Foundation
import WorkToolsCore

final class TranscribePipeline {
    private let recognizer: SenseVoiceRecognizer
    private let vadModel: URL

    init(recognizer: SenseVoiceRecognizer, vadModel: URL) {
        self.recognizer = recognizer
        self.vadModel = vadModel
    }

    func run(
        pcm: PCM,
        sourceName: String,
        settings: AppSettings,
        onProgress: (Double, String) -> Void
    ) throws -> Transcript {
        onProgress(0.1, "切分语音段")
        let segments = try VadSegmenter.segment(pcm, model: vadModel)

        guard !segments.isEmpty else {
            return Transcript(
                title: "未识别到语音",
                sourceName: sourceName,
                sourceDuration: pcm.durationSeconds(),
                text: "",
                issues: [],
                segments: []
            )
        }

        var texts: [String] = []
        for (index, segment) in segments.enumerated() {
            let text = try recognizer.transcribe(segment)
            texts.append(text)
            onProgress(0.2 + 0.7 * Double(index + 1) / Double(segments.count), "识别中 \(index + 1)/\(segments.count)")
        }

        onProgress(0.95, "整理文稿")
        let merged = SegmentMerger.mergeSegments(texts)
        let normalized = NumberNormalizer.normalize(merged, enabled: settings.normalizeNumbers)
        let issues = TermMatcher.findIssues(normalized, terms: settings.terms)

        onProgress(1.0, "完成")
        return Transcript(
            title: "识别结果",
            sourceName: sourceName,
            sourceDuration: pcm.durationSeconds(),
            text: normalized,
            issues: issues,
            segments: texts
        )
    }
}
