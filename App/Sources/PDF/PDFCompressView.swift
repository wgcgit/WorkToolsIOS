import PDFKit
import SwiftUI
import UniformTypeIdentifiers

/// PDF 压缩：按目标体积把 PDF 重新压成图片版 PDF。
///
/// 流程：空状态（选文件）→ 原文件信息 + 目标大小 → 处理 → 结果（分享 / 导出）。
/// 版面对齐设计规格 3.5（HTML 稿 `04-pdf-compress.html`）。
struct PDFCompressView: View {
    /// 目标大小默认值：5 MB（KB）
    private let defaultTargetKB = 5120
    private let minTargetKB = 64
    private let maxTargetKB = 20480
    private let stepKB = 128

    @State private var pickedURL: URL?
    @State private var pageCount = 1
    @State private var originalSize = 0
    @State private var targetKB: Int = 5120
    @State private var showPicker = false
    @State private var showShare = false
    @State private var isProcessing = false
    @State private var message: String?
    @State private var resultURL: URL?
    @State private var resultSize = 0

    var body: some View {
        ScrollView {
            VStack(spacing: 20) {
                if pickedURL == nil {
                    emptyState
                } else {
                    sourceSection
                    targetSection
                    noteRow("压缩会在本机完成，可能需要几秒到几十秒。")

                    WTPrimaryButton(
                        title: isProcessing ? "压缩中…" : "开始压缩",
                        enabled: !isProcessing
                    ) {
                        compress()
                    }

                    if let resultURL {
                        resultCard(resultURL)
                    }
                    if let message {
                        Text(message)
                            .font(.system(size: 13))
                            .foregroundStyle(Theme.textSecondary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
            }
            .padding(16)
        }
        .background(Theme.background)
        .navigationTitle("PDF 压缩")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                NavigationLink {
                    SettingsView()
                } label: {
                    Text("更多")
                        .font(.system(size: 15))
                        .foregroundStyle(Theme.primary)
                }
                .accessibilityIdentifier("nav.more")
            }
        }
        .sheet(isPresented: $showPicker) {
            DocumentPickerView(allowedTypes: [.pdf]) { url in
                handlePicked(url)
            }
        }
        .sheet(isPresented: $showShare) {
            if let resultURL {
                PDFShareSheet(urls: [resultURL])
            }
        }
    }

    // MARK: - 空状态

    private var emptyState: some View {
        VStack(spacing: 12) {
            PickEmptyStateView(supportedFormats: "支持 PDF 格式", showsActionSheet: false) {
                showPicker = true
            }
            Text("可以从「文件」App 中选择 PDF 文档")
                .font(.system(size: 12))
                .foregroundStyle(Theme.textMuted)
                .multilineTextAlignment(.center)
        }
    }

    // MARK: - 原文件信息

    private var sourceSection: some View {
        VStack(alignment: .leading, spacing: 6) {
            sectionTitle("原文件信息")
            WTCard {
                VStack(spacing: 0) {
                    infoRow(title: "文件名", value: pickedURL?.lastPathComponent ?? "")
                    Divider()
                    infoRow(title: "页数", value: "\(pageCount)")
                    Divider()
                    infoRow(title: "原大小", value: PDFService.formatSize(originalSize))
                }
            }
        }
    }

    // MARK: - 目标大小

    private var targetSection: some View {
        WTCard {
            HStack {
                Text("目标文件大小 (KB)")
                    .font(.system(size: 15))
                    .foregroundStyle(Theme.textPrimary)
                Spacer()
                TextField("\(defaultTargetKB)", value: $targetKB, format: .number)
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(Theme.textPrimary)
                    .multilineTextAlignment(.trailing)
                    .keyboardType(.numberPad)
                    .frame(width: 72)
                stepper
            }
            .frame(height: 44)
        }
    }

    private var stepper: some View {
        VStack(spacing: 0) {
            Button {
                targetKB = min(maxTargetKB, targetKB + stepKB)
            } label: {
                Image(systemName: "chevron.up")
                    .font(.system(size: 11, weight: .semibold))
                    .frame(width: 24, height: 14)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .foregroundStyle(Theme.textSecondary)

            Divider()

            Button {
                targetKB = max(minTargetKB, targetKB - stepKB)
            } label: {
                Image(systemName: "chevron.down")
                    .font(.system(size: 11, weight: .semibold))
                    .frame(width: 24, height: 14)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .foregroundStyle(Theme.textSecondary)
        }
        .background(Color(red: 0xF8 / 255, green: 0xFA / 255, blue: 0xFC / 255))
        .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 6, style: .continuous)
                .stroke(Theme.border, lineWidth: 1)
        )
    }

    // MARK: - 结果

    private func resultCard(_ url: URL) -> some View {
        WTCard {
            VStack(alignment: .leading, spacing: 10) {
                Text("已生成")
                    .font(.system(size: 13))
                    .foregroundStyle(Theme.textSecondary)
                Text(url.lastPathComponent)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(Theme.textPrimary)
                HStack {
                    Text("原大小")
                        .font(.system(size: 13))
                        .foregroundStyle(Theme.textSecondary)
                    Spacer()
                    Text(PDFService.formatSize(originalSize))
                        .font(.system(size: 15))
                        .foregroundStyle(Theme.textPrimary)
                }
                HStack {
                    Text("压缩后")
                        .font(.system(size: 13))
                        .foregroundStyle(Theme.textSecondary)
                    Spacer()
                    Text(PDFService.formatSize(resultSize))
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(Theme.primary)
                }
                WTSecondaryButton(title: "分享 / 导出") {
                    showShare = true
                }
            }
        }
    }

    // MARK: - 小组件

    private func sectionTitle(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 13))
            .foregroundStyle(Theme.textSecondary)
            .padding(.horizontal, 4)
    }

    private func infoRow(title: String, value: String) -> some View {
        HStack {
            Text(title)
                .font(.system(size: 15))
                .foregroundStyle(Theme.textSecondary)
            Spacer()
            Text(value)
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(Theme.textPrimary)
                .lineLimit(1)
                .truncationMode(.middle)
        }
        .frame(height: 44)
    }

    private func noteRow(_ text: String) -> some View {
        HStack(alignment: .top, spacing: 6) {
            Image(systemName: "info.circle")
                .font(.system(size: 15))
                .foregroundStyle(Theme.textMuted)
            Text(text)
                .font(.system(size: 12))
                .foregroundStyle(Theme.textMuted)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, 4)
    }

    // MARK: - 逻辑

    private func handlePicked(_ url: URL) {
        pickedURL = url
        message = nil
        resultURL = nil
        resultSize = 0
        guard let doc = try? PDFService.load(url) else {
            message = "打不开这个 PDF 文件"
            return
        }
        pageCount = doc.pageCount
        originalSize = PDFService.fileSize(at: url)
        targetKB = defaultTargetKB
    }

    private func compress() {
        guard let url = pickedURL else { return }
        isProcessing = true
        message = nil
        let target = max(minTargetKB, targetKB) * 1024

        Task { @MainActor in
            let output = await Task.detached(priority: .userInitiated) { () -> Output in
                do {
                    let dir = try PDFService.exportsDirectory()
                    let name = "\(url.deletingPathExtension().lastPathComponent)-压缩.pdf"
                    let out = dir.appendingPathComponent(name)
                    let result = try PDFService.compress(pdfURL: url, targetBytes: target, outputURL: out)
                    return Output(url: result, size: PDFService.fileSize(at: result), error: nil)
                } catch {
                    return Output(url: nil, size: 0, error: error.localizedDescription)
                }
            }.value

            isProcessing = false
            if let result = output.url {
                resultURL = result
                resultSize = output.size
                message = "已生成：\(result.lastPathComponent)"
            } else {
                message = output.error ?? "压缩失败"
            }
        }
    }

    /// 后台线程回主线程用的轻量结果。
    private struct Output: Sendable {
        let url: URL?
        let size: Int
        let error: String?
    }
}
