import AVFoundation
import SwiftUI
import UniformTypeIdentifiers
import WorkToolsCore

/// 视频转音频。
///
/// 流程：空状态（选视频/音频）→ 音质选择 → 转换 → 导出到「文件」App。
/// 版面对齐设计规格 3.6（HTML 稿 `05-video-to-audio.html`）。
struct VideoToAudioView: View {
    @EnvironmentObject var app: AppState

    // 文件
    @State private var pickedURL: URL?
    @State private var duration: Double = 0
    @State private var fileSize: Int = 0

    // 音质：默认跟随设置页；用户在这里手动选过就以这里的为准。
    @State private var qualityOverride: AudioQuality?

    // 状态
    @State private var showMediaPicker = false
    @State private var showDocumentPicker = false
    @State private var showExporter = false
    @State private var isProcessing = false
    @State private var message: String?
    @State private var resultURL: URL?

    var body: some View {
        // 音质在 body 里解析一次：`app.settings` 是 @MainActor 隔离的，
        // 在 body 之外读它编译期会报错。body 本身是 MainActor 上下文。
        let currentQuality = qualityOverride ?? app.settings.quality

        ScrollView {
            VStack(spacing: 20) {
                if pickedURL == nil {
                    emptyState
                } else {
                    fileSection
                    qualitySection(currentQuality)
                    outputSection(currentQuality)

                    VStack(spacing: 12) {
                        WTPrimaryButton(
                            title: isProcessing ? "转换中…" : "开始转换",
                            enabled: !isProcessing
                        ) {
                            convert(quality: currentQuality)
                        }

                        WTSecondaryButton(title: "导出到文件") {
                            export()
                        }
                    }

                    if let resultURL {
                        resultCard(resultURL)
                    }
                    if let message {
                        Text(message)
                            .font(.system(size: 13))
                            .wtForeground(Theme.textSecondary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
            }
            .padding(16)
        }
        .background(Theme.background)
        .navigationTitle("视频转音频")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            Task { @MainActor in
                await loadDuration()
            }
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
            // `.data` 兜底：mkv / avi 这类 UTType.movie 不认的容器格式也能选到。
            DocumentPickerView(allowedTypes: [.movie, .audio, .data]) { url in
                handlePicked(url)
            }
        }
        .sheet(isPresented: $showExporter) {
            if let resultURL {
                // 复用 Transcript 里的 ShareSheet 包装（UIActivityViewController），
                // 面板里既有「存储到文件」也能分享给别的 App。
                ShareSheet(items: [resultURL])
            }
        }
    }

    // MARK: - 空状态

    private var emptyState: some View {
        VStack(spacing: 12) {
            PickEmptyStateView(
                supportedFormats: "支持 mp4 / mov / mkv / avi / mp3 / wav / m4a / flac",
                showsActionSheet: true,
                onPhotoLibrary: { showMediaPicker = true },
                onFileProvider: { showDocumentPicker = true }
            )
        }
    }

    // MARK: - 已选文件

    private var fileSection: some View {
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
                Text("\(formatDuration(duration)) · \(PDFService.formatSize(fileSize))")
                    .font(.system(size: 13))
                    .wtForeground(Theme.textSecondary)
            }
        }
    }

    // MARK: - 音质

    private func qualitySection(_ current: AudioQuality) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("音质")
                .font(.system(size: 13))
                .wtForeground(Theme.textSecondary)
                .padding(.horizontal, 4)

            HStack(spacing: 12) {
                ForEach(AudioQuality.allCases) { item in
                    qualityCard(item, selected: current == item)
                }
            }
        }
    }

    private func qualityCard(_ item: AudioQuality, selected: Bool) -> some View {
        let lines = detailLines(item)
        return Button {
            qualityOverride = item
        } label: {
            VStack(alignment: .leading, spacing: 4) {
                HStack(alignment: .top, spacing: 4) {
                    Text(item.displayName)
                        .font(.system(size: 15, weight: .semibold))
                        .wtForeground(Theme.textPrimary)
                    Spacer(minLength: 0)
                    if selected {
                        Image(systemName: "checkmark.circle.fill")
                            .font(.system(size: 14))
                            .wtForeground(Theme.primary)
                    }
                }
                Text(lines.0)
                    .font(.system(size: 12))
                    .wtForeground(Theme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                Text(lines.1)
                    .font(.system(size: 12))
                    .wtForeground(Theme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(14)
            .background(selected ? Theme.primarySoft : Theme.surface)
            .clipShape(RoundedRectangle(cornerRadius: Theme.radius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: Theme.radius, style: .continuous)
                    .stroke(selected ? Theme.primary : Theme.border, lineWidth: selected ? 2 : 1)
            )
        }
        .buttonStyle(.plain)
    }

    /// `AudioQuality.detail` 是「16 kHz · 单声道 · 64 kbps」一整串，
    /// 设计稿里是断成两行的。
    private func detailLines(_ item: AudioQuality) -> (String, String) {
        let parts = item.detail.components(separatedBy: " · ")
        guard parts.count >= 3 else { return (item.detail, "") }
        return ("\(parts[0]) · \(parts[1])", parts[2])
    }

    // MARK: - 输出信息

    private func outputSection(_ current: AudioQuality) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            WTCard {
                VStack(spacing: 0) {
                    HStack {
                        Text("预计输出体积")
                            .font(.system(size: 15))
                            .wtForeground(Theme.textPrimary)
                        Spacer()
                        Text(estimatedSizeText(current))
                            .font(.system(size: 15))
                            .wtForeground(Theme.textSecondary)
                    }
                    .frame(height: 44)

                    Divider()

                    HStack {
                        Text("输出位置")
                            .font(.system(size: 15))
                            .wtForeground(Theme.textPrimary)
                        Spacer()
                        Text("应用内文件")
                            .font(.system(size: 15))
                            .wtForeground(Theme.textSecondary)
                    }
                    .frame(height: 44)
                }
            }

            Text("转换完成后可以导出到「文件」App 或分享给其他 App。")
                .font(.system(size: 12))
                .wtForeground(Theme.textMuted)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, 4)
        }
    }

    // MARK: - 结果

    private func resultCard(_ url: URL) -> some View {
        WTCard {
            VStack(alignment: .leading, spacing: 10) {
                Text("已生成")
                    .font(.system(size: 13))
                    .wtForeground(Theme.textSecondary)
                Text(url.lastPathComponent)
                    .font(.system(size: 15, weight: .semibold))
                    .wtForeground(Theme.textPrimary)
                Text("大小：\(PDFService.formatSize(PDFService.fileSize(at: url)))")
                    .font(.system(size: 13))
                    .wtForeground(Theme.textSecondary)
            }
        }
    }

    // MARK: - 逻辑

    private func handlePicked(_ url: URL) {
        pickedURL = url
        message = nil
        resultURL = nil
        duration = 0
        fileSize = PDFService.fileSize(at: url)
        // 时长异步补读一次（iOS 14 没有 .task(id:)）。
        Task { @MainActor in
            await loadDuration()
        }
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

    private func removeFile() {
        pickedURL = nil
        duration = 0
        fileSize = 0
        resultURL = nil
        message = nil
    }

    private func convert(quality: AudioQuality) {
        guard let url = pickedURL else { return }
        isProcessing = true
        message = nil
        let selectedQuality = quality

        Task { @MainActor in
            let output = await Task.detached(priority: .userInitiated) { () -> Output in
                do {
                    // 输出目录：Documents/转换结果/（设计规格 4.3）。
                    let dir = try VideoToAudioConverter.exportsDirectory()
                    // 重名不覆盖：先算好唯一文件名，再交给 converter。
                    let stem = "\(url.deletingPathExtension().lastPathComponent)-音频"
                    let out = try VideoToAudioConverter.uniqueOutputURL(in: dir, stem: stem, ext: ".m4a")
                    let result = try VideoToAudioConverter.convert(
                        videoURL: url,
                        quality: selectedQuality,
                        outputURL: out
                    )
                    return Output(url: result, error: nil)
                } catch {
                    return Output(url: nil, error: error.localizedDescription)
                }
            }.value

            isProcessing = false
            if let result = output.url {
                resultURL = result
                message = "已生成：\(result.lastPathComponent)"
            } else {
                message = output.error ?? "转换失败"
            }
        }
    }

    private func export() {
        guard resultURL != nil else {
            message = "请先完成音频转换"
            return
        }
        showExporter = true
    }

    // MARK: - 文案

    /// 预计输出体积：码率 × 时长。
    private func estimatedSizeText(_ current: AudioQuality) -> String {
        let bytes = VideoToAudioConverter.estimatedSizeBytes(duration: duration, quality: current)
        guard bytes > 0 else { return "—" }
        return "约 \(PDFService.formatSize(bytes))"
    }

    /// 42:18 / 1:02:03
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

    /// 后台线程回主线程用的轻量结果。
    private struct Output: Sendable {
        let url: URL?
        let error: String?
    }
}
