import Accelerate
import Foundation
import LyromorphCore

public final class VDSPAudioAnalyzer: @unchecked Sendable {
    public let frameCount: Int
    private let sampleCount: vDSP_Length
    private let halfCount: Int
    private let fftSetup: OpaquePointer?
    private var window: [Float]
    private var windowed: [Float]
    private var magnitudes: [Float]
    private var previousMagnitudes: [Float]
    private var splitReal: [Float]
    private var splitImaginary: [Float]
    private var smoothedBass: Float = 0
    private var smoothedMid: Float = 0
    private var smoothedTreble: Float = 0
    private var smoothedRMS: Float = 0
    private var onsetEnvelope: Float = 0
    private var smoothedSpectrum: [Float] = Array(repeating: 0, count: AudioEnergySnapshot.spectrumBandCount)

    public init(frameCount: Int = 1_024) {
        precondition(frameCount >= 4 && frameCount.nonzeroBitCount == 1)
        self.frameCount = frameCount
        self.sampleCount = vDSP_Length(frameCount)
        self.halfCount = frameCount / 2
        self.fftSetup = vDSP_DFT_zrop_CreateSetup(nil, vDSP_Length(frameCount), .FORWARD)
        self.window = [Float](repeating: 0, count: frameCount)
        self.windowed = [Float](repeating: 0, count: frameCount)
        self.magnitudes = [Float](repeating: 0, count: frameCount / 2)
        self.previousMagnitudes = [Float](repeating: 0, count: frameCount / 2)
        self.splitReal = [Float](repeating: 0, count: frameCount / 2)
        self.splitImaginary = [Float](repeating: 0, count: frameCount / 2)
        vDSP_hann_window(&window, vDSP_Length(frameCount), Int32(vDSP_HANN_NORM))
    }

    public func analyze(samples: [Float], sampleRate: Double, sampledAt: TimeInterval) -> AudioEnergySnapshot {
        guard let fftSetup, sampleRate > 0 else { return .zero }
        prepareInput(samples)

        splitReal.withUnsafeMutableBufferPointer { realBuffer in
            splitImaginary.withUnsafeMutableBufferPointer { imaginaryBuffer in
                var split = DSPSplitComplex(
                    realp: realBuffer.baseAddress!,
                    imagp: imaginaryBuffer.baseAddress!
                )
                windowed.withUnsafeBufferPointer { input in
                    input.baseAddress!.withMemoryRebound(to: DSPComplex.self, capacity: halfCount) { complex in
                        vDSP_ctoz(complex, 2, &split, 1, vDSP_Length(halfCount))
                    }
                }
                vDSP_DFT_Execute(
                    fftSetup,
                    split.realp,
                    split.imagp,
                    split.realp,
                    split.imagp
                )
                vDSP_zvabs(&split, 1, &magnitudes, 1, vDSP_Length(halfCount))
            }
        }

        var rms: Float = 0
        vDSP_rmsqv(windowed, 1, &rms, sampleCount)
        let bass = bandEnergy(lower: 20, upper: 160, sampleRate: sampleRate)
        let mid = bandEnergy(lower: 160, upper: 2_000, sampleRate: sampleRate)
        let treble = bandEnergy(lower: 2_000, upper: 12_000, sampleRate: sampleRate)
        let instantOnset = onset()

        smoothedBass = smooth(smoothedBass, target: bass)
        smoothedMid = smooth(smoothedMid, target: mid)
        smoothedTreble = smooth(smoothedTreble, target: treble)
        smoothedRMS = smooth(smoothedRMS, target: min(1, rms * 1.414_213_56))
        onsetEnvelope = max(min(1, instantOnset * 12), onsetEnvelope * 0.65)
        updateSpectrumBands(sampleRate: sampleRate)

        return AudioEnergySnapshot(
            bass: smoothedBass,
            mid: smoothedMid,
            treble: smoothedTreble,
            rms: smoothedRMS,
            onsetPulse: onsetEnvelope,
            isFallbackAmbient: false,
            sampledAt: sampledAt,
            spectrumBands: smoothedSpectrum
        )
    }

    private func prepareInput(_ samples: [Float]) {
        if samples.count == frameCount {
            vDSP_vmul(samples, 1, window, 1, &windowed, 1, sampleCount)
            return
        }
        vDSP_vclr(&windowed, 1, sampleCount)
        let count = min(frameCount, samples.count)
        if count > 0 {
            let offset = frameCount - count
            samples.suffix(count).withUnsafeBufferPointer { source in
                windowed.withUnsafeMutableBufferPointer { destination in
                    vDSP_vmul(
                        source.baseAddress!, 1,
                        window, 1,
                        destination.baseAddress! + offset, 1,
                        vDSP_Length(count)
                    )
                }
            }
        }
    }

    private func bandEnergy(lower: Double, upper: Double, sampleRate: Double) -> Float {
        let binWidth = sampleRate / Double(frameCount)
        let first = max(1, Int((lower / binWidth).rounded(.up)))
        let last = min(halfCount - 1, Int((upper / binWidth).rounded(.down)))
        guard first <= last else { return 0 }
        var power: Float = 0
        magnitudes.withUnsafeBufferPointer { buffer in
            vDSP_svesq(buffer.baseAddress! + first, 1, &power, vDSP_Length(last - first + 1))
        }
        let normalized = sqrt(power) / Float(frameCount)
        return min(1, normalized * 5)
    }

    private func onset() -> Float {
        var flux: Float = 0
        for index in 0..<halfCount {
            flux += max(0, magnitudes[index] - previousMagnitudes[index])
        }
        previousMagnitudes = magnitudes
        return flux / Float(frameCount * 16)
    }

    private func updateSpectrumBands(sampleRate: Double) {
        let bandCount = AudioEnergySnapshot.spectrumBandCount
        let minFreq = 20.0
        let maxFreq = 12_000.0
        let ratio = maxFreq / minFreq
        let binWidth = sampleRate / Double(frameCount)
        for index in 0..<bandCount {
            let lower = minFreq * pow(ratio, Double(index) / Double(bandCount))
            let upper = minFreq * pow(ratio, Double(index + 1) / Double(bandCount))
            var first = max(1, Int((lower / binWidth).rounded(.up)))
            var last = min(halfCount - 1, Int((upper / binWidth).rounded(.down)))
            if first > last {
                let center = sqrt(lower * upper)
                let nearest = max(1, min(halfCount - 1, Int((center / binWidth).rounded())))
                first = nearest
                last = nearest
            }
            var power: Float = 0
            magnitudes.withUnsafeBufferPointer { buffer in
                vDSP_svesq(buffer.baseAddress! + first, 1, &power, vDSP_Length(last - first + 1))
            }
            let normalized = min(1, (sqrt(power) / Float(frameCount)) * 5)
            smoothedSpectrum[index] = smooth(smoothedSpectrum[index], target: normalized)
        }
    }

    private func smooth(_ current: Float, target: Float) -> Float {
        let coefficient: Float = target > current ? 0.35 : 0.08
        return current + (target - current) * coefficient
    }
}

public struct AmbientFallbackGenerator: Sendable {
    private var phase: Double = 0

    public init() {}

    public mutating func snapshot(at time: TimeInterval, elapsed: TimeInterval) -> AudioEnergySnapshot {
        phase += max(0, elapsed) * 0.85
        let breath = 0.5 + 0.5 * sin(phase)
        let harmonic = 0.5 + 0.5 * sin(phase * 0.47 + 1.2)
        let bands = (0..<AudioEnergySnapshot.spectrumBandCount).map { index -> Float in
            let u = Double(index) / Double(AudioEnergySnapshot.spectrumBandCount - 1)
            let tilt = 1.0 - 0.65 * u
            let ripple = 0.5 + 0.5 * sin(phase * 0.9 - u * 4.2)
            return Float(min(1, max(0, (0.06 + 0.28 * ripple * breath) * tilt)))
        }
        return AudioEnergySnapshot(
            bass: Float(0.16 + 0.28 * breath),
            mid: Float(0.08 + 0.18 * harmonic),
            treble: Float(0.03 + 0.07 * (1 - breath)),
            rms: Float(0.12 + 0.2 * breath),
            onsetPulse: 0,
            isFallbackAmbient: true,
            sampledAt: time,
            spectrumBands: bands
        )
    }
}
