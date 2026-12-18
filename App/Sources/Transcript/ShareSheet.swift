import SwiftUI
import UIKit

/// 系统分享面板（`UIActivityViewController` 的 SwiftUI 包装）。
///
/// 用于把文稿文本导出成 txt / 分享到其他 App。
struct ShareSheet: UIViewControllerRepresentable {
    let items: [Any]

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }

    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}
