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
        let dir = docs.appendingPathComponent("models", isDirectory: true)
        excludeFromBackup(dir)
        return dir
    }

    /// 把目录标成「不进 iCloud 备份」。
    ///
    /// 模型有 231 MB，躺在 `Documents` 里默认会被 iCloud/iTunes 备份带走：
    /// 白白占备份额度、每次备份都传一遍。模型是从网上按需下载的，
    /// 删了重下就行，没必要备份。
    ///
    /// 目录还不存在时这会失败（`setResourceValues` 报错），忽略即可 ——
    /// 下载器建完目录会再调一次。
    static func excludeFromBackup(_ url: URL) {
        // 目录还不存在时 `setResourceValues` 会抛异常；先判一下，省得每次都白抛一次
        guard FileManager.default.fileExists(atPath: url.path) else { return }
        var values = URLResourceValues()
        values.isExcludedFromBackup = true
        var mutable = url
        try? mutable.setResourceValues(values)
    }

    /// bundle 里打包的模型目录（只读）。
    static var bundledModelsDirectory: URL? {
        guard let url = Bundle.main.resourceURL?.appendingPathComponent("models", isDirectory: true),
              FileManager.default.fileExists(atPath: url.path) else { return nil }
        return url
    }

    /// 在 bundle 和 Documents 里找某个模型文件，返回第一个存在的。
    private static func locate(_ relativePath: String) -> URL? {
        let fm = FileManager.default

        // Documents/models 是可写目录，模型下载器写这儿；
        // bundle 里的是打包进来的副本。
        // bundle 的 resources 阶段会**打平目录结构**（`App/Resources/models/...`
        // 进 bundle 后变成 `models/...` 或直接 `model.onnx`），
        // 所以每种可能的布局都试一遍。
        var candidates: [URL] = []

        let docs = modelsDirectory.appendingPathComponent(relativePath)
        candidates.append(docs)

        if let resourceRoot = Bundle.main.resourceURL {
            candidates.append(resourceRoot.appendingPathComponent(relativePath))
            candidates.append(
                resourceRoot.appendingPathComponent(
                    relativePath.replacingOccurrences(of: "/", with: "-")
                )
            )
            // 目录被打平：只剩文件名
            candidates.append(
                resourceRoot.appendingPathComponent(
                    (relativePath as NSString).lastPathComponent
                )
            )
            // 或者按 bundle 的 models 目录找
            candidates.append(
                resourceRoot
                    .appendingPathComponent("models", isDirectory: true)
                    .appendingPathComponent(relativePath)
            )
        }

        for url in candidates where fm.fileExists(atPath: url.path) {
            return url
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

    /// 三个模型文件都在、而且大小对得上，才算就绪。
    ///
    /// 光「文件存在」不够：下载中断留下的半个模型会让 sherpa-onnx 在
    /// `SherpaOnnxOfflineRecognizer.init` 里 `fatalError` —— 那是**现场闪退**，
    /// 用户根本来不及看到「模型不完整」的提示。所以这里按字节数判。
    static var isReady: Bool {
        for spec in ModelDownloader.files {
            guard let url = locate(spec.dest) else { return false }
            let size = (try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize).map { Int64($0) } ?? 0
            guard size >= spec.expected else { return false }
        }
        return true
    }

    /// 模型占用空间（字节）。给设置页显示「模型占用空间」。
    /// 只统计这三个模型文件 —— 别把整个 bundle 根目录都算进去
    /// （那里还有图标、Info.plist 之类）。
    static func totalSize() -> Int64 {
        // 三个模型文件的相对路径。统计「模型占用空间」时只算这几个，
        // 别把整个 bundle 根目录都算进去（那里还有图标、Info.plist 之类）。
        let knownFiles = ["sense-voice/model.onnx", "sense-voice/tokens.txt", "silero_vad.onnx"]

        var total: Int64 = 0
        var counted: Set<URL> = []

        for relativePath in knownFiles {
            guard let url = locate(relativePath) else { continue }
            // 同一个文件可能被两条候选路径命中，只算一次
            guard !counted.contains(url) else { continue }
            counted.insert(url)
            let values = try? url.resourceValues(forKeys: [.fileSizeKey])
            total += Int64(values?.fileSize ?? 0)
        }
        return total
    }
}
