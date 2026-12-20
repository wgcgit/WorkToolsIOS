import Foundation
import SwiftUI
import WorkToolsCore

struct HistoryListView: View {
    @EnvironmentObject var app: AppState
    @State private var keyword = ""
    @State private var showClearConfirm = false

    /// 卡片里最多完整展开几行；再多的话卡片定高、内部滚动。
    private let maxVisibleRows = 6

    var body: some View {
        VStack(spacing: 0) {
            // 内容区撑满剩余高度，底部按钮才有地方贴底。
            VStack(spacing: 0) {
                // 过滤结果放在 body 里算：AppState 是 @MainActor 隔离的，
                // body 本身就在主 actor 上，避免从非隔离成员属性里取状态。
                let list = keyword.isEmpty
                    ? app.transcripts
                    : app.transcripts.filter { $0.title.localizedCaseInsensitiveContains(keyword) }
                // 空态文案先用 String 变量算好：直接写 if/else 再接修饰符，
                // Swift 会报 "instance member 'font' cannot be used on type 'View'"。
                let emptyText = app.transcripts.isEmpty ? "暂无历史记录" : "没有匹配的文稿"

                // 搜索框：#F3F4F6 底、圆角 10pt、左侧放大镜、placeholder「搜索文稿」
                HStack(spacing: 8) {
                    Image(systemName: "magnifyingglass")
                        .font(.system(size: 14))
                        .wtForeground(Theme.textMuted)
                    TextField("搜索文稿", text: $keyword)
                        .textFieldStyle(.plain)
                        .font(.system(size: 15))
                }
                .padding(.horizontal, 12)
                .frame(height: 40)
                .background(Color(red: 0xF3 / 255, green: 0xF4 / 255, blue: 0xF6 / 255))
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                .padding(.horizontal, 16)
                .padding(.vertical, 12)

                if list.isEmpty {
                    Spacer()
                    Text(emptyText)
                        .font(.system(size: 15))
                        .wtForeground(Theme.textMuted)
                    Spacer()
                } else {
                    // 文稿列表：白卡 + 1px #E5E7EB 分隔线，行高约 66pt（设计稿第 10 屏）
                    List {
                        ForEach(list) { t in
                            NavigationLink {
                                TranscriptDetailView(transcript: t)
                            } label: {
                                TranscriptRowView(transcript: t)
                            }
                            .listRowInsets(EdgeInsets(top: 0, leading: 0, bottom: 0, trailing: 0))
                            .listRowBackground(Theme.surface)
                            .wtListRowSeparatorTint(Theme.border)
                            // 左滑露出红色「删除」，直接删，不做二次确认。
                            // iOS 14 的 List 没有左滑手势，退回成长按菜单删除（见 Compat.swift）。
                            .wtDeleteSwipe {
                                app.deleteTranscript(id: t.id)
                            }
                        }
                    }
                    .listStyle(.plain)
                    .wtScrollContentBackgroundHidden()
                    .background(Theme.surface)
                    .clipShape(RoundedRectangle(cornerRadius: Theme.radius, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: Theme.radius, style: .continuous)
                            .stroke(Theme.border, lineWidth: 1)
                    )
                    .padding(.horizontal, 16)
                    // 卡片高度跟着内容走，不撑满整屏（设计稿里卡片只包住几条记录）
                    .frame(maxHeight: CGFloat(min(list.count, maxVisibleRows)) * 66)
                }

                // 统计 + 提示
                VStack(spacing: 4) {
                    Text("共 \(list.count) 条记录")
                        .font(.system(size: 13))
                        .wtForeground(Theme.textMuted)
                    Text(Self.wtDeleteHint())
                        .font(.system(size: 12))
                        .wtForeground(Theme.textMuted)
                }
                .padding(.vertical, 12)
            }
            .frame(maxHeight: .infinity, alignment: .top)

            // iOS 15+ 走下面的 .wtSafeAreaBottom（贴在安全区底部）；
            // iOS 14 没有 safeAreaInset，按钮直接排在内容下面（内容区已撑满剩余高度，
            // 所以它仍然贴在屏幕底部）。
            if #available(iOS 15.0, *) {
                EmptyView()
            } else {
                clearAllButton
            }
        }
        .frame(maxHeight: .infinity, alignment: .top)
        .background(Theme.background)
        .navigationTitle("历史文案")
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
        // 底部「清空历史记录」：白底灰边、红色文字，固定在屏幕底部
        .wtSafeAreaBottom {
            clearAllButton
        }
        .wtConfirmationDialog(
            "清空后无法恢复，确定清空全部 \(app.transcripts.count) 条记录？",
            isPresented: $showClearConfirm,
            actions: [
                .destructive("清空") { app.clearTranscripts() },
                .cancel("取消"),
            ]
        )
    }

    /// 底部「清空历史记录」按钮。
    private var clearAllButton: some View {
        Button {
            showClearConfirm = true
        } label: {
            Text("清空历史记录")
                .font(.system(size: 17, weight: .medium))
                .wtForeground(Theme.danger)
                .frame(maxWidth: .infinity)
                .frame(height: 50)
                .background(Theme.surface)
                .clipShape(RoundedRectangle(cornerRadius: Theme.radius, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: Theme.radius, style: .continuous)
                        .stroke(Theme.border, lineWidth: 1)
                )
        }
        .buttonStyle(.plain)
        .padding(.horizontal, 16)
        .padding(.bottom, 12)
        .background(Theme.background)
        .accessibilityIdentifier("history.clearAll")
    }
}
