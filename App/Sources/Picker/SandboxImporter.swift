import Foundation

/// 把外部文件（系统选择器给的临时文件 / security-scoped 文件）拷进 App 沙盒。
///
/// iOS 沙盒不能往任意目录写，媒体统一落在 `Application Support/media`。
enum SandboxImporter {
    /// 沙盒内的媒体目录：Application Support/media
    static func mediaDirectory() throws -> URL {
        let base = try FileManager.default.url(
            for: .applicationSupportDirectory,
            in: .userDomainMask,
            appropriateFor: nil,
            create: true
        )
        let dir = base.appendingPathComponent("media", isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    /// 把一个外部文件拷进沙盒目录，返回沙盒内的 URL。
    /// 同名文件自动加序号，不覆盖。
    ///
    /// - Parameters:
    ///   - url: 外部文件（PHPicker 的临时文件 / UIDocumentPicker 的 security-scoped 文件）
    ///   - dir: 沙盒内的目标目录
    ///   - preferredExtension: 源文件**没有扩展名**时用的兜底扩展名（例如从 UTI 推出来的 `mp4`）。
    ///     源文件自带扩展名时忽略此参数。
    /// - Note: security-scoped URL（`UIDocumentPicker` 给的）必须成对
    ///   `startAccessingSecurityScopedResource()` / `stopAccessingSecurityScopedResource()`，
    ///   这里已经在拷贝期间持有访问权。
    static func importFile(
        from url: URL,
        into dir: URL,
        preferredExtension: String? = nil
    ) throws -> URL {
        let needsScope = url.startAccessingSecurityScopedResource()
        defer { if needsScope { url.stopAccessingSecurityScopedResource() } }
        return try copyIntoSandbox(from: url, into: dir, preferredExtension: preferredExtension)
    }

    /// 拷贝到沙盒，**不**管理 security scope —— 调用方已经持有访问权时用这个。
    static func copyIntoSandbox(
        from url: URL,
        into dir: URL,
        preferredExtension: String? = nil
    ) throws -> URL {
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)

        let sourceExt = url.pathExtension
        let ext = sourceExt.isEmpty ? (preferredExtension ?? "") : sourceExt
        let base = url.deletingPathExtension().lastPathComponent
        var candidate = dir.appendingPathComponent(ext.isEmpty ? base : "\(base).\(ext)")
        var n = 1
        while FileManager.default.fileExists(atPath: candidate.path) {
            candidate = dir.appendingPathComponent(
                ext.isEmpty ? "\(base)-\(n)" : "\(base)-\(n).\(ext)"
            )
            n += 1
        }
        try FileManager.default.copyItem(at: url, to: candidate)
        return candidate
    }
}
