import Foundation

public struct FisheyeSpringSample: Equatable, Sendable {
    public let scale: Double
    public let depthOffset: Double
    public let blurRadius: Double
}

public enum FisheyeSpringEngine {
    public static let maxBlurRadius: Double = 6.0

    public static func sample(
        normalizedX: Double,
        revealProgress: Double,
        playbackPosition: TimeInterval,
        wordStart: TimeInterval,
        allowsMotion: Bool
    ) -> FisheyeSpringSample {
        guard allowsMotion,
              normalizedX.isFinite,
              revealProgress.isFinite,
              playbackPosition.isFinite,
              wordStart.isFinite else {
            return FisheyeSpringSample(scale: 1.0, depthOffset: 0.0, blurRadius: 0.0)
        }

        let age = max(0.0, playbackPosition - wordStart)
        let clampedX = min(1.0, max(-1.0, normalizedX))
        let clampedReveal = min(1.0, max(0.0, revealProgress))

        // Critically/slightly underdamped analytical spring impulse — pure function of playbackPosition
        let damping = exp(-6.2 * age)
        let overshoot = sin(age * 16.0) * damping * 0.14
        let lensFocus = 1.0 - abs(clampedX)
        let scale = max(0.72, 0.94 + lensFocus * 0.34 + overshoot)
        let depthOffset = (1.0 - clampedReveal) * 26.0 + overshoot * 14.0
        let edgeBlur = abs(clampedX) * (1.0 - clampedReveal) * maxBlurRadius
        let settledBlur = clampedReveal >= 0.99 && abs(clampedX) < 0.05 ? 0.0 : edgeBlur

        return FisheyeSpringSample(
            scale: scale,
            depthOffset: depthOffset,
            blurRadius: min(maxBlurRadius, max(0.0, settledBlur))
        )
    }
}
