import XCTest
@testable import LyromorphAudio
import LyromorphCore

final class AudioAnalyzerTests: XCTestCase {
    private let sampleRate = 48_000.0
    private let frameCount = 1_024

    func test80HzSineProducesDominantBassEnergy() {
        let snapshot = analyzeSine(frequency: 80)
        XCTAssertGreaterThan(snapshot.bass, 0.2)
        XCTAssertGreaterThan(snapshot.bass, snapshot.mid)
        XCTAssertGreaterThan(snapshot.bass, snapshot.treble)
        XCTAssertFalse(snapshot.isFallbackAmbient)
    }

    func test1kHzSineProducesDominantMidEnergy() {
        let snapshot = analyzeSine(frequency: 1_000)
        XCTAssertGreaterThan(snapshot.mid, 0.2)
        XCTAssertGreaterThan(snapshot.mid, snapshot.bass)
        XCTAssertGreaterThan(snapshot.mid, snapshot.treble)
    }

    func test6kHzSineProducesDominantTrebleEnergy() {
        let snapshot = analyzeSine(frequency: 6_000)
        XCTAssertGreaterThan(snapshot.treble, 0.2)
        XCTAssertGreaterThan(snapshot.treble, snapshot.bass)
        XCTAssertGreaterThan(snapshot.treble, snapshot.mid)
    }

    func testAmbientFallbackIsSmoothAndMarked() {
        var fallback = AmbientFallbackGenerator()
        let first = fallback.snapshot(at: 10, elapsed: 1.0 / 60)
        let second = fallback.snapshot(at: 10 + 1.0 / 60, elapsed: 1.0 / 60)
        XCTAssertTrue(first.isFallbackAmbient)
        XCTAssertEqual(first.onsetPulse, 0)
        XCTAssertLessThan(abs(second.bass - first.bass), 0.02)
        XCTAssertNotEqual(first.bass, second.bass)
        XCTAssertEqual(first.spectrumBands.count, 32)
        XCTAssertTrue(first.spectrumBands.allSatisfy { $0.isFinite && $0 >= 0 && $0 <= 1 })
        XCTAssertGreaterThan(first.spectrumBands.max() ?? 0, 0)
    }

    func testSpectrumBandsTrackLowMidHighFrequencies() {
        let low = analyzeSine(frequency: 80)
        let mid = analyzeSine(frequency: 1_000)
        let high = analyzeSine(frequency: 6_000)

        for snapshot in [low, mid, high] {
            XCTAssertEqual(snapshot.spectrumBands.count, 32)
            XCTAssertTrue(snapshot.spectrumBands.allSatisfy { $0.isFinite && $0 >= 0 && $0 <= 1 })
        }

        let lowPeak = low.spectrumBands.enumerated().max(by: { $0.element < $1.element })?.offset ?? -1
        let midPeak = mid.spectrumBands.enumerated().max(by: { $0.element < $1.element })?.offset ?? -1
        let highPeak = high.spectrumBands.enumerated().max(by: { $0.element < $1.element })?.offset ?? -1

        XCTAssertLessThan(lowPeak, midPeak)
        XCTAssertLessThan(midPeak, highPeak)
    }

    func testAudioEngineStartsWithUnknownCapturePermission() {
        let engine = AudioAnalysisEngine()
        XCTAssertEqual(engine.capturePermission, .unknown)
        engine.stop()
    }

    func testAudioFrameCountsRejectInvalidMetadata() {
        XCTAssertEqual(MusicProcessTap.interleavedFrameCount(byteSize: 1_024, channelCount: 0), 0)
        XCTAssertEqual(MusicProcessTap.interleavedFrameCount(byteSize: 1_024, channelCount: 2), 128)
        XCTAssertEqual(MusicProcessTap.planarFrameCount(leftByteSize: 1_024, rightByteSize: 64), 16)
        XCTAssertEqual(MusicProcessTap.planarFrameCount(leftByteSize: 64, rightByteSize: 1_024), 16)
    }

    private func analyzeSine(frequency: Double) -> AudioEnergySnapshot {
        let samples = (0..<frameCount).map { index in
            Float(sin(2 * Double.pi * frequency * Double(index) / sampleRate))
        }
        let analyzer = VDSPAudioAnalyzer(frameCount: frameCount)
        return analyzer.analyze(samples: samples, sampleRate: sampleRate, sampledAt: 1)
    }
}
