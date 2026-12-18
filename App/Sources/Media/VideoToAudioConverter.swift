import AVFoundation
import CoreMedia
import WorkToolsCore

enum VideoToAudioConverter {
    enum ConvertError: LocalizedError {
        case cannotReadTrack
        case cannotCreateWriter

        var errorDescription: String? {
            switch self {
            case .cannotReadTrack: return "这个文件里没有音轨"
            case .cannotCreateWriter: return "无法创建音频文件"
            }
        }
    }

    /// 输出目录：Documents/转换结果/（设计规格 4.3）。
    ///
    /// 不复用 `PDFService.exportsDirectory()`（Application Support/exports）：
    /// 视频转音频有自己的输出目录，用户在「文件」App 里一眼能认出来。
    static func exportsDirectory() throws -> URL {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        let dir = docs.appendingPathComponent("转换结果", isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    /// 重名不覆盖：name.m4a 存在就试 name_1.m4a、name_2.m4a…（上限 10000）。
    ///
    /// 跟 Mac 版 `electron/lib/paths.js` 的 `uniqueOutputPath` 规则一致。
    static func uniqueOutputURL(in dir: URL, stem: String, ext: String) throws -> URL {
        let fm = FileManager.default
        var candidate = dir.appendingPathComponent(stem + ext)
        if !fm.fileExists(atPath: candidate.path) { return candidate }
        var i = 1
        while i < 10000 {
            candidate = dir.appendingPathComponent("\(stem)_\(i)\(ext)")
            if !fm.fileExists(atPath: candidate.path) { return candidate }
            i += 1
        }
        throw NSError(domain: "VideoToAudio", code: 3,
                      userInfo: [NSLocalizedDescriptionKey: "无法为输出找到可用的文件名"])
    }

    /// 码率（bps），按音质档。跟 `convert` 里写给 Writer 的保持一致。
    static func bitRate(for quality: AudioQuality) -> Int {
        quality == .high ? 192_000 : 64_000
    }

    /// 目标采样率（Hz）。
    static func sampleRate(for quality: AudioQuality) -> Double {
        quality == .high ? 44_100 : 16_000
    }

    /// 目标声道数。
    static func channels(for quality: AudioQuality) -> Int {
        quality == .high ? 2 : 1
    }

    /// 预计输出体积（字节）：码率 × 时长。
    ///
    /// AAC 实际码率会有波动，这里只做「大概多大」的估算，
    /// 跟 Mac 版 `estimateSize()` 是同一个算法。
    static func estimatedSizeBytes(duration: Double, quality: AudioQuality) -> Int {
        guard duration > 0 else { return 0 }
        return Int(Double(bitRate(for: quality)) / 8.0 * duration)
    }

    /// 从视频里抽音轨，按质量档输出 m4a（AAC）。
    ///
    /// 用 **AVAssetReader + AVAssetWriter** 而不是 `AVAssetExportSession`：
    /// 后者的采样率/码率由 preset 决定，**没法按音质档调**
    /// （`AVAssetExportPresetAppleM4A` 固定一套参数），
    /// 而「标准 16 kHz 单声道 64 kbps / 高音质 44.1 kHz 立体声 192 kbps」
    /// 正是设置页里用户能选的东西。
    ///
    /// 流程：Reader 按目标格式吐 PCM 的 CMSampleBuffer → 直接喂给
    /// Writer 的 AAC 输入 → 落盘成 m4a。
    ///
    /// - Important: 这是**阻塞**调用（内部有信号量），
    ///   务必放到后台线程跑，不要在主线程直接调。
    static func convert(videoURL: URL, quality: AudioQuality, outputURL: URL) throws -> URL {
        let asset = AVURLAsset(url: videoURL)
        guard let track = asset.tracks(withMediaType: .audio).first else {
            throw ConvertError.cannotReadTrack
        }

        let sampleRate = VideoToAudioConverter.sampleRate(for: quality)
        let channels = VideoToAudioConverter.channels(for: quality)
        let bitRate = VideoToAudioConverter.bitRate(for: quality)

        // 输出文件要是已存在（重名时 uniqueOutputURL 已经避开了，这里是兜底）
        try? FileManager.default.removeItem(at: outputURL)

        // MARK: - 读

        let reader = try AVAssetReader(asset: asset)
        let readerOutput = AVAssetReaderTrackOutput(
            track: track,
            outputSettings: [
                AVFormatIDKey: kAudioFormatLinearPCM,
                AVSampleRateKey: sampleRate,
                AVNumberOfChannelsKey: channels,
                AVLinearPCMBitDepthKey: 16,
                AVLinearPCMIsFloatKey: false,
                AVLinearPCMIsBigEndianKey: false,
                AVLinearPCMIsNonInterleaved: false,
            ]
        )
        guard reader.canAdd(readerOutput) else { throw ConvertError.cannotReadTrack }
        reader.add(readerOutput)

        guard reader.startReading() else {
            throw reader.error ?? ConvertError.cannotReadTrack
        }

        // 先取第一个 buffer：Writer 的 AAC 输入要按它的**实际** PCM 格式
        // （采样率 / 声道数）对齐，否则 append 会因为格式不匹配失败。
        // 有些系统版本不一定照 outputSettings 重采样，这时拿到的是源格式，
        // 按源格式配置 Writer 一样能出合法文件。
        guard let firstBuffer = readerOutput.copyNextSampleBuffer() else {
            reader.cancelReading()
            throw ConvertError.cannotReadTrack
        }
        let pcm = PCMFormat.of(firstBuffer)

        // MARK: - 写

        let writer = try AVAssetWriter(outputURL: outputURL, fileType: .m4a)
        // `sourceFormatHint` 只能在初始化时传 —— 它是只读属性，
        // 赋值得用三参数的 init（`init(mediaType:outputSettings:sourceFormatHint:)`）。
        // 告诉 Writer 进来的 PCM 长什么样，编码器才知道该怎么收。
        let writerInput = AVAssetWriterInput(
            mediaType: .audio,
            outputSettings: [
                AVFormatIDKey: Int(kAudioFormatMPEG4AAC),
                AVSampleRateKey: pcm.sampleRate,
                AVNumberOfChannelsKey: pcm.channels,
                AVEncoderBitRateKey: bitRate,
            ],
            sourceFormatHint: pcm.description
        )
        writerInput.expectsMediaDataInRealTime = false
        guard writer.canAdd(writerInput) else { throw ConvertError.cannotCreateWriter }
        writer.add(writerInput)

        guard writer.startWriting() else {
            throw writer.error ?? ConvertError.cannotCreateWriter
        }
        // 会话起点必须 <= 第一个 buffer 的时间戳，否则第一个 buffer 就被拒了。
        let start = firstBuffer.presentationTimeStamp
        writer.startSession(atSourceTime: start.isValid ? start : .zero)

        // MARK: - 泵数据

        let done = DispatchSemaphore(value: 0)
        let queue = DispatchQueue(label: "video-to-audio")
        let pending = PendingBuffer(firstBuffer)
        let gate = FinishGate()

        writerInput.requestMediaDataWhenReady(on: queue) {
            while writerInput.isReadyForMoreMediaData {
                guard let buffer = pending.take() ?? readerOutput.copyNextSampleBuffer() else {
                    // 读到头了：标记输入结束，唤醒调用方去收尾。
                    gate.finish(writerInput)
                    done.signal()
                    return
                }
                if !writerInput.append(buffer) {
                    // 写失败：原因在 writer.error 里，状态检查阶段会抛出来。
                    gate.finish(writerInput)
                    done.signal()
                    return
                }
            }
        }

        // 等泵数据跑完。writer 中途挂掉的话 requestMediaDataWhenReady 不会再回调，
        // 光等信号量会永远卡住 —— 所以这里带超时 + 轮询 writer 状态。
        let deadline = Date().addingTimeInterval(3600)
        while done.wait(timeout: .now() + 0.2) == .timedOut {
            if writer.status == .failed { break }
            if Date() >= deadline { break }
        }

        // 收尾。注意顺序：writer 在 finishWriting 之前一直是 .writing，
        // 只有收尾之后才会变成 .completed（或者 .failed）。
        gate.finish(writerInput)
        let finishSemaphore = DispatchSemaphore(value: 0)
        writer.finishWriting(completionHandler: { finishSemaphore.signal() })
        finishSemaphore.wait()

        guard reader.status != .failed else {
            throw reader.error ?? ConvertError.cannotReadTrack
        }
        guard writer.status == .completed else {
            throw writer.error ?? ConvertError.cannotCreateWriter
        }
        return outputURL
    }

    /// PCM 缓冲的格式信息。
    private struct PCMFormat {
        let sampleRate: Double
        let channels: Int
        let description: CMFormatDescription?

        /// 从 sample buffer 的 format description 里读实际格式。
        static func of(_ buffer: CMSampleBuffer) -> PCMFormat {
            let description = CMSampleBufferGetFormatDescription(buffer)
            var sampleRate = 44_100.0
            var channels = 2
            if let description,
               let basic = CMAudioFormatDescriptionGetStreamBasicDescription(description) {
                if basic.pointee.mSampleRate > 0 {
                    sampleRate = basic.pointee.mSampleRate
                }
                if basic.pointee.mChannelsPerFrame > 0 {
                    channels = Int(basic.pointee.mChannelsPerFrame)
                }
            }
            return PCMFormat(sampleRate: sampleRate, channels: channels, description: description)
        }
    }

    /// 保证 `markAsFinished()` 只被调用一次。
    ///
    /// 回调里会调一次，收尾前又会兜底调一次；
    /// 重复调用 `markAsFinished()` 虽然不出错，但语义上不对，
    /// 而且和 `finishWriting()` 的时序容易打架，所以这里加个闸门。
    private final class FinishGate: @unchecked Sendable {
        private var finished = false
        private let lock = NSLock()

        func finish(_ input: AVAssetWriterInput) {
            lock.lock()
            let shouldFinish = !finished
            finished = true
            lock.unlock()
            if shouldFinish {
                input.markAsFinished()
            }
        }
    }

    /// 跨线程传递「第一个 buffer」。
    ///
    /// `requestMediaDataWhenReady` 的回调可能被调用多次，
    /// 所以第一个 buffer 不能写成回调里的局部变量（每次调用都会重新置位，
    /// 第一个 buffer 就被重复 append 了）。放在一个盒子里只取一次。
    private final class PendingBuffer: @unchecked Sendable {
        private var buffer: CMSampleBuffer?
        private let lock = NSLock()

        init(_ buffer: CMSampleBuffer) {
            self.buffer = buffer
        }

        func take() -> CMSampleBuffer? {
            lock.lock()
            defer { lock.unlock() }
            let result = buffer
            buffer = nil
            return result
        }
    }
}
