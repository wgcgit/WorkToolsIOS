import Foundation
import SwiftUI
import UIKit
import UniformTypeIdentifiers

/// 「文件」来源：`UIDocumentPickerViewController`。
///
/// 只看得到 Files / iCloud Drive / 第三方文件提供器，看不到相册。
///
/// 给出的 URL 是 **security-scoped**：访问权必须用
/// `startAccessingSecurityScopedResource()` / `stopAccessingSecurityScopedResource()` 成对持有。
/// 因此本视图在 delegate 回调里**当场**把文件拷进沙盒，
/// `onPick` 回调拿到的是**沙盒内的 URL**（和 `MediaPicker` 的语义一致），
/// 调用方不必再关心 security scope —— 否则等用户点「开始转换」时，
/// 沙盒授权早就过期，iCloud 文件会直接读不到。
struct DocumentPickerView: UIViewControllerRepresentable {
    let allowedTypes: [UTType]
    let onPick: (URL) -> Void

    func makeUIViewController(context: Context) -> UIDocumentPickerViewController {
        let picker = UIDocumentPickerViewController(forOpeningContentTypes: allowedTypes, asCopy: false)
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(_ uiViewController: UIDocumentPickerViewController, context: Context) {}

    func makeCoordinator() -> Coordinator {
        Coordinator(onPick: onPick)
    }

    final class Coordinator: NSObject, UIDocumentPickerDelegate {
        private let onPick: (URL) -> Void

        init(onPick: @escaping (URL) -> Void) {
            self.onPick = onPick
        }

        func documentPicker(
            _ controller: UIDocumentPickerViewController,
            didPickDocumentsAt urls: [URL]
        ) {
            guard let url = urls.first else { return }
            // security-scoped URL：先在 delegate 回调里同步拿到访问权，
            // 再到后台线程拷贝（iCloud-only 文件要先下载，大文件不能卡主线程）。
            let hasScope = url.startAccessingSecurityScopedResource()
            DispatchQueue.global(qos: .userInitiated).async {
                defer { if hasScope { url.stopAccessingSecurityScopedResource() } }
                do {
                    let dir = try SandboxImporter.mediaDirectory()
                    let copied = try SandboxImporter.copyIntoSandbox(from: url, into: dir)
                    DispatchQueue.main.async { self.onPick(copied) }
                } catch {
                    print("导入失败：\(error)")
                }
            }
        }
    }
}
