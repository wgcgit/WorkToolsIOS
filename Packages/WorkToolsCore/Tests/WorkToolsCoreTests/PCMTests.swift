import XCTest
@testable import WorkToolsCore

final class PCMTests: XCTestCase {
    func testDuration() {
        let pcm = PCM(sampleRate: 16000, samples: [Float](repeating: 0, count: 16000))
        XCTAssertEqual(pcm.durationSeconds(), 1.0, accuracy: 0.0001)
    }

    func testSlice() {
        let samples = (0..<16000).map { Float($0) / 16000 }
        let pcm = PCM(sampleRate: 16000, samples: samples)
        let cut = pcm.slice(fromMs: 500, toMs: 1000)
        XCTAssertEqual(cut.samples.count, 8000)
        XCTAssertEqual(Double(cut.samples.first ?? 0), 8000.0 / 16000, accuracy: 0.0001)
    }

    func testSliceClamps() {
        let pcm = PCM(sampleRate: 16000, samples: [Float](repeating: 0, count: 1600))
        let cut = pcm.slice(fromMs: 0, toMs: 99999)
        XCTAssertEqual(cut.samples.count, 1600)
    }
}
