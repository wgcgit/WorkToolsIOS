import SwiftUI
import UIKit

/// 分享 / 导出文件（`UIActivityViewController` 包装）。
///
/// B5 之后会有一份通用的 `ShareSheet`，这里用 `PDFShareSheet` 单独一份，
/// 避免同名冲突，也方便 PDF 三个页面单独用。
struct PDFShareSheet: UIViewControllerRepresentable {
    let urls: [URL]

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: urls, applicationActivities: nil)
    }

    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}
