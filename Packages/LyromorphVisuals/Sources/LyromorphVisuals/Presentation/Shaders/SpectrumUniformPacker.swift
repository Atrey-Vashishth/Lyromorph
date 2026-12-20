import Foundation
import simd
import LyromorphCore

public enum SpectrumUniformPacker {
    public typealias BandTuple = (
        SIMD4<Float>, SIMD4<Float>, SIMD4<Float>, SIMD4<Float>,
        SIMD4<Float>, SIMD4<Float>, SIMD4<Float>, SIMD4<Float>
    )

    public static func pack(bands: [Float]) -> [Float] {
        var out = Array(repeating: Float(0), count: AudioEnergySnapshot.spectrumBandCount)
        let count = min(AudioEnergySnapshot.spectrumBandCount, bands.count)
        for i in 0..<count {
            let value = bands[i]
            out[i] = value.isFinite ? min(1, max(0, value)) : 0
        }
        return out
    }

    public static func packTuple(bands: [Float]) -> BandTuple {
        let p = pack(bands: bands)
        return (
            SIMD4<Float>(p[0], p[1], p[2], p[3]),
            SIMD4<Float>(p[4], p[5], p[6], p[7]),
            SIMD4<Float>(p[8], p[9], p[10], p[11]),
            SIMD4<Float>(p[12], p[13], p[14], p[15]),
            SIMD4<Float>(p[16], p[17], p[18], p[19]),
            SIMD4<Float>(p[20], p[21], p[22], p[23]),
            SIMD4<Float>(p[24], p[25], p[26], p[27]),
            SIMD4<Float>(p[28], p[29], p[30], p[31])
        )
    }
}

public struct AuroraTerrainUniforms: Sendable {
    public var viewportSize = SIMD2<Float>(1_440, 900)
    public var time: Float = 0
    public var bass: Float = 0
    public var mid: Float = 0
    public var treble: Float = 0
    public var rms: Float = 0
    public var onset: Float = 0
    public var primary = SIMD4<Float>(0.3, 0.6, 1, 1)
    public var accent = SIMD4<Float>(0.8, 0.3, 0.9, 1)
    public var background = SIMD4<Float>(0.02, 0.03, 0.06, 1)

    public init() {}
}

public struct VoxelSpectrumUniforms: Sendable {
    public var viewportSize = SIMD2<Float>(1_440, 900)
    public var time: Float = 0
    public var bass: Float = 0
    public var columns: UInt32 = 32
    public var rows: UInt32 = 16
    public var onset: Float = 0
    public var padding: Float = 0
    public var primary = SIMD4<Float>(0.25, 0.55, 1, 1)
    public var accent = SIMD4<Float>(0.7, 0.35, 1, 1)
    public var highlight = SIMD4<Float>(1, 0.9, 0.6, 1)
    public var bands: SpectrumUniformPacker.BandTuple = (
        .zero, .zero, .zero, .zero, .zero, .zero, .zero, .zero
    )

    public init() {}
}

public struct RidgelineWavesUniforms: Sendable {
    public var viewportSize = SIMD2<Float>(1_440, 900)
    public var time: Float = 0
    public var bass: Float = 0
    public var rms: Float = 0
    public var ridgeCount: UInt32 = 12
    public var padding = SIMD2<Float>.zero
    public var strokeColor = SIMD4<Float>(1, 1, 1, 1)
    public var bands: SpectrumUniformPacker.BandTuple = (
        .zero, .zero, .zero, .zero, .zero, .zero, .zero, .zero
    )

    public init() {}
}

public struct FisheyeBlurUniforms: Sendable {
    public static let maximumBlurSamples = 12

    public var quadRect = SIMD4<Float>(0, 0, 1, 1)
    public var texelSize = SIMD2<Float>(1.0 / 512.0, 1.0 / 512.0)
    public var blurRadius: Float = 0
    public var sampleCount: UInt32 = 12
    public var tint = SIMD4<Float>(1, 1, 1, 1)

    public init(
        quadRect: SIMD4<Float> = SIMD4<Float>(0, 0, 1, 1),
        texelSize: SIMD2<Float> = SIMD2<Float>(1.0 / 512.0, 1.0 / 512.0),
        blurRadius: Float = 0,
        sampleCount: UInt32 = 12,
        tint: SIMD4<Float> = SIMD4<Float>(1, 1, 1, 1)
    ) {
        self.quadRect = quadRect
        self.texelSize = texelSize
        self.blurRadius = blurRadius.isFinite ? max(0, blurRadius) : 0
        self.sampleCount = min(UInt32(Self.maximumBlurSamples), max(1, sampleCount))
        self.tint = tint
    }
}
