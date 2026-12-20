import AVFoundation
import Combine
import SwiftUI
import UniformTypeIdentifiers
import WorkToolsCore

/// 识别页的状态：模型状态 + 下载进度 + 识别进度。
///
/// 不是 `@MainActor`：它只是个可观察的状态盒，写操作全部发生在主线程
/// （下载回调和识别回调都 `Task { @MainActor in ... }` 转发过来）。
final class RecognitionSession: ObservableObject {
    enum ModelState: Equatable {
        case ready
        case missing
        case downloading
        case failed(String)

        /// 下载失败时的错误信息（其它状态返回 nil）。
        var failureMessage: String? {
            if case .failed(let message) = self { return message }
            return nil
        }
    }

    /// 模型状态。`.ready` / `.missing` 取决于模型文件在不在。
    @Published var modelState: ModelState
    /// 模型下载进度 0...1（按字节算）。
    @Published var downloadFraction: Double = 0
    /// 当前正在下载的文件名。
    @Published var downloadLabel: String = ""
    /// 已下载字节 / 总字节。
    @Published var downloadDone: Int64 = 0
    @Published var downloadTotal: Int64 = 0

    /// 识别进行中。
    @Published var extracting = false
    /// 识别进度 0...1。
    @Published var extractFraction: Double = 0
    /// 阶段文案，比如「识别中 3/12」。
    @Published var extractDetail: String = ""
    /// 出错信息（提取阶段）。
    @Published var errorMessage: String?

    /// 每个文件的已下载字节。用来把「按文件报的进度」聚合成总进度。
    private var receivedByLabel: [String: Int64] = [:]

    init() {
        modelState = ModelPaths.isReady ? .ready : .missing
    }

    /// 下载器按文件报进度，这里聚合成总的字节进度。
    func updateDownload(done: Int64, total: Int64, label: String) {
        receivedByLabel[label] = min(done, total)
        let expectedTotal = ModelDownloader.files.reduce(Int64(0)) { $0 + $1.expected }
        let receivedTotal = ModelDownloader.files.reduce(Int64(0)) { acc, spec in
            acc + (receivedByLabel[spec.label] ?? 0)
        }
        downloadTotal = expectedTotal
        downloadDone = min(receivedTotal, expectedTotal)
        let fraction = expectedTotal > 0 ? Double(downloadDone) / Double(expectedTotal) : 0
        downloadFraction = min(1, max(0, fraction))
        downloadLabel = label
    }
}

/// 术语表折叠区。
///
/// 单独拎成一个子视图：`AppState` 是 `@MainActor` 隔离的，
/// 在 `body` 之外碰 `app` 编译期会报错 —— 子视图的 `body` 也是
/// MainActor 上下文，正好在 `body` 里改术语表。
private struct GlossarySection: View {
    @EnvironmentObject var app: AppState

    @State private var expanded = true
    @State private var input = ""
    /// 递增一次就请求把输入框聚焦一次。
    /// iOS 15+ 由 `GlossaryInputField` 里的 @FocusState 接住；
    /// iOS 14 没有 @FocusState，这个请求会落空（旁边本来就有「添加」按钮，不影响用）。
    @State private var focusRequest = 0

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Button {
                    withAnimation(.easeInOut(duration: 0.2)) {
                        expanded.toggle()
                    }
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "chevron.down")
                            .font(.system(size: 15, weight: .semibold))
                            .wtForeground(Theme.textSecondary)
                            .rotationEffect(.degrees(expanded ? 0 : -90))
                        Text("术语表（\(app.settings.terms.count)）")
                            .font(.system(size: 15, weight: .semibold))
                            .wtForeground(Theme.textPrimary)
                    }
                }
                .buttonStyle(.plain)

                Spacer()

                Button {
                    withAnimation(.easeInOut(duration: 0.2)) {
                        expanded = true
                    }
                    focusRequest += 1
                } label: {
                    Text("添加")
                        .font(.system(size: 14, weight: .medium))
                        .wtForeground(Theme.primary)
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 16)
            .frame(height: 44)

            Divider()

            if expanded {
                HStack(spacing: 12) {
                    if #available(iOS 15.0, *) {
                        GlossaryInputField(text: $input, focusRequest: focusRequest) {
                            commitInput()
                        }
                    } else {
                        TextField("例如：张伟", text: $input)
                            .font(.system(size: 15))
                            .wtForeground(Theme.textPrimary)
                            .textFieldStyle(.plain)
                    }
                    Button {
                        commitInput()
                    } label: {
                        Text("添加")
                            .font(.system(size: 14, weight: .medium))
                            .wtForeground(Theme.primary)
                    }
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, 16)
                .frame(height: 44)

                ForEach(app.settings.terms, id: \.correct) { term in
                    Divider()
                    HStack {
                        Text(term.correct)
                            .font(.system(size: 15))
                            .wtForeground(Theme.textPrimary)
                        Spacer()
                        Button {
                            app.removeTerm(correct: term.correct)
                        } label: {
                            Text("移除")
                                .font(.system(size: 14))
                                .wtForeground(Theme.textSecondary)
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(.horizontal, 16)
                    .frame(height: 44)
                }
            }
        }
        .background(Theme.surface)
        .clipShape(RoundedRectangle(cornerRadius: Theme.radius, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: Theme.radius, style: .continuous)
                .stroke(Theme.border, lineWidth: 1)
        )
    }

    /// 把输入框里的词加进术语表。
    /// `app` 是 @MainActor 隔离的，所以这个方法也得标 @MainActor。
    @MainActor
    private func commitInput() {
        let value = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !value.isEmpty else { return }
        app.addTerm(value)
        input = ""
    }
}

/// 术语表输入框（iOS 15+ 版本）。
///
/// 单独拎出来是因为 `@FocusState` / `.focused()` / `.submitLabel()` / `.onSubmit()`
/// 全都是 iOS 15 才有的 API，iOS 14 上根本编译不过。
/// iOS 14 走 `GlossarySection` 里那个普通 `TextField` 分支。
@available(iOS 15.0, *)
private struct GlossaryInputField: View {
    @Binding var text: String
    /// 每次自增就请求聚焦一次（0 表示还没请求过）。
    let focusRequest: Int
    let onSubmit: () -> Void

    @FocusState private var isFocused: Bool

    var body: some View {
        TextField("例如：张伟", text: $text)
            .font(.system(size: 15))
            .wtForeground(Theme.textPrimary)
            .textFieldStyle(.plain)
            .focused($isFocused)
            .submitLabel(.done)
            .onSubmit {
                onSubmit()
            }
            .task(id: focusRequest) {
                // focusRequest == 0 是初始状态，不是「用户请求聚焦」。
                if focusRequest > 0 {
                    isFocused = true
                }
            }
    }
}

/// 音视频文案提取页。
///
/// 版面对齐设计规格 3.7（HTML 稿 `design/html/06-audio-to-text.html`）：
/// - 模型状态卡片（已就绪 / 缺失待下载 / 下载出错三种状态）
/// - 术语表折叠区
/// - 已选文件卡片（**不显示路径**）
/// - 存储说明卡片（iOS 沙盒里没有「选择保存目录」这回事）
/// - 底部【开始提取】+【历史】
///
/// 结果**不写文件**：识别完成后先进内存草稿，用户在结果页点【保存】才落进本地表。
struct AudioToTextView: View {
    @EnvironmentObject var app: AppState
    @StateObject private var session = RecognitionSession()

    // 文件
    @State private var pickedURL: URL?
    @State private var duration: Double = 0
    @State private var showMediaPicker = false
    @State private var showDocumentPicker = false

    // 结果（内存草稿）
    @State private var draft: Transcript?
    @State private var showResult = false

    var body: some View {
        // `AppState` 是 @MainActor 隔离的：设置项在 body 里取一次传下去，
        // 别处不碰 `app`（body 本身是 MainActor 上下文）。
        let settings = app.settings

        ScrollView {
            VStack(spacing: 16) {
                modelCard

                GlossarySection()

                if pickedURL == nil {
                    emptyState
                } else {
                    fileCard
                }

                storageCard

                if session.extracting {
                    progressCard
                }

                if let errorMessage = session.errorMessage {
                    Text(errorMessage)
                        .font(.system(size: 13))
                        .wtForeground(Theme.danger)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .fixedSize(horizontal: false, vertical: true)
                }

                actionButtons(settings: settings)

                // iOS 14/15 的跳转入口（iOS 16+ 上是空视图）。
                WTPushLink(isPresented: $showResult) {
                    resultDestination(settings: settings)
                }
            }
            .padding(16)
            .padding(.bottom, 24)
        }
        .background(Theme.background)
        .navigationTitle("音视频文案提取")
        .navigationBarTitleDisplayMode(.inline)
        // iOS 16+ 的条件跳转；iOS 14/15 走上面那个 WTPushLink。
        .wtNavigationDestination(isPresented: $showResult) {
            resultDestination(settings: settings)
        }
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                NavigationLink {
                    SettingsView()
                } label: {
                    Text("更多")
                        .font(.system(size: 15))
                        .wtForeground(Theme.primary)
                }
                .accessibilityIdentifier("nav.more")
            }
        }
        .sheet(isPresented: $showMediaPicker) {
            MediaPicker { url in
                handlePicked(url)
            }
        }
        .sheet(isPresented: $showDocumentPicker) {
            DocumentPickerView(allowedTypes: [.movie, .audio, .data]) { url in
                handlePicked(url)
            }
        }
        .onAppear {
            Task { @MainActor in
                await loadDuration()
            }
        }
    }

    // MARK: - 模型状态卡片

    private var modelCard: some View {
        WTCard {
            VStack(alignment: .leading, spacing: 6) {
                if session.modelState == .ready {
                    readyModel
                } else if let message = session.modelState.failureMessage {
                    failedModel(message)
                } else {
                    missingModel
                }
            }
        }
    }

    /// 模型已就绪。
    private var readyModel: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
                Image(systemName: "checkmark.circle.fill")
                    .font(.system(size: 18))
                    .wtForeground(Color(red: 0x10 / 255, green: 0xB9 / 255, blue: 0x81 / 255))
                Text("本地识别模型已就绪")
                    .font(.system(size: 17, weight: .semibold))
                    .wtForeground(Theme.textPrimary)
            }
            Text("全程离线识别，文件不出本机。")
                .font(.system(size: 13))
                .wtForeground(Theme.textSecondary)
            Text("模型存放在 应用内 /models")
                .font(.system(size: 12))
                .wtForeground(Theme.textMuted)
        }
    }

    /// 模型缺失 / 正在下载：橙色提示 + 【下载模型】或字节级进度条。
    private var missingModel: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .top, spacing: 8) {
                Image(systemName: "exclamationmark.triangle.fill")
                    .font(.system(size: 18))
                    .wtForeground(Color(red: 0xF5 / 255, green: 0x9E / 255, blue: 0x0B / 255))
                Text("还没下载识别模型（约 231 MB，下载后即可离线识别）")
                    .font(.system(size: 15, weight: .semibold))
                    .wtForeground(Theme.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if session.modelState == .downloading {
                downloadProgressView
            } else {
                downloadButton
            }
        }
    }

    /// 模型下载失败。
    private func failedModel(_ message: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
                Image(systemName: "xmark.octagon.fill")
                    .font(.system(size: 18))
                    .wtForeground(Theme.danger)
                Text("模型下载失败")
                    .font(.system(size: 15, weight: .semibold))
                    .wtForeground(Theme.textPrimary)
            }
            Text(message)
                .font(.system(size: 13))
                .wtForeground(Theme.danger)
                .fixedSize(horizontal: false, vertical: true)
            downloadButton
        }
    }

    private var downloadButton: some View {
        Button {
            downloadModels()
        } label: {
            Text("下载模型")
                .font(.system(size: 15, weight: .semibold))
                .wtForeground(Theme.primary)
                .padding(.horizontal, 16)
                .frame(height: 40)
                .background(Theme.primarySoft)
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        }
        .buttonStyle(.plain)
        .padding(.top, 2)
        .accessibilityIdentifier("asr.downloadModel")
    }

    /// 字节级进度条（下载中禁用【开始提取】）。
    private var downloadProgressView: some View {
        VStack(alignment: .leading, spacing: 6) {
            ProgressView(value: session.downloadFraction)
                .wtTint(Theme.primary)
            HStack {
                Text(session.downloadLabel)
                    .font(.system(size: 12))
                    .wtForeground(Theme.textSecondary)
                    .lineLimit(1)
                Spacer()
                Text("\(Int(session.downloadFraction * 100))%")
                    .font(.system(size: 12))
                    .wtForeground(Theme.textSecondary)
            }
            Text("\(formatBytes(session.downloadDone)) / \(formatBytes(session.downloadTotal))")
                .font(.system(size: 12))
                .wtForeground(Theme.textMuted)
        }
        .padding(.top, 2)
    }

    // MARK: - 空状态

    private var emptyState: some View {
        PickEmptyStateView(
            supportedFormats: "支持 mp4 / mov / mkv / avi / mp3 / wav / m4a / flac",
            showsActionSheet: true,
            onPhotoLibrary: { showMediaPicker = true },
            onFileProvider: { showDocumentPicker = true }
        )
    }

    // MARK: - 已选文件

    private var fileCard: some View {
        WTCard {
            VStack(alignment: .leading, spacing: 6) {
                HStack(alignment: .top, spacing: 12) {
                    Text(pickedURL?.lastPathComponent ?? "")
                        .font(.system(size: 17, weight: .semibold))
                        .wtForeground(Theme.textPrimary)
                        .lineLimit(1)
                        .truncationMode(.middle)
                    Spacer(minLength: 8)
                    Button {
                        removeFile()
                    } label: {
                        Text("移除")
                            .font(.system(size: 14))
                            .wtForeground(Theme.textSecondary)
                            .fixedSize()
                    }
                    .buttonStyle(.plain)
                }
                // 不显示路径：iOS 上沙盒路径对用户没有意义（设计规格 v4 改动）。
                Text(duration > 0 ? "\(formatDuration(duration)) · \(estimateText(duration))" : "正在读取时长…")
                    .font(.system(size: 13))
                    .wtForeground(Theme.textSecondary)
            }
        }
    }

    // MARK: - 存储说明

    private var storageCard: some View {
        WTCard {
            HStack(alignment: .top, spacing: 10) {
                Image(systemName: "info")
                    .font(.system(size: 18))
                    .wtForeground(Theme.textSecondary)
                Text("识别结果会保存在本 App 的历史记录里，不需要选择保存目录。")
                    .font(.system(size: 13))
                    .wtForeground(Theme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    // MARK: - 识别进度

    private var progressCard: some View {
        WTCard {
            VStack(alignment: .leading, spacing: 8) {
                ProgressView(value: session.extractFraction)
                    .wtTint(Theme.primary)
                Text(session.extractDetail)
                    .font(.system(size: 13))
                    .wtForeground(Theme.textSecondary)
            }
        }
    }

    // MARK: - 底部按钮

    private func actionButtons(settings: AppSettings) -> some View {
        VStack(spacing: 12) {
            WTPrimaryButton(
                title: session.extracting ? "识别中…" : "开始提取",
                enabled: canStartExtraction
            ) {
                startExtraction(settings: settings)
            }

            NavigationLink {
                HistoryListView()
            } label: {
                Text("历史")
                    .font(.system(size: 17, weight: .medium))
                    .wtForeground(Theme.textPrimary)
                    .frame(maxWidth: .infinity)
                    .frame(height: Theme.buttonHeight)
                    .background(Theme.surface)
                    .clipShape(RoundedRectangle(cornerRadius: Theme.radius, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: Theme.radius, style: .continuous)
                            .stroke(Theme.border, lineWidth: 1)
                    )
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("asr.history")
        }
    }

    /// 没选文件、模型没就绪、正在下载模型、正在识别 —— 都不能开始。
    private var canStartExtraction: Bool {
        pickedURL != nil
            && session.modelState == .ready
            && !session.extracting
    }

    // MARK: - 逻辑

    private func handlePicked(_ url: URL) {
        pickedURL = url
        duration = 0
        session.errorMessage = nil
        // 时长异步补读一次（iOS 14 没有 .task(id:)）。
        Task { @MainActor in
            await loadDuration()
        }
    }

    private func removeFile() {
        pickedURL = nil
        duration = 0
        session.errorMessage = nil
    }

    /// 读媒体时长。换了文件自动重读（见 `handlePicked` 和 body 的 `.onAppear`）。
    ///
    /// `await asset.load(.duration)` 是 iOS 16 才有的异步 API，iOS 14/15 用同步的
    /// `asset.duration`（iOS 16 起标记 deprecated，但功能不变）。
    ///
    /// 标了 `@MainActor`：这个方法会写 `@State`，不能跑到主线程外面去。
    @MainActor
    private func loadDuration() async {
        guard let url = pickedURL else {
            duration = 0
            return
        }
        let asset = AVURLAsset(url: url)
        let seconds = asset.duration.seconds
        guard pickedURL == url else { return }
        duration = seconds.isFinite && seconds > 0 ? seconds : 0
    }

    private func downloadModels() {
        session.modelState = .downloading
        session.downloadFraction = 0
        session.downloadDone = 0
        session.downloadTotal = 0

        let state = session
        Task { @MainActor in
            do {
                try await ModelDownloader.downloadAll(
                    into: ModelPaths.modelsDirectory
                ) { done, total, label in
                    Task { @MainActor in
                        state.updateDownload(done: done, total: total, label: label)
                    }
                }
                if ModelPaths.isReady {
                    state.modelState = .ready
                } else {
                    state.modelState = .failed("模型文件不完整，请重新下载。")
                }
            } catch {
                state.modelState = .failed(error.localizedDescription)
            }
        }
    }

    private func startExtraction(settings: AppSettings) {
        guard let url = pickedURL else { return }
        guard let model = ModelPaths.senseVoiceModel,
              let tokens = ModelPaths.senseVoiceTokens,
              let vad = ModelPaths.vadModel else {
            session.errorMessage = "识别模型未就绪，请先下载模型。"
            return
        }

        session.extracting = true
        session.extractFraction = 0
        session.extractDetail = "准备中…"
        session.errorMessage = nil

        let sourceName = url.lastPathComponent
        let state = session

        Task { @MainActor in
            do {
                let pcm = try await AudioExtractor.extract16kMono(from: url)
                state.extractFraction = 0.05
                state.extractDetail = "切分语音段"

                let transcript = try await runPipeline(
                    pcm: pcm,
                    sourceName: sourceName,
                    settings: settings,
                    model: model,
                    tokens: tokens,
                    vad: vad
                ) { fraction, detail in
                    Task { @MainActor in
                        state.extractFraction = fraction
                        state.extractDetail = detail
                    }
                }

                state.extracting = false
                draft = transcript
                showResult = true
            } catch {
                state.extracting = false
                state.errorMessage = error.localizedDescription
            }
        }
    }

    /// 识别流水线放到后台线程跑：模型加载 + 逐段识别都是重活，
    /// 放主线程会卡住界面。
    private func runPipeline(
        pcm: PCM,
        sourceName: String,
        settings: AppSettings,
        model: URL,
        tokens: URL,
        vad: URL,
        onProgress: @escaping (Double, String) -> Void
    ) async throws -> Transcript {
        let input = PipelineInput(
            pcm: pcm,
            sourceName: sourceName,
            settings: settings,
            model: model,
            tokens: tokens,
            vad: vad
        )
        return try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Transcript, Error>) in
            DispatchQueue.global(qos: .userInitiated).async {
                do {
                    let recognizer = try SenseVoiceRecognizer(model: input.model, tokens: input.tokens)
                    let pipeline = TranscribePipeline(recognizer: recognizer, vadModel: input.vad)
                    let transcript = try pipeline.run(
                        pcm: input.pcm,
                        sourceName: input.sourceName,
                        settings: input.settings,
                        onProgress: onProgress
                    )
                    continuation.resume(returning: transcript)
                } catch {
                    continuation.resume(throwing: error)
                }
            }
        }
    }

    /// 后台线程用的输入包一层 `@unchecked Sendable`：
    /// 里面全是不可变的值，跨线程传是安全的。
    private struct PipelineInput: @unchecked Sendable {
        let pcm: PCM
        let sourceName: String
        let settings: AppSettings
        let model: URL
        let tokens: URL
        let vad: URL
    }

    /// 「重新识别」：退回本页重新跑一遍流水线。
    private func retryExtraction(settings: AppSettings) {
        // 只退栈，不清空草稿 —— 新结果出来前页面不会闪空。
        showResult = false
        startExtraction(settings: settings)
    }

    /// 结果页。
    /// iOS 16+ 走 `navigationDestination`，iOS 14/15 走 `WTPushLink`，两边共用这一份。
    @ViewBuilder
    private func resultDestination(settings: AppSettings) -> some View {
        if let draft {
            TranscriptResultView(transcript: draft, onRetry: { retryExtraction(settings: settings) })
        }
    }

    // MARK: - 文案

    /// 预计耗时：跟 Mac 版 `estimateMinutes` 一个算法 ——
    /// 1 小时音频按 2~5 分钟估算。
    private func estimateText(_ seconds: Double) -> String {
        guard seconds > 0 else { return "预计耗时 1~2 分钟" }
        let hours = seconds / 3600
        let lo = max(1, Int((hours * 2).rounded()))
        let hi = max(2, Int((hours * 5).rounded()))
        return "预计耗时 \(lo)~\(hi) 分钟"
    }

    /// 28:04 / 1:02:03
    private func formatDuration(_ seconds: Double) -> String {
        guard seconds > 0 else { return "--:--" }
        let total = Int(seconds.rounded())
        let h = total / 3600
        let m = (total % 3600) / 60
        let s = total % 60
        if h > 0 {
            return String(format: "%d:%02d:%02d", h, m, s)
        }
        return String(format: "%d:%02d", m, s)
    }

    /// 1024 → "1.0 KB"（跟 PDF 页显示文件大小用同一个格式化）
    private func formatBytes(_ bytes: Int64) -> String {
        PDFService.formatSize(Int(bytes))
    }
}
