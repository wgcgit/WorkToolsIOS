import Foundation

enum ModelDownloader {
    struct FileSpec {
        let id: String
        let label: String
        let repo: String
        let file: String
        /// 相对下载目录的目标路径。
        let dest: String
        /// 预期大小（字节）。用来算进度条，也用来判断文件是不是只下了一半。
        let expected: Int64
    }

    static let endpoint = "https://hf-mirror.com"

    static let files: [FileSpec] = [
        FileSpec(
            id: "asr",
            label: "语音识别模型（SenseVoice）",
            repo: "csukuangfj/sherpa-onnx-sense-voice-zh-en-ja-ko-yue-2024-07-17",
            file: "model.int8.onnx",
            dest: "sense-voice/model.onnx",
            expected: 239_233_841
        ),
        FileSpec(
            id: "tokens",
            label: "识别词表",
            repo: "csukuangfj/sherpa-onnx-sense-voice-zh-en-ja-ko-yue-2024-07-17",
            file: "tokens.txt",
            dest: "sense-voice/tokens.txt",
            expected: 315_894
        ),
        FileSpec(
            id: "vad",
            label: "语音分段模型（Silero VAD）",
            repo: "csukuangfj/vad",
            // 下载的是 **v5**（`silero_vad.onnx` 是 v4，大小对不上），
            // 存盘仍叫 `silero_vad.onnx` —— 和打包进 app 的那份（tools/fetch-models.sh）
            // 完全一致，模型来源不同会导致 VAD 行为不一致。
            file: "silero_vad_v5.onnx",
            dest: "silero_vad.onnx",
            expected: 2_313_101
        )
    ]

    enum DownloadError: LocalizedError {
        case invalidURL(String)
        case badStatus(Int)
        case sizeMismatch(expected: Int64, actual: Int64)

        var errorDescription: String? {
            switch self {
            case .invalidURL(let s): return "模型地址无效：\(s)"
            case .badStatus(let code): return "下载失败（HTTP \(code)）"
            case .sizeMismatch(let expected, let actual):
                return "下载不完整（应为 \(expected) 字节，实际 \(actual) 字节），请重新下载"
            }
        }
    }

    /// 某个模型文件的状态。
    struct FileState {
        let spec: FileSpec
        let url: URL
        let size: Int64
        /// 大小对得上才算就绪。
        ///
        /// 以前是「超过一半就算好」—— 但截断的模型会让 sherpa-onnx 在
        /// `SherpaOnnxOfflineRecognizer.init` 里直接 `fatalError` 崩掉，
        /// 而且是现场崩（用户只看到闪退）。宁可当成没下好，让他重下。
        let ready: Bool
    }

    /// 列出所有模型文件的状态（不下载）。
    static func states(in directory: URL) -> [FileState] {
        files.map { spec in
            let target = directory.appendingPathComponent(spec.dest)
            let size = (try? target.resourceValues(forKeys: [.fileSizeKey]).fileSize).map { Int64($0) } ?? 0
            let ready = size >= spec.expected
            return FileState(spec: spec, url: target, size: size, ready: ready)
        }
    }

    /// 依次下载所有缺失的模型。
    /// onProgress 收到 (已完成字节, 总字节, 当前文件名)。
    static func downloadAll(
        into directory: URL,
        onProgress: @escaping (Int64, Int64, String) -> Void
    ) async throws {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        // 231 MB 的模型别进 iCloud 备份（目录建好了，这时打标记才有效）
        ModelPaths.excludeFromBackup(directory)

        for spec in files {
            let target = directory.appendingPathComponent(spec.dest)
            let existing = (try? target.resourceValues(forKeys: [.fileSizeKey]).fileSize).map { Int64($0) } ?? 0
            if existing >= spec.expected {
                // 已经下好了，跳过
                onProgress(spec.expected, spec.expected, spec.label)
                continue
            }

            let urlString = "\(endpoint)/\(spec.repo)/resolve/main/\(spec.file)"
            guard let url = URL(string: urlString) else {
                throw DownloadError.invalidURL(urlString)
            }
            try FileManager.default.createDirectory(
                at: target.deletingLastPathComponent(),
                withIntermediateDirectories: true
            )

            // 每次都是从头下满整个文件（`URLSessionDownloadTask` 不支持续传），
            // 所以进度就从 0 开始算 —— 别把已有的半个文件算进去。
            try await download(
                from: url,
                to: target,
                expected: spec.expected,
                onBytes: { got in
                    onProgress(got, spec.expected, spec.label)
                }
            )
            onProgress(spec.expected, spec.expected, spec.label)
        }
    }

    /// 下载单个文件到 target，顺带报字节级进度。
    ///
    /// 用 **`URLSessionDownloadTask` + delegate**，不用 `URLSession.bytes(from:)`：
    /// 后者要一个字节一个字节地 `for try await`（228 MB 就是 2.28 亿次迭代），
    /// 慢得没法用。delegate 的 `didWriteData` 回调直接给字节数，
    /// 下载本身也是系统原生速度。
    private static func download(
        from url: URL,
        to target: URL,
        expected: Int64,
        onBytes: @escaping (Int64) -> Void
    ) async throws {
        let delegate = ModelDownloadDelegate(target: target, expected: expected, onBytes: onBytes)
        let session = URLSession(configuration: .default, delegate: delegate, delegateQueue: nil)
        defer { session.finishTasksAndInvalidate() }

        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            delegate.continuation = continuation
            session.downloadTask(with: url).resume()
        }
    }

    /// 下载代理：报进度 + 把临时文件搬到目标位置。
    ///
    /// 注意 `didFinishDownloadingTo` 给的 `location` **在这个方法返回后就被删掉**，
    /// 所以必须在回调里同步搬走，不能存起来以后再用。
    private final class ModelDownloadDelegate: NSObject, URLSessionDownloadDelegate {
        private let target: URL
        private let expected: Int64
        private let onBytes: (Int64) -> Void
        var continuation: CheckedContinuation<Void, Error>?

        init(target: URL, expected: Int64, onBytes: @escaping (Int64) -> Void) {
            self.target = target
            self.expected = expected
            self.onBytes = onBytes
        }

        func urlSession(
            _ session: URLSession,
            downloadTask: URLSessionDownloadTask,
            didWriteData bytesWritten: Int64,
            totalBytesWritten: Int64,
            totalBytesExpectedToWrite: Int64
        ) {
            onBytes(totalBytesWritten)
        }

        func urlSession(
            _ session: URLSession,
            downloadTask: URLSessionDownloadTask,
            didFinishDownloadingTo location: URL
        ) {
            // 404 之类的也是「下载完成」，得自己看状态码
            if let http = downloadTask.response as? HTTPURLResponse,
               !(200..<300).contains(http.statusCode) {
                finish(throwing: DownloadError.badStatus(http.statusCode))
                return
            }
            do {
                // 先写 .part 再改名 —— 中途失败不会留下半个模型文件
                let part = target.appendingPathExtension("part")
                try? FileManager.default.removeItem(at: part)
                try FileManager.default.moveItem(at: location, to: part)
                try? FileManager.default.removeItem(at: target)
                try FileManager.default.moveItem(at: part, to: target)

                // 落地之后核一下字节数。HTTP 200 不等于文件完整 ——
                // 连接断了服务器照样可能只发一半。截断的模型会让
                // sherpa-onnx 在初始化时 fatalError（现场闪退），
                // 所以这里宁可当成失败，把坏文件删掉让用户重下。
                let actual = (try? target.resourceValues(forKeys: [.fileSizeKey]).fileSize)
                    .map { Int64($0) } ?? 0
                guard actual >= expected else {
                    try? FileManager.default.removeItem(at: target)
                    finish(throwing: DownloadError.sizeMismatch(expected: expected, actual: actual))
                    return
                }

                finish(throwing: nil)
            } catch {
                finish(throwing: error)
            }
        }

        func urlSession(
            _ session: URLSession,
            task: URLSessionTask,
            didCompleteWithError error: Error?
        ) {
            // 只有出错才会走到这里；成功时上面的 didFinishDownloadingTo 已经收尾了
            if let error {
                finish(throwing: error)
            }
        }

        private func finish(throwing error: Error?) {
            guard let continuation else { return }
            self.continuation = nil
            if let error {
                continuation.resume(throwing: error)
            } else {
                continuation.resume()
            }
        }
    }
}
