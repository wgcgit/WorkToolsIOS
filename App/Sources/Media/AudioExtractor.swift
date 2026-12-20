import AVFoundation
import CoreMedia
import WorkToolsCore

/// 从音视频文件里抽出音频，转成 16 kHz 单声道 PCM。
///
/// 16 kHz / 单声道是下游 ASR（SenseVoice + Silero VAD）的硬要求，
/// 所以这里一步到位把采样率和声道数都降好。
enum AudioExtractor {
    enum ExtractError: LocalizedError {
        case noAudioTrack
        case conversionFailed

        var errorDescription: String? {
            switch self {
            case .noAudioTrack: return "这个文件里没有音轨"
            case .conversionFailed: return "音频转换失败"
            }
        }
    }

    /// 目标采样率（Hz）。
    static let targetSampleRate = 16_000

    /// 抽出音频并转成 16 kHz 单声道 PCM。
    static func extract16kMono(from url: URL) async throws -> PCM {
        let asset = AVURLAsset(url: url)
        // `await asset.loadTracks(withMediaType:)` 是 iOS 16 才有的异步 API；
        // iOS 14/15 用同步的 `tracks(withMediaType:)`（iOS 16 起标记 deprecated，
        // 但功能不变）。这里只读元数据，不阻塞。
        guard let track = asset.tracks(withMediaType: .audio).first else {
            throw ExtractError.noAudioTrack
        }

        // 读盘 + 解码是阻塞操作，放后台队列，别卡住调用方。
        let box = AssetBox(asset: asset, track: track)
        return try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<PCM, Error>) in
            DispatchQueue.global(qos: .userInitiated).async {
                do {
                    continuation.resume(returning: try readMono16k(asset: box.asset, track: box.track))
                } catch {
                    continuation.resume(throwing: error)
                }
            }
        }
    }

    /// AVAsset / AVAssetTrack 不是 Sendable，但读音频期间只读不改，
    /// 包一层方便丢进后台队列。
    private struct AssetBox: @unchecked Sendable {
        let asset: AVAsset
        let track: AVAssetTrack
    }

    // MARK: - 读 PCM

    /// 用 AVAssetReader 把音轨读成 16 kHz 单声道。
    ///
    /// `AVAssetReaderTrackOutput` 的 `outputSettings` 会做解码 + 重采样 + 降混，
    /// 直接把 44.1 kHz 立体声变成 16 kHz 单声道 16 bit PCM。
    /// 万一某些 OS 版本不照 `outputSettings` 转，读完按实际格式再兜底降一次，
    /// 免得把 44.1 kHz 的采样标成 16 kHz 喂给下游。
    private static func readMono16k(asset: AVAsset, track: AVAssetTrack) throws -> PCM {
        let reader = try AVAssetReader(asset: asset)
        let output = AVAssetReaderTrackOutput(
            track: track,
            outputSettings: [
                AVFormatIDKey: kAudioFormatLinearPCM,
                AVSampleRateKey: Double(targetSampleRate),
                AVNumberOfChannelsKey: 1,
                AVLinearPCMBitDepthKey: 16,
                AVLinearPCMIsFloatKey: false,
                AVLinearPCMIsBigEndianKey: false,
                AVLinearPCMIsNonInterleaved: false,
            ]
        )
        output.alwaysCopiesSampleData = false
        guard reader.canAdd(output) else { throw ExtractError.conversionFailed }
        reader.add(output)
        guard reader.startReading() else { throw ExtractError.conversionFailed }

        // reader 实际给回来的格式（用来兜底降混 / 重采样）。
        var actualRate = Double(targetSampleRate)
        var actualChannels = 1
        var bytesPerSample = 2
        var isFloat = false
        var formatResolved = false

        var samples: [Float] = []
        while reader.status == .reading {
            guard let buffer = output.copyNextSampleBuffer() else { break }

            if !formatResolved {
                formatResolved = true
                if let description = CMSampleBufferGetFormatDescription(buffer),
                   let streamFormat = CMAudioFormatDescriptionGetStreamBasicDescription(description) {
                    let flags = streamFormat.pointee.mFormatFlags
                    if streamFormat.pointee.mSampleRate > 0 {
                        actualRate = streamFormat.pointee.mSampleRate
                    }
                    if streamFormat.pointee.mChannelsPerFrame > 0 {
                        actualChannels = Int(streamFormat.pointee.mChannelsPerFrame)
                    }
                    if streamFormat.pointee.mBitsPerChannel > 0 {
                        bytesPerSample = Int(streamFormat.pointee.mBitsPerChannel) / 8
                    }
                    isFloat = (flags & kAudioFormatFlagIsFloat) != 0
                }
            }

            guard let blockBuffer = CMSampleBufferGetDataBuffer(buffer) else { continue }
            samples.append(contentsOf: decode(blockBuffer, bytesPerSample: bytesPerSample, isFloat: isFloat))
        }

        guard reader.status == .completed else { throw ExtractError.conversionFailed }

        // 兜底：reader 要是照原格式吐了，这里自己降混 + 重采样。
        let mono = downmix(samples, channels: actualChannels)
        let resampled = resample(mono, from: actualRate, to: Double(targetSampleRate))

        return PCM(sampleRate: targetSampleRate, samples: resampled)
    }

    /// 把一个 CMBlockBuffer 里的 PCM 字节解成 [-1, 1] 的浮点采样（交错顺序）。
    ///
    /// 16 bit 整数按小端解；32 bit 浮点直接取值。
    private static func decode(
        _ blockBuffer: CMBlockBuffer,
        bytesPerSample: Int,
        isFloat: Bool
    ) -> [Float] {
        guard bytesPerSample == 2 || bytesPerSample == 4 else { return [] }

        let totalLength = CMBlockBufferGetDataLength(blockBuffer)
        guard totalLength >= bytesPerSample else { return [] }

        var result: [Float] = []
        result.reserveCapacity(totalLength / bytesPerSample)

        // CMBlockBuffer 可能是多块不连续内存拼成的，一段一段解。
        var offset = 0
        while offset < totalLength {
            var lengthAtOffset = 0
            var dataPointer: UnsafeMutablePointer<Int8>?
            let status = CMBlockBufferGetDataPointer(
                blockBuffer,
                atOffset: offset,
                lengthAtOffsetOut: &lengthAtOffset,
                totalLengthOut: nil,
                dataPointerOut: &dataPointer
            )
            guard status == kCMBlockBufferNoErr, let pointer = dataPointer, lengthAtOffset > 0 else { break }

            let count = lengthAtOffset / bytesPerSample
            for index in 0..<count {
                result.append(sample(from: pointer, index: index, bytesPerSample: bytesPerSample, isFloat: isFloat))
            }
            offset += lengthAtOffset
        }

        return result
    }

    /// 取第 index 个采样（小端序），归一化到 -1 ~ 1。
    private static func sample(
        from pointer: UnsafeMutablePointer<Int8>,
        index: Int,
        bytesPerSample: Int,
        isFloat: Bool
    ) -> Float {
        let base = pointer.advanced(by: index * bytesPerSample)
        if isFloat {
            let bits = UInt32(UInt8(bitPattern: base[0]))
                | (UInt32(UInt8(bitPattern: base[1])) << 8)
                | (UInt32(UInt8(bitPattern: base[2])) << 16)
                | (UInt32(UInt8(bitPattern: base[3])) << 24)
            return Float(bitPattern: bits)
        }
        if bytesPerSample == 4 {
            // 32 bit 有符号整数。
            let bits = UInt32(UInt8(bitPattern: base[0]))
                | (UInt32(UInt8(bitPattern: base[1])) << 8)
                | (UInt32(UInt8(bitPattern: base[2])) << 16)
                | (UInt32(UInt8(bitPattern: base[3])) << 24)
            return Float(Int32(bitPattern: bits)) / 2147483648.0
        }
        let raw = UInt16(UInt8(bitPattern: base[0])) | (UInt16(UInt8(bitPattern: base[1])) << 8)
        let value = Int16(bitPattern: raw)
        return Float(value) / 32768.0
    }

    // MARK: - 兜底的降混 / 重采样

    /// 多声道取平均变成单声道。
    private static func downmix(_ samples: [Float], channels: Int) -> [Float] {
        guard channels > 1, !samples.isEmpty else { return samples }
        let frames = samples.count / channels
        var mono = [Float](repeating: 0, count: frames)
        for frame in 0..<frames {
            var sum: Float = 0
            for channel in 0..<channels {
                sum += samples[frame * channels + channel]
            }
            mono[frame] = sum / Float(channels)
        }
        return mono
    }

    /// 重采样到目标采样率。
    ///
    /// 降采样用区间平均（相当于一个盒式低通，抑制混叠）；
    /// 升采样用线性插值。
    private static func resample(_ samples: [Float], from sourceRate: Double, to targetRate: Double) -> [Float] {
        guard sourceRate > 0, targetRate > 0, !samples.isEmpty else { return samples }
        guard abs(sourceRate - targetRate) > 0.5 else { return samples }

        let ratio = sourceRate / targetRate  // 一个输出采样对应多少个输入采样
        let outputCount = max(1, Int((Double(samples.count) / ratio).rounded()))
        var output = [Float](repeating: 0, count: outputCount)

        if ratio < 1 {
            // 升采样：线性插值。
            for i in 0..<outputCount {
                let position = Double(i) * ratio
                let index = Int(position.rounded(.down))
                let fraction = Float(position - Double(index))
                let lower = samples[min(index, samples.count - 1)]
                let upper = samples[min(index + 1, samples.count - 1)]
                output[i] = lower + (upper - lower) * fraction
            }
            return output
        }

        // 降采样：区间平均。
        for i in 0..<outputCount {
            let start = Double(i) * ratio
            let end = start + ratio
            let first = Int(start.rounded(.down))
            let last = min(Int(end.rounded(.up)), samples.count)
            guard first < last else { continue }
            var sum: Float = 0
            var weight: Float = 0
            for j in first..<last {
                let sampleStart = Double(j)
                let sampleEnd = Double(j) + 1
                let overlap = min(end, sampleEnd) - max(start, sampleStart)
                if overlap > 0 {
                    sum += samples[j] * Float(overlap)
                    weight += Float(overlap)
                }
            }
            output[i] = weight > 0 ? sum / weight : 0
        }
        return output
    }
}
