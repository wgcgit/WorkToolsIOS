import Foundation
import SwiftUI
import PhotosUI
import UIKit
import UniformTypeIdentifiers

/// 媒体的两个来源。图库和文件是完全不同的选择器，不能混在一个回调里。
enum MediaSource {
    case photoLibrary
    case fileProvider
}

/// 系统相册选择器（`PHPicker`）。
///
/// - 不需要相册权限：跑在系统进程里，只授权用户选中的那几项。
/// - 给的是**临时文件**：`loadFileRepresentation` 的回调一返回，系统就会删掉它，
///   所以必须在回调里当场拷进沙盒，不能把 URL 存起来后面再用。
/// - 不能用 `loadInPlaceFileRepresentation`（Apple 明确不允许，iCloud 文件会报权限错）。
/// - `preferredAssetRepresentationMode = .current` 拿原始字节，不做 HEVC→H.264 转码。
struct MediaPicker: UIViewControllerRepresentable {
    let onPick: (URL) -> Void

    func makeUIViewController(context: Context) -> PHPickerViewController {
        var config = PHPickerConfiguration()
        // 注意：PHPickerFilter 只有 images / videos / livePhotos，**没有 audio**。
        // 相册里没有独立音频条目，音频（mp3/wav/flac/m4a）只能从「文件」来源拿。
        config.filter = .videos
        config.selectionLimit = 1
        config.preferredAssetRepresentationMode = .current
        let picker = PHPickerViewController(configuration: config)
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(_ uiViewController: PHPickerViewController, context: Context) {}

    func makeCoordinator() -> Coordinator {
        Coordinator(onPick: onPick)
    }

    final class Coordinator: NSObject, PHPickerViewControllerDelegate {
        private let onPick: (URL) -> Void

        init(onPick: @escaping (URL) -> Void) {
            self.onPick = onPick
        }

        func picker(_ picker: PHPickerViewController, didFinishPicking results: [PHPickerResult]) {
            picker.dismiss(animated: true)
            guard let provider = results.first?.itemProvider else { return }

            // 不硬编码 UTI（不用 "com.apple.quicktime-movie" 这种字符串）：
            // 先用 hasItemConformingToTypeIdentifier 检查（设计规格坑 5），
            // 再从 provider 实际注册的类型里挑符合 movie / audio 的那个来加载。
            let supportsMovie = provider.hasItemConformingToTypeIdentifier(UTType.movie.identifier)
            let supportsAudio = provider.hasItemConformingToTypeIdentifier(UTType.audio.identifier)
            guard supportsMovie || supportsAudio else {
                print("所选项目不是可用的视频/音频")
                return
            }

            let genericIdentifiers: Set<String> = [UTType.movie.identifier, UTType.audio.identifier]
            let registered: [UTType] = provider.registeredTypeIdentifiers
                .compactMap { UTType($0) }
                .filter { $0.conforms(to: .movie) || $0.conforms(to: .audio) }
            // 优先用具体类型（扩展名更准），没有再用 UTType.movie / .audio 的标识符
            let specific = registered.first(where: { !genericIdentifiers.contains($0.identifier) })
            let chosen: UTType
            if let specific {
                chosen = specific
            } else if let any = registered.first {
                chosen = any
            } else {
                chosen = supportsMovie ? UTType.movie : UTType.audio
            }
            let utType = chosen.identifier
            // PHPicker 的临时文件有时没有扩展名，用 UTI 推一个兜底
            let fallbackExt = chosen.preferredFilenameExtension

            provider.loadFileRepresentation(forTypeIdentifier: utType) { url, error in
                if let error {
                    print("读取所选媒体失败：\(error)")
                    return
                }
                guard let url else { return }
                // 临时文件：回调返回后系统就删，必须立刻拷进沙盒
                do {
                    let dir = try SandboxImporter.mediaDirectory()
                    let copied = try SandboxImporter.importFile(
                        from: url,
                        into: dir,
                        preferredExtension: fallbackExt
                    )
                    DispatchQueue.main.async { self.onPick(copied) }
                } catch {
                    print("导入失败：\(error)")
                }
            }
        }
    }
}
