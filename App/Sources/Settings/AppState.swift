import Foundation
import Combine
import WorkToolsCore

/// 全局应用状态：设置项 + 文稿列表。
///
/// 设置项改动（`settings` 被整体重新赋值）会自动落盘到 `settings.json`；
/// 文稿列表走 `TranscriptStore` 持久化。
@MainActor
final class AppState: ObservableObject {
    @Published var settings: AppSettings {
        didSet { saveSettings() }
    }

    @Published private(set) var transcripts: [Transcript] = []

    private let settingsURL: URL
    private let store: TranscriptStore

    init(settingsURL: URL? = nil, store: TranscriptStore? = nil) {
        let base = (try? FileManager.default.url(
            for: .applicationSupportDirectory,
            in: .userDomainMask,
            appropriateFor: nil,
            create: true
        )) ?? FileManager.default.temporaryDirectory
        let appDir = base.appendingPathComponent("办公常用工具", isDirectory: true)
        try? FileManager.default.createDirectory(at: appDir, withIntermediateDirectories: true)

        // 计划原文写的是 `self.settingsURL`，但那时 `self.settings` 还没初始化，
        // 类在初始化完成前访问 self 的属性会编译报错（"self used before all
        // stored properties are initialized"）。改用局部常量。
        let resolvedSettingsURL = settingsURL ?? appDir.appendingPathComponent("settings.json")
        let resolvedStore = store ?? JSONFileTranscriptStore(url: appDir.appendingPathComponent("transcripts.json"))

        self.settingsURL = resolvedSettingsURL
        self.store = resolvedStore

        if let data = try? Data(contentsOf: resolvedSettingsURL),
           let decoded = try? JSONDecoder().decode(AppSettings.self, from: data) {
            self.settings = decoded
        } else {
            self.settings = AppSettings()
        }
        reloadTranscripts()
    }

    func reloadTranscripts() {
        let all = (try? store.all()) ?? []
        transcripts = all
    }

    func save(_ transcript: Transcript) {
        try? store.save(transcript)
        reloadTranscripts()
    }

    func deleteTranscript(id: UUID) {
        try? store.delete(id: id)
        reloadTranscripts()
    }

    func clearTranscripts() {
        try? store.clear()
        reloadTranscripts()
    }

    /// 新增术语。整份 `settings` 重新赋值，而不是原地改 `settings.terms`：
    /// 原地改嵌套数组不会触发 `@Published` 的 `objectWillChange`，
    /// 也不会触发 `didSet`，视图不刷新、文件也不落盘。
    func addTerm(_ correct: String) {
        let t = correct.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !t.isEmpty else { return }
        guard !settings.terms.contains(where: { $0.correct == t }) else { return }
        var updated = settings
        updated.terms.append(Term(correct: t))
        settings = updated
    }

    func removeTerm(correct: String) {
        guard settings.terms.contains(where: { $0.correct == correct }) else { return }
        var updated = settings
        updated.terms.removeAll { $0.correct == correct }
        settings = updated
    }

    private func saveSettings() {
        guard let data = try? JSONEncoder().encode(settings) else { return }
        try? data.write(to: settingsURL, options: .atomic)
    }
}
