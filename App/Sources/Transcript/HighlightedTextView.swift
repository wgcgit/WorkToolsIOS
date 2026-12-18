import SwiftUI
import WorkToolsCore

/// 文稿预览：把「疑似错词」高亮出来，点一下可以改成标准写法。
///
/// 原文按 issue 的 `start..<end` 切成若干段：普通段直接显示，高亮段可点击。
/// 点击后弹菜单列出候选，选中即回调 `onReplace`。
struct HighlightedTextView: View {
    let text: String
    let issues: [TermIssue]
    let onReplace: (TermIssue, String) -> Void

    @State private var activeIssue: TermIssue?

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            ForEach(Array(parts.enumerated()), id: \.offset) { _, part in
                part
            }
        }
        .lineSpacing(10) // 设计稿：15pt 正文，行高 1.9
        .confirmationDialog(
            activeIssue.map { "把「\($0.text)」改成什么？" } ?? "",
            isPresented: Binding(
                get: { activeIssue != nil },
                set: { if !$0 { activeIssue = nil } }
            ),
            titleVisibility: .visible
        ) {
            if let issue = activeIssue {
                Button(issue.suggestion) { onReplace(issue, issue.suggestion) }
                Button("取消", role: .cancel) {}
            }
        }
    }

    /// 把原文按 issue 切成「普通段 / 可点击高亮段」
    private var parts: [AnyView] {
        guard !issues.isEmpty else {
            return [AnyView(
                Text(text)
                    .font(.system(size: 15))
                    .foregroundStyle(Theme.textPrimary)
                    .frame(maxWidth: .infinity, alignment: .leading)
            )]
        }
        let chars = Array(text)
        var out: [AnyView] = []
        var cursor = 0
        for issue in issues.sorted(by: { $0.start < $1.start }) where issue.start >= cursor && issue.end <= chars.count {
            if issue.start > cursor {
                out.append(AnyView(
                    Text(String(chars[cursor..<issue.start]))
                        .font(.system(size: 15))
                        .foregroundStyle(Theme.textPrimary)
                ))
            }
            let issue = issue
            out.append(AnyView(
                Text(String(chars[issue.start..<issue.end]))
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(Theme.primary)
                    .padding(.horizontal, 4)
                    .background(Theme.primarySoft)
                    .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
                    .onTapGesture { activeIssue = issue }
            ))
            cursor = issue.end
        }
        if cursor < chars.count {
            out.append(AnyView(
                Text(String(chars[cursor...]))
                    .font(.system(size: 15))
                    .foregroundStyle(Theme.textPrimary)
            ))
        }
        return out
    }
}
