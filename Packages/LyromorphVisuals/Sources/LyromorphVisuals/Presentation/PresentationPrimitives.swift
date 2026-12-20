import Foundation
import LyromorphCore

public enum PresentationPrimitives {
    public static func progress(
        position: TimeInterval,
        start: TimeInterval,
        end: TimeInterval
    ) -> Double {
        guard position.isFinite, start.isFinite, end.isFinite else { return 0 }
        guard end > start else { return position >= start ? 1 : 0 }
        return min(1, max(0, (position - start) / (end - start)))
    }

    public static func fontSize(
        viewport: ViewportSize,
        characterCount: Int,
        widthFactor: Double,
        maximum: Double,
        verticalScale: Double = 1,
        heightFraction: Double = 0.82,
        typography: TypographySettings = TypographySettings()
    ) -> Double {
        guard viewport.width.isFinite, viewport.height.isFinite,
              viewport.width > 0, viewport.height > 0,
              widthFactor.isFinite, widthFactor > 0,
              maximum.isFinite, maximum > 0,
              verticalScale.isFinite, verticalScale > 0,
              heightFraction.isFinite, heightFraction > 0 else {
            return 1
        }
        let widthFit = viewport.width * widthFactor / Double(max(1, characterCount))
        let heightFit = viewport.height * heightFraction / verticalScale
        let baseFit = min(maximum, widthFit, heightFit)
        let clampedScale = TypographySettings(font: typography.font, textScale: typography.textScale).textScale
        return min(baseFit * clampedScale, widthFit, heightFit)
    }

    public static func stableUnit(seed: String) -> Double {
        var hash: UInt64 = 14_695_981_039_346_656_037
        for byte in seed.utf8 {
            hash ^= UInt64(byte)
            hash = hash &* 1_099_511_628_211
        }
        return Double(hash >> 11) / Double(UInt64(1) << 53)
    }
}
