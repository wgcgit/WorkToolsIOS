import PDFKit
import SwiftUI
import UniformTypeIdentifiers

/// PDF 加水印。
///
/// 流程：空状态（选文件）→ 参数面板 → 处理 → 结果（分享 / 导出）。
/// 面板结构对齐设计规格 3.3（HTML 稿 `02-pdf-watermark.html`）。
struct PDFWatermarkView: View {
    // 文件
    @State private var pickedURL: URL?
    @State private var pageCount = 1
    @State private var pageSize: CGSize = CGSize(width: 595, height: 842)
    @State private var previewImage: UIImage?

    // 水印参数
    @State private var text = "仅供内部参考"
    @State private var fontName = "黑体"
    @State private var fontSize: CGFloat = 100
    @State private var color: PDFService.WatermarkColor = .blue
    @State private var opacity = 0.6
    @State private var rotation = -45.0
    @State private var layout: PDFService.WatermarkLayout = .multiple
    @State private var spacingX: Double = 200
    @State private var spacingY: Double = 200

    // 页面范围
    @State private var startPage = 1
    @State private var endPage = 1

    // 状态
    @State private var showPicker = false
    @State private var showShare = false
    @State private var showFontDialog = false
    @State private var showSizeDialog = false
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
                    contentSection
                    layoutSection
                    pageRangeSection

                    WTPrimaryButton(
                        title: isProcessing ? "处理中…" : "确认添加水印",
                        enabled: !isProcessing
                    ) {
                        apply()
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
        .navigationTitle("PDF 加水印")
        .navigationBarTitleDisplayMode(.inline)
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
        .wtConfirmationDialog(
            "字体",
            isPresented: $showFontDialog,
            actions: PDFService.fontChoices.map { name in
                WTDialogAction.normal(name) { fontName = name }
            } + [WTDialogAction.cancel("取消")]
        )
        .wtConfirmationDialog(
            "字号",
            isPresented: $showSizeDialog,
            actions: PDFService.fontSizes.map { size in
                WTDialogAction.normal("\(Int(size))号") { fontSize = CGFloat(size) }
            } + [WTDialogAction.cancel("取消")]
        )
    }

    // MARK: - 空状态

    private var emptyState: some View {
        VStack(spacing: 12) {
            PickEmptyStateView(supportedFormats: "支持 PDF 格式", showsActionSheet: false) {
                showPicker = true
            }
            Text("可以从「文件」App 中选择 PDF 文档")
                .font(.system(size: 12))
                .wtForeground(Theme.textMuted)
                .multilineTextAlignment(.center)
        }
    }

    // MARK: - 预览

    private var previewCard: some View {
        WTCard {
            VStack(spacing: 12) {
                ZStack {
                    if let previewImage {
                        Image(uiImage: previewImage)
                            .resizable()
                            .scaledToFit()
                            .frame(width: 180)
                            .overlay(previewWatermark)
                            .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 4, style: .continuous)
                                    .stroke(Theme.border, lineWidth: 1)
                            )
                            .shadow(color: Color.black.opacity(0.08), radius: 2, x: 0, y: 1)
                    } else {
                        RoundedRectangle(cornerRadius: 4, style: .continuous)
                            .fill(Theme.surface)
                            .frame(width: 180, height: 254)
                            .overlay(
                                RoundedRectangle(cornerRadius: 4, style: .continuous)
                                    .stroke(Theme.border, lineWidth: 1)
                            )
                    }
                }
                .frame(height: 254)

                Text("第 1 页预览")
                    .font(.system(size: 13))
                    .wtForeground(Theme.textSecondary)
            }
            .frame(maxWidth: .infinity)
        }
    }

    /// 预览上的水印层：和最终 PDF 用同一套落点算法，所见即所得。
    private var previewWatermark: some View {
        GeometryReader { geometry in
            let scale = geometry.size.width / max(pageSize.width, 1)
            ForEach(Array(previewPositions(in: geometry.size).enumerated()), id: \.offset) { _, point in
                Text(text)
                    .font(.system(size: max(6, fontSize * scale)))
                    .wtForeground(Color(wtUIColor: color.uiColor).opacity(opacity))
                    .position(point)
                    .rotationEffect(.degrees(-rotation))
            }
        }
    }

    private func previewPositions(in size: CGSize) -> [CGPoint] {
        let scale = size.width / max(pageSize.width, 1)
        let positions = PDFService.watermarkPositions(
            text: text,
            options: currentOptions,
            pageSize: pageSize
        )
        return positions.map { point in
            CGPoint(x: point.x * scale, y: (pageSize.height - point.y) * scale)
        }
    }

    // MARK: - 水印内容

    private var contentSection: some View {
        VStack(alignment: .leading, spacing: 6) {
            sectionTitle("水印内容")
            WTCard {
                VStack(spacing: 0) {
                    HStack(spacing: 8) {
                        // 最多 20 字，超了当场截断。
                        // 用自定义 Binding 实现，而不是 `.onChange(of:perform:)`：
                        // 后者在 iOS 17 已被标记 deprecated。
                        TextField("输入水印文字", text: Binding(
                            get: { text },
                            set: { newValue in
                                text = newValue.count > 20 ? String(newValue.prefix(20)) : newValue
                            }
                        ))
                            .font(.system(size: 15))
                            .wtForeground(Theme.textPrimary)
                        Text("最多20字")
                            .font(.system(size: 13))
                            .wtForeground(Theme.textMuted)
                            .fixedSize()
                    }
                    .frame(height: 44)

                    Divider()

                    row("字体") {
                        chevronValue(fontName)
                    }
                    .contentShape(Rectangle())
                    .onTapGesture { showFontDialog = true }

                    Divider()

                    row("字号") {
                        chevronValue("\(Int(fontSize))号")
                    }
                    .contentShape(Rectangle())
                    .onTapGesture { showSizeDialog = true }

                    Divider()

                    row("颜色") {
                        colorSwatches
                    }
                }
            }
        }
    }

    private var colorSwatches: some View {
        HStack(spacing: 10) {
            ForEach(PDFService.WatermarkColor.allCases) { item in
                Circle()
                    .fill(Color(wtUIColor: item.uiColor))
                    .frame(width: 24, height: 24)
                    .overlay(
                        Circle()
                            .strokeBorder(item == color ? Theme.primary : Theme.border, lineWidth: item == color ? 2 : 1)
                            .padding(item == color ? -3 : 0)
                    )
                    .contentShape(Circle())
                    .onTapGesture { color = item }
            }
        }
    }

    // MARK: - 排列

    private var layoutSection: some View {
        VStack(alignment: .leading, spacing: 6) {
            sectionTitle("排列")
            WTCard {
                VStack(spacing: 0) {
                    HStack(spacing: 12) {
                        Text("透明度")
                            .font(.system(size: 15))
                            .wtForeground(Theme.textPrimary)
                        Spacer()
                        Text("\(Int(opacity * 100))%")
                            .font(.system(size: 14))
                            .wtForeground(Theme.textSecondary)
                            .frame(width: 44, alignment: .trailing)
                        Slider(value: $opacity, in: 0.1...1, step: 0.05)
                            .frame(maxWidth: 170)
                    }
                    .frame(height: 44)

                    Divider()

                    row("旋转角度") {
                        segmented(
                            PDFService.rotationChoices,
                            selection: $rotation,
                            label: { "\(Int($0))°" }
                        )
                    }

                    Divider()

                    row("排列方式") {
                        segmented(
                            PDFService.WatermarkLayout.allCases,
                            selection: $layout,
                            label: { $0.label }
                        )
                    }

                    Divider()

                    spacingRow(title: "横向间距", value: $spacingX)

                    Divider()

                    spacingRow(title: "纵向间距", value: $spacingY)
                }
            }
        }
    }

    private func spacingRow(title: String, value: Binding<Double>) -> some View {
        HStack {
            Text(title)
                .font(.system(size: 15))
                .wtForeground(Theme.textPrimary)
            Spacer()
            WTDoubleField(title: "200", value: value)
                .font(.system(size: 15))
                .wtForeground(Theme.textSecondary)
                .multilineTextAlignment(.trailing)
                .keyboardType(.numberPad)
                .frame(width: 64)
            Text("pt")
                .font(.system(size: 15))
                .wtForeground(Theme.textSecondary)
        }
        .frame(height: 44)
    }

    // MARK: - 页面范围

    private var pageRangeSection: some View {
        VStack(alignment: .leading, spacing: 6) {
            sectionTitle("页面范围")
            WTCard {
                VStack(spacing: 0) {
                    HStack {
                        Text("起始页")
                            .font(.system(size: 15))
                            .wtForeground(Theme.textPrimary)
                        Spacer()
                        WTIntField(title: "1", value: $startPage)
                            .font(.system(size: 15))
                            .wtForeground(Theme.textSecondary)
                            .multilineTextAlignment(.trailing)
                            .keyboardType(.numberPad)
                            .frame(width: 64)
                    }
                    .frame(height: 44)

                    Divider()

                    HStack {
                        Text("结束页")
                            .font(.system(size: 15))
                            .wtForeground(Theme.textPrimary)
                        Spacer()
                        WTIntField(title: "\(pageCount)", value: $endPage)
                            .font(.system(size: 15))
                            .wtForeground(Theme.textSecondary)
                            .multilineTextAlignment(.trailing)
                            .keyboardType(.numberPad)
                            .frame(width: 64)
                    }
                    .frame(height: 44)
                }
            }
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
            .wtForeground(Theme.textSecondary)
            .padding(.horizontal, 4)
    }

    private func row<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        HStack {
            Text(title)
                .font(.system(size: 15))
                .wtForeground(Theme.textPrimary)
            Spacer()
            content()
        }
        .frame(height: 44)
    }

    private func chevronValue(_ text: String) -> some View {
        HStack(spacing: 4) {
            Text(text)
                .font(.system(size: 15))
                .wtForeground(Theme.textSecondary)
            Image(systemName: "chevron.right")
                .font(.system(size: 13))
                .wtForeground(Theme.textMuted)
        }
    }

    private func segmented<T: Hashable>(
        _ items: [T],
        selection: Binding<T>,
        label: @escaping (T) -> String
    ) -> some View {
        HStack(spacing: 0) {
            ForEach(items, id: \.self) { item in
                Button {
                    selection.wrappedValue = item
                } label: {
                    Text(label(item))
                        .font(.system(size: 13, weight: .medium))
                        .wtForeground(selection.wrappedValue == item ? Theme.textPrimary : Theme.textSecondary)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(selection.wrappedValue == item ? Theme.surface : Color.clear)
                        .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                }
                .buttonStyle(.plain)
            }
        }
        .padding(2)
        .background(Color(red: 0xF3 / 255, green: 0xF4 / 255, blue: 0xF6 / 255))
        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
    }

    // MARK: - 逻辑

    private var currentOptions: PDFService.WatermarkOptions {
        var options = PDFService.WatermarkOptions()
        options.fontName = fontName
        options.fontSize = fontSize
        options.color = color
        options.opacity = opacity
        options.rotation = rotation
        options.layout = layout
        options.spacingX = CGFloat(spacingX)
        options.spacingY = CGFloat(spacingY)
        return options
    }

    private func handlePicked(_ url: URL) {
        pickedURL = url
        message = nil
        resultURL = nil
        guard let doc = try? PDFService.load(url) else {
            message = "打不开这个 PDF 文件"
            return
        }
        pageCount = doc.pageCount
        endPage = doc.pageCount
        startPage = 1
        if let first = doc.page(at: 0) {
            pageSize = first.bounds(for: .mediaBox).size
            previewImage = PDFService.renderImage(page: first, scale: 1)
        }
    }

    private func apply() {
        guard let url = pickedURL else { return }
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            message = "请输入水印文字"
            return
        }
        isProcessing = true
        message = nil

        let options = currentOptions
        let lower = max(1, min(startPage, pageCount))
        let upper = max(lower, min(endPage, pageCount))
        let range = lower...upper

        Task { @MainActor in
            let output = await Task.detached(priority: .userInitiated) { () -> Output in
                do {
                    let dir = try PDFService.exportsDirectory()
                    let name = "\(url.deletingPathExtension().lastPathComponent)-水印.pdf"
                    let out = dir.appendingPathComponent(name)
                    let result = try PDFService.watermark(
                        pdfURL: url,
                        text: trimmed,
                        pages: range,
                        outputURL: out,
                        options: options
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
                message = output.error ?? "处理失败"
            }
        }
    }

    /// 后台线程回主线程用的轻量结果。
    private struct Output: Sendable {
        let url: URL?
        let error: String?
    }
}
