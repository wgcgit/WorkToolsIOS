import SwiftUI
import UIKit

// MARK: - iOS 14 兼容层
//
// 这个 App 的 deployment target 是 **iOS 14.0**（要装到 iPhone 11 / iOS 14.2 上），
// 所以凡是 iOS 15+ 才有的 SwiftUI API 都不能直接写死。
//
// 这里是统一收口的地方：
//   - 新系统（iOS 15/16+）走官方新 API，行为与改版前完全一致；
//   - iOS 14 走等价的老写法；
//   - 少数几个在新系统上「没有老写法可退」的（列表左滑删除），
//     在 iOS 14 上换成上下文菜单这种等价交互。
//
// 所有落地点都集中在本文件，方便以后升回 iOS 17 时一处删干净。

// MARK: - 颜色

extension View {
    /// 前景色（文字 / 图标）。
    /// iOS 15+ 用 `foregroundStyle`，iOS 14 回落 `foregroundColor`。
    ///
    /// 所有调用点传的都是具体 `Color`（不是层级色 `Color.primary`），
    /// 两条路径渲染结果一致。
    @ViewBuilder
    func wtForeground(_ color: Color) -> some View {
        if #available(iOS 15.0, *) {
            self.foregroundStyle(color)
        } else {
            self.foregroundColor(color)
        }
    }

    /// 控件主题色。
    /// iOS 15+ 用 `tint`，iOS 14 回落 `accentColor`。
    @ViewBuilder
    func wtTint(_ color: Color) -> some View {
        if #available(iOS 15.0, *) {
            self.tint(color)
        } else {
            self.accentColor(color)
        }
    }
}

extension Color {
    /// `UIColor` → `Color`。iOS 15+ 用官方的 `init(uiColor:)`，iOS 14 用 `init(_:)`。
    init(wtUIColor: UIColor) {
        if #available(iOS 15.0, *) {
            self = Color(uiColor: wtUIColor)
        } else {
            self = Color(wtUIColor)
        }
    }

    /// `Color` → `UIColor`。
    /// `UIColor.init(_ color: Color)` 从 iOS 14 就有，不需要分版本处理。
    var wtUIColor: UIColor {
        UIColor(self)
    }
}

// MARK: - 导航

/// 导航容器。iOS 16+ 用 `NavigationStack`，iOS 14/15 用 `NavigationView`。
///
/// 用 `NavigationView` 而不是 `NavigationStack` 的原因见 `docs/RUN-ON-IPHONE.md`：
/// `NavigationStack` 是 iOS 16 才有的 API。
struct WTNavigationStack<Content: View>: View {
    private let content: Content

    init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    var body: some View {
        if #available(iOS 16.0, *) {
            NavigationStack { content }
        } else {
            NavigationView { content }
        }
    }
}

extension View {
    /// 「按需跳转到一个页面」。
    ///
    /// - iOS 16+：用官方的 `navigationDestination(isPresented:)`。
    /// - iOS 14/15：SwiftUI 没有这个 API，**这个修饰符什么也不做** ——
    ///   那一档走老式的 `NavigationLink(isActive:)`，见 `WTPushLink`。
    ///
    /// 老写法必须**作为兄弟节点放在视图层级里**（塞进 `.background` 不可靠），
    /// 所以调用方要在布局里额外放一个 `WTPushLink` 占位。
    @ViewBuilder
    func wtNavigationDestination<D: View>(
        isPresented: Binding<Bool>,
        @ViewBuilder destination: () -> D
    ) -> some View {
        if #available(iOS 16.0, *) {
            self.navigationDestination(isPresented: isPresented, destination: destination)
        } else {
            self
        }
    }
}

/// iOS 14/15 上的「隐藏跳转链接」。
///
/// iOS 16+ 渲染成空视图（那一档走 `navigationDestination`）。
/// iOS 14/15 渲染成老式的 `NavigationLink(isActive:)` —— 注意这个初始化器
/// **必须同时给 label**，所以 label 用 `EmptyView()`，再整体 `.hidden()`。
struct WTPushLink<D: View>: View {
    @Binding var isPresented: Bool
    private let destination: () -> D

    init(isPresented: Binding<Bool>, @ViewBuilder destination: @escaping () -> D) {
        self._isPresented = isPresented
        self.destination = destination
    }

    var body: some View {
        if #available(iOS 16.0, *) {
            EmptyView()
        } else {
            NavigationLink(isActive: $isPresented) {
                destination()
            } label: {
                EmptyView()
            }
            .hidden()
        }
    }
}

// MARK: - 列表

extension View {
    /// `List` / `Form` 背景透明化。
    /// iOS 16+ 用 `scrollContentBackground(.hidden)`；
    /// iOS 14/15 没有这个 API，只能靠 `UITableView` 的全局外观
    /// （见 `WorkToolsIOSApp.init()`）。
    @ViewBuilder
    func wtScrollContentBackgroundHidden() -> some View {
        if #available(iOS 16.0, *) {
            self.scrollContentBackground(.hidden)
        } else {
            self
        }
    }

    /// 行分隔线颜色。iOS 15+ 用 `listRowSeparatorTint`；iOS 14 靠全局 `separatorColor`。
    @ViewBuilder
    func wtListRowSeparatorTint(_ color: Color) -> some View {
        if #available(iOS 15.0, *) {
            self.listRowSeparatorTint(color)
        } else {
            self
        }
    }

    /// 左滑删除。
    /// iOS 15+ 用 `swipeActions`；iOS 14 的 SwiftUI `List` 没有左滑手势，
    /// 退回到「长按 → 上下文菜单里删除」，交互等价。
    @ViewBuilder
    func wtDeleteSwipe(action: @escaping () -> Void) -> some View {
        if #available(iOS 15.0, *) {
            self.swipeActions(edge: .trailing, allowsFullSwipe: true) {
                Button(role: .destructive, action: action) {
                    Text("删除")
                }
            }
        } else {
            self.contextMenu {
                Button("删除", action: action)
                    .foregroundColor(Color.red)
            }
        }
    }

    /// 提示文案：iOS 15+ 是「左滑」，iOS 14 是「长按」。
    static func wtDeleteHint() -> String {
        if #available(iOS 15.0, *) {
            return "左滑单条可删除"
        } else {
            return "长按单条可删除"
        }
    }
}

// MARK: - 底部固定区

extension View {
    /// 底部固定区域（贴在安全区底部）。
    /// iOS 15+ 用 `safeAreaInset`；iOS 14 没有这个 API，
    /// 调用方要自己在内容里留一个 `Spacer` 把按钮顶到底部（见 `HistoryListView`）。
    @ViewBuilder
    func wtSafeAreaBottom<Bar: View>(@ViewBuilder _ bar: () -> Bar) -> some View {
        if #available(iOS 15.0, *) {
            self.safeAreaInset(edge: .bottom) { bar() }
        } else {
            self
        }
    }
}

// MARK: - 弹窗

/// 弹窗里的一个按钮。
///
/// 为什么不是 ViewBuilder 而是数组：iOS 14 那档要把按钮拼成
/// `ActionSheet.Button`，需要「文案 + 动作」成对拿到，光有 View 是不够的。
enum WTDialogAction {
    /// 普通按钮。
    case normal(String, () -> Void)
    /// 危险操作（红色）。
    case destructive(String, () -> Void)
    /// 取消。
    case cancel(String)
}

extension View {
    /// 确认弹窗。
    ///
    /// - iOS 15+：`confirmationDialog(_:isPresented:titleVisibility:actions:)`。
    /// - iOS 14：`confirmationDialog` 要 iOS 15，
    ///   `actionSheet(isPresented:content:)` 在新 SDK 里也只剩
    ///   `ActionSheet` 结构体那一个重载（ViewBuilder 那个已经没了），
    ///   所以这一档退回 `actionSheet(isPresented:)` + `ActionSheet`。
    ///
    /// 两个重载在 iPhone 上长得一样，都是从底部弹出的列表。
    @ViewBuilder
    func wtConfirmationDialog(
        _ title: String,
        isPresented: Binding<Bool>,
        actions: [WTDialogAction]
    ) -> some View {
        if #available(iOS 15.0, *) {
            self.confirmationDialog(title, isPresented: isPresented, titleVisibility: .visible) {
                ForEach(actions.indices, id: \.self) { index in
                    switch actions[index] {
                    case .normal(let text, let action):
                        Button(text, action: action)
                    case .destructive(let text, let action):
                        Button(text, role: .destructive, action: action)
                    case .cancel(let text):
                        Button(text, role: .cancel) {}
                    }
                }
            }
        } else {
            self.actionSheet(isPresented: isPresented) {
                ActionSheet(
                    title: Text(title),
                    message: nil,
                    buttons: actions.map { item in
                        switch item {
                        case .normal(let text, let action):
                            return ActionSheet.Button.`default`(Text(text)) { action() }
                        case .destructive(let text, let action):
                            return ActionSheet.Button.destructive(Text(text)) { action() }
                        case .cancel(let text):
                            return ActionSheet.Button.cancel(Text(text))
                        }
                    }
                )
            }
        }
    }
}

// MARK: - 数字输入框

/// `Double` 数字输入框。
/// iOS 15+ 用 `TextField(_:value:format:)`（FormatStyle）；iOS 14 没有 FormatStyle，
/// 退回到「字符串中转」——输入框里显示字符串，回调里再解析回 `Double`。
struct WTDoubleField: View {
    let title: String
    @Binding var value: Double

    var body: some View {
        if #available(iOS 15.0, *) {
            TextField(title, value: $value, format: .number)
        } else {
            TextField(title, text: Binding(
                get: { Self.text(for: value) },
                set: { newValue in
                    if let parsed = Double(newValue) { value = parsed }
                }
            ))
        }
    }

    private static func text(for value: Double) -> String {
        value == value.rounded() ? String(Int(value)) : String(value)
    }
}

/// `Int` 数字输入框。同 `WTDoubleField`，iOS 14 走字符串中转。
struct WTIntField: View {
    let title: String
    @Binding var value: Int

    var body: some View {
        if #available(iOS 15.0, *) {
            TextField(title, value: $value, format: .number)
        } else {
            TextField(title, text: Binding(
                get: { String(value) },
                set: { newValue in
                    if let parsed = Int(newValue) { value = parsed }
                }
            ))
        }
    }
}
