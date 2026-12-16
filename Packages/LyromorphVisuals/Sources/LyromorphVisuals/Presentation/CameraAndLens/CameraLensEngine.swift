import CoreGraphics
import Foundation
import LyromorphCore

enum CameraLensEngine {
    static func fisheyeOffset(
        normalizedX: Double,
        normalizedY: Double,
        viewport: ViewportSize
    ) -> CGPoint {
        let minimumDimension = min(viewport.width, viewport.height)
        guard minimumDimension > 0 else { return .zero }

        let x = boundedNormalized(normalizedX)
        let y = boundedNormalized(normalizedY)
        let projected = CGPoint(
            x: x * minimumDimension * 0.45,
            y: y * minimumDimension * 0.45
        )
        let length = hypot(projected.x, projected.y)
        guard length > 0 else { return .zero }

        let scale = min(1, 0.65 * minimumDimension / length)
        return CGPoint(x: projected.x * scale, y: projected.y * scale)
    }

    static func travel(progress: Double, distance: Double) -> Double {
        guard distance.isFinite else { return 0 }
        return distance * (1 - boundedProgress(progress))
    }

    static func focusScale(progress: Double) -> Double {
        0.8 + boundedProgress(progress) * 0.2
    }

    static func orbitPoint(
        angle: Double,
        radius: Double,
        viewport: ViewportSize
    ) -> CGPoint {
        let angle = angle.isFinite ? angle : 0
        let radius = radius.isFinite ? max(0, radius) : 0
        let center = CGPoint(x: viewport.width / 2, y: viewport.height / 2)
        let point = CGPoint(
            x: center.x + cos(angle) * radius,
            y: center.y + sin(angle) * radius
        )
        return CGPoint(
            x: point.x.isFinite ? point.x : center.x,
            y: point.y.isFinite ? point.y : center.y
        )
    }

    static func starCount(viewport: ViewportSize) -> Int {
        guard viewport.width > 0, viewport.height > 0 else { return 0 }
        let boundedWidth = min(viewport.width, 8_000)
        let boundedHeight = min(viewport.height, 4_000)
        return min(64, max(1, Int(boundedWidth * boundedHeight / 12_000)))
    }

    static func lensPhase(position: TimeInterval, allowsMotion: Bool) -> Double {
        guard allowsMotion, position.isFinite, position >= 0 else { return 0 }
        return position.truncatingRemainder(dividingBy: 12) / 12
    }

    static func accentIndex(seed: String, symbolCount: Int) -> Int {
        guard symbolCount > 0 else { return 0 }
        return min(symbolCount - 1, Int(PresentationPrimitives.stableUnit(seed: seed) * Double(symbolCount)))
    }

    static func lyricOrbitOffset(
        position: TimeInterval,
        seed: String,
        allowsMotion: Bool,
        viewport: ViewportSize
    ) -> CGPoint {
        let minimumDimension = min(viewport.width, viewport.height)
        guard allowsMotion, position.isFinite, minimumDimension > 0 else { return .zero }

        let angleSeed = PresentationPrimitives.stableUnit(seed: "\(seed):angle")
        let speedSeed = PresentationPrimitives.stableUnit(seed: "\(seed):speed")
        let radiusSeed = PresentationPrimitives.stableUnit(seed: "\(seed):radius")
        let time = position.truncatingRemainder(dividingBy: 240)
        let angle = angleSeed * 2 * .pi + time * (0.12 + speedSeed * 0.08)
        let radius = min(18, minimumDimension * (0.025 + radiusSeed * 0.02))
        return CGPoint(x: cos(angle) * radius, y: sin(angle) * radius)
    }

    private static func boundedNormalized(_ value: Double) -> Double {
        value.isFinite ? min(1, max(-1, value)) : 0
    }

    private static func boundedProgress(_ progress: Double) -> Double {
        PresentationPrimitives.progress(position: progress, start: 0, end: 1)
    }
}
