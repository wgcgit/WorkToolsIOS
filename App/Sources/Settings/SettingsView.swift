import SwiftUI
import WorkToolsCore

struct SettingsView: View {
    @EnvironmentObject var app: AppState

    var body: some View {
        List {
            Section(header: Text("通用")) {
                Toggle("数字规范化", isOn: $app.settings.normalizeNumbers)
                    .wtTint(Theme.primary)
                NavigationLink {
                    TermsEditorView()
                } label: {
                    HStack {
                        Text("术语表")
                        Spacer()
                        Text("\(app.settings.terms.count) 条")
                            .font(.system(size: 13))
                            .wtForeground(Theme.textMuted)
                    }
                }
                .accessibilityIdentifier("settings.terms")
            }

            Section(header: Text("默认音质")) {
                Picker("音质", selection: $app.settings.quality) {
                    ForEach(AudioQuality.allCases) { q in
                        Text("\(q.displayName) · \(q.detail)").tag(q)
                    }
                }
                .pickerStyle(.inline)
                .labelsHidden()
            }

            Section(header: Text("识别模型")) {
                HStack {
                    Image(systemName: ModelPaths.isReady ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                        .wtForeground(
                            ModelPaths.isReady
                                ? Color(red: 0x10 / 255, green: 0xB9 / 255, blue: 0x81 / 255)
                                : Color(red: 0xF5 / 255, green: 0x9E / 255, blue: 0x0B / 255)
                        )
                    Text(ModelPaths.isReady ? "已就绪" : "未就绪")
                        .font(.system(size: 15, weight: .semibold))
                }
                Text("全程离线识别，文件不出本机。")
                    .font(.system(size: 13))
                    .wtForeground(Theme.textSecondary)
                HStack {
                    Text("模型占用空间")
                    Spacer()
                    Text(ByteCountFormatter.string(fromByteCount: ModelPaths.totalSize(), countStyle: .file))
                        .font(.system(size: 13))
                        .wtForeground(Theme.textMuted)
                }
                Text("模型存放在 应用内 /models")
                    .font(.system(size: 12))
                    .wtForeground(Theme.textMuted)
            }

            Section(header: Text("关于")) {
                HStack {
                    Text("版本")
                    Spacer()
                    Text("1.0.0").wtForeground(Theme.textMuted)
                }
            }
        }
        .wtScrollContentBackgroundHidden()
        .background(Theme.background)
        .navigationTitle("设置")
        .navigationBarTitleDisplayMode(.inline)
    }
}
