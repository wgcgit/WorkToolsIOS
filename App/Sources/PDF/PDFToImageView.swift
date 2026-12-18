import PDFKit
import SwiftUI
import UniformTypeIdentifiers

/// PDF 转图片 PDF：每一页渲染成图片，再合成一个新的 PDF。
///
/// 流程：空状态（选文件）→ 预览 → 处理 → 结果（分享 / 导出）。
/// 版面对齐设计规格 3.4（HTML 稿 `03-pdf-to-image.html`）。
struct PDFToImageView: View {
    @State private var pickedURL: URL?
    @State private var pageCount = 1
    @State private var previewImage: UIImage?
    @State private var showPicker = false
    @State private var showShare = false
    @State private var isProcessing = false
    @State private var message: String?
    @State private var resultURL: URL?

    var body: some View {
        ScrollView {
            VStack(spacing: 20) {
                if pickedURL == nil {
                    emptyState
                } else {
                    previewCard

                    WTPrimaryButton(
                        title: isProcessing ? "转换中…" : "开始转换",
                        enabled: !isProcessing
                    ) {
                        convert()
                    }

                    noteRow("每一页都会转成图片，文件大小可能变大。")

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
        .navigationTitle("PDF 转图片 PDF")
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

    // MARK: - 预览

    private var previewCard: some View {
        WTCard {
            VStack(spacing: 12) {
                if let previewImage {
                    Image(uiImage: previewImage)
                        .resizable()
                        .scaledToFit()
                        .frame(width: 240)
                        .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 4, style: .continuous)
                                .stroke(Theme.border, lineWidth: 1)
                        )
                        .shadow(color: Color.black.opacity(0.08), radius: 4, x: 0, y: 2)
                } else {
                    RoundedRectangle(cornerRadius: 4, style: .continuous)
                        .fill(Theme.surface)
                        .frame(width: 240, height: 340)
                        .overlay(
                            RoundedRectangle(cornerRadius: 4, style: .continuous)
                                .stroke(Theme.border, lineWidth: 1)
                        )
                }

                Text("第 1 页 · 共 \(pageCount) 页")
                    .font(.system(size: 12))
                    .foregroundStyle(Theme.textMuted)
            }
            .frame(maxWidth: .infinity)
        }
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
                Text("共 \(pageCount) 页 · \(PDFService.formatSize(PDFService.fileSize(at: url)))")
                    .font(.system(size: 13))
                    .foregroundStyle(Theme.textSecondary)
                WTSecondaryButton(title: "分享 / 导出") {
                    showShare = true
                }
            }
        }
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
        guard let doc = try? PDFService.load(url) else {
            message = "打不开这个 PDF 文件"
            return
        }
        pageCount = doc.pageCount
        if let first = doc.page(at: 0) {
            previewImage = PDFService.renderImage(page: first, scale: 1)
        }
    }

    private func convert() {
        guard let url = pickedURL else { return }
        isProcessing = true
        message = nil

        Task { @MainActor in
            let output = await Task.detached(priority: .userInitiated) { () -> Output in
                do {
                    let dir = try PDFService.exportsDirectory()
                    let name = "\(url.deletingPathExtension().lastPathComponent)-图片版.pdf"
                    let out = dir.appendingPathComponent(name)
                    let result = try PDFService.toImagePDF(pdfURL: url, outputURL: out)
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

    /// 后台线程回主线程用的轻量结果。
    private struct Output: Sendable {
        let url: URL?
        let error: String?
    }
}
