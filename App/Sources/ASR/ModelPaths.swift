import Foundation

/// 识别模型的位置。
///
/// 模型有两个可能的来源：
/// - **bundle 内**：`App/Resources/models`（Task C2 的 `fetch-models.sh` 放这里，
///   打包进 app 的 Resources）。
/// - **Documents 内**：`Documents/models`（Task C4 的「下载模型」按钮放这里，
///   用户首次联网下载后落盘）。
///
/// `modelsDirectory` 是**可写**的那个（Documents），C4 的下载器往这儿下；
/// 三个模型文件的查找则先看 bundle、再看 Documents，两种来源都能识别到。
enum ModelPaths {
    /// 可写的模型目录：Documents/models。Task C4 的下载器写这里。
    static var modelsDirectory: URL {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        return docs.appendingPathComponent("models", isDirectory: true)
    }

    /// bundle 里打包的模型目录（只读）。
    static var bundledModelsDirectory: URL? {
        guard let url = Bundle.main.resourceURL?.appendingPathComponent("models", isDirectory: true),
              FileManager.default.fileExists(atPath: url.path) else { return nil }
        return url
    }

    /// 在 bundle 和 Documents 里找某个模型文件，返回第一个存在的。
    private static func locate(_ relativePath: String) -> URL? {
        let candidates = [bundledModelsDirectory, modelsDirectory].compactMap { $0 }
        for dir in candidates {
            let url = dir.appendingPathComponent(relativePath)
            if FileManager.default.fileExists(atPath: url.path) {
                return url
            }
        }
        return nil
    }

    static var senseVoiceModel: URL? {
        locate("sense-voice/model.onnx")
    }

    static var senseVoiceTokens: URL? {
        locate("sense-voice/tokens.txt")
    }

    static var vadModel: URL? {
        locate("silero_vad.onnx")
    }

    static var isReady: Bool {
        senseVoiceModel != nil && senseVoiceTokens != nil && vadModel != nil
    }

    /// 模型占用空间（字节）。给设置页显示「模型占用空间」。
    /// 递归统计子目录 —— 只算目录自身的 `.fileSizeKey` 会得到几十 KB 的假数字。
    static func totalSize() -> Int64 {
        let dirs = [bundledModelsDirectory, modelsDirectory].compactMap { $0 }
        return dirs.reduce(Int64(0)) { sum, dir in
            sum + directorySize(dir)
        }
    }

    private static func directorySize(_ url: URL) -> Int64 {
        let fm = FileManager.default
        guard let items = try? fm.contentsOfDirectory(
            at: url,
            includingPropertiesForKeys: [.fileSizeKey, .isDirectoryKey]
        ) else { return 0 }

        return items.reduce(Int64(0)) { sum, item in
            let values = try? item.resourceValues(forKeys: [.fileSizeKey, .isDirectoryKey])
            if values?.isDirectory == true {
                return sum + directorySize(item)
            }
            return sum + Int64(values?.fileSize ?? 0)
        }
    }
}
