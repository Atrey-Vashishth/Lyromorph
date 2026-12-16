import Foundation

enum LayeredTextEngine {
    static func echoLayers(wordCount: Int) -> Int {
        min(6, max(0, wordCount))
    }

    static func prismLayers(wordCount: Int) -> Int {
        min(3, max(0, wordCount))
    }

    static func hingeAngle(progress: Double) -> Double {
        -65 + boundedProgress(progress) * 130
    }

    static func torqueSceneIndex(progress: Double) -> Int {
        boundedProgress(progress) < 0.5 ? 0 : 1
    }

    static func rushHistory(active: Int) -> [Int] {
        guard active >= 0 else { return [] }
        return Array(max(0, active - 3)...active)
    }

    private static func boundedProgress(_ progress: Double) -> Double {
        PresentationPrimitives.progress(position: progress, start: 0, end: 1)
    }
}
