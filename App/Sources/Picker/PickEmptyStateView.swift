import SwiftUI

/// 「选择文件」空状态。
///
/// 媒体工具走双来源（图库 + 文件），PDF 工具只走文件 —— 用 `showsActionSheet` 区分。
/// 两个来源**分开回调**：图库接 `MediaPicker`，文件接 `DocumentPicker`，
/// 混在一个回调里没法区分用户选了哪个。
struct PickEmptyStateView: View {
    let supportedFormats: String
    let showsActionSheet: Bool
    /// showsActionSheet 为 true 时才用得上这两个回调
    let onPhotoLibrary: () -> Void
    let onFileProvider: () -> Void

    /// `onPhotoLibrary` 给默认值：只走「文件」来源的页面（PDF 工具）
    /// 只需要一个尾随闭包，不用被迫传一个空实现。
    init(
        supportedFormats: String,
        showsActionSheet: Bool,
        onPhotoLibrary: @escaping () -> Void = {},
        onFileProvider: @escaping () -> Void
    ) {
        self.supportedFormats = supportedFormats
        self.showsActionSheet = showsActionSheet
        self.onPhotoLibrary = onPhotoLibrary
        self.onFileProvider = onFileProvider
    }

    @State private var showSheet = false

    var body: some View {
        VStack(spacing: 12) {
            Button {
                if showsActionSheet {
                    showSheet = true
                } else {
                    onFileProvider()
                }
            } label: {
                VStack(spacing: 10) {
                    Image(systemName: "arrow.up.doc")
                        .font(.system(size: 40, weight: .light))
                        .wtForeground(Theme.textMuted)
                    Text("选择文件")
                        .font(.system(size: 17, weight: .semibold))
                        .wtForeground(Theme.textPrimary)
                    Text(supportedFormats)
                        .font(.system(size: 13))
                        .wtForeground(Theme.textSecondary)
                        .multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity)
                .frame(height: 200)
                .background(Theme.surface)
                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .strokeBorder(Theme.border, style: StrokeStyle(lineWidth: 2, dash: [6, 4]))
                )
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("picker.chooseFile")

            if showsActionSheet {
                Text("可以从「照片」里选视频，也可以从「文件」里选任意格式")
                    .font(.system(size: 12))
                    .wtForeground(Theme.textMuted)
            }
        }
        .wtConfirmationDialog(
            "选择来源",
            isPresented: $showSheet,
            actions: [
                .normal("从图库选择") { onPhotoLibrary() },
                .normal("从文件中选择") { onFileProvider() },
                .cancel("取消"),
            ]
        )
    }
}
