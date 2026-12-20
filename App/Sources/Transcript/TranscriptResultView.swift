import SwiftUI
import WorkToolsCore

/// 文案提取结果页。
///
/// 布局对齐设计稿 `design/html/07-transcript-result.html`：
/// - 卡片 1：绿色对勾 + 「提取完成」+ 副标题 + 并排的【保存】【分享】
/// - 卡片 2：预览提示 + 文稿正文（疑似错词高亮可替换）+ 并排的【保存修改】【重新识别】+ 全宽【历史】
struct TranscriptResultView: View {
    @EnvironmentObject var app: AppState

    @State private var transcript: Transcript
    @State private var saved = false
    @State private var dirty = false
    @State private var showShare = false
    @State private var showHistory = false

    /// 「重新识别」回调。识别流水线（Task C4）接上以后传进来；
    /// 没传时按钮置灰。
    private let onRetry: (() -> Void)?

    init(transcript: Transcript, onRetry: (() -> Void)? = nil) {
        _transcript = State(initialValue: transcript)
        self.onRetry = onRetry
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 12) {
                successCard
                transcriptCard

                // 跳历史页。
                // `navigationDestination(isPresented:)` 是 iOS 16 才有的 API，
                // 这里用 iOS 14 时代的隐藏 `NavigationLink(isActive:)` 写法，iOS 16+ 照样能跳。
                NavigationLink(isActive: $showHistory) {
                    HistoryListView()
                }
                .hidden()
            }
            .padding(16)
        }
        .background(Theme.background)
        .navigationTitle("音视频文案提取")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $showShare) {
            ShareSheet(items: [transcript.text])
        }
    }

    // MARK: - 卡片 1：提取完成

    private var successCard: some View {
        WTCard {
            VStack(spacing: 0) {
                ZStack {
                    Circle()
                        .fill(Color(red: 0xD1 / 255, green: 0xFA / 255, blue: 0xE5 / 255))
                        .frame(width: 56, height: 56)
                    Image(systemName: "checkmark")
                        .font(.system(size: 30, weight: .medium))
                        .wtForeground(Color(red: 0x10 / 255, green: 0xB9 / 255, blue: 0x81 / 255))
                }
                .padding(.bottom, 12)

                Text("提取完成")
                    .font(.system(size: 17, weight: .bold))
                    .wtForeground(Theme.textPrimary)
                    .padding(.bottom, 6)

                Text("已生成文稿草稿，保存后可随时在历史里查看")
                    .font(.system(size: 13))
                    .wtForeground(Theme.textSecondary)
                    .multilineTextAlignment(.center)
                    .padding(.bottom, 16)

                HStack(spacing: 12) {
                    compactPrimary(title: saved ? "已保存" : "保存", enabled: !saved) {
                        app.save(transcript)
                        saved = true
                        dirty = false
                    }
                    compactSecondary(title: "分享") { showShare = true }
                }
            }
            .frame(maxWidth: .infinity)
        }
    }

    // MARK: - 卡片 2：文稿预览

    private var transcriptCard: some View {
        WTCard {
            VStack(alignment: .leading, spacing: 12) {
                Text("文稿预览：点一下高亮的词可以替换成术语表里的写法。")
                    .font(.system(size: 12))
                    .wtForeground(Theme.textMuted)

                HighlightedTextView(text: transcript.text, issues: transcript.issues) { issue, newText in
                    applyReplacement(issue, with: newText)
                }

                HStack(spacing: 12) {
                    compactPrimary(title: "保存修改", enabled: dirty) {
                        app.save(transcript)
                        saved = true
                        dirty = false
                    }
                    compactSecondary(title: "重新识别", enabled: onRetry != nil) { onRetry?() }
                }

                HStack(spacing: 6) {
                    Image(systemName: "clock")
                        .font(.system(size: 15, weight: .medium))
                        .wtForeground(Theme.textPrimary)
                    Text("历史")
                        .font(.system(size: 15, weight: .medium))
                        .wtForeground(Theme.textPrimary)
                }
                .frame(maxWidth: .infinity)
                .frame(height: 44)
                .background(Theme.surface)
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .stroke(Theme.border, lineWidth: 1)
                )
                .buttonStyle(.plain)
                .contentShape(Rectangle())
                .onTapGesture { showHistory = true }
            }
        }
    }

    // MARK: - 并排按钮（设计稿里高 44pt、圆角 10pt）

    private func compactPrimary(title: String, enabled: Bool = true, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 15, weight: .medium))
                .wtForeground(.white)
                .frame(maxWidth: .infinity)
                .frame(height: 44)
                .background(enabled ? Theme.primary : Theme.textMuted)
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
    }

    private func compactSecondary(title: String, enabled: Bool = true, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 15, weight: .medium))
                .wtForeground(enabled ? Theme.textPrimary : Theme.textMuted)
                .frame(maxWidth: .infinity)
                .frame(height: 44)
                .background(Theme.surface)
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .stroke(Theme.border, lineWidth: 1)
                )
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
    }

    /// 把 issue.start..<issue.end 这段文字换成 newText，并清掉对应 issue。
    private func applyReplacement(_ issue: TermIssue, with newText: String) {
        let chars = Array(transcript.text)
        guard issue.start >= 0, issue.end <= chars.count, issue.start < issue.end else { return }
        let next = String(chars[0..<issue.start]) + newText + String(chars[issue.end...])
        transcript.text = next
        transcript.issues.removeAll { $0.start == issue.start }
        // 后面的 issue 起点要跟着位移
        let delta = newText.count - (issue.end - issue.start)
        transcript.issues = transcript.issues.map { i in
            var c = i
            if c.start > issue.start { c.start += delta; c.end += delta }
            return c
        }
        dirty = true
    }
}
