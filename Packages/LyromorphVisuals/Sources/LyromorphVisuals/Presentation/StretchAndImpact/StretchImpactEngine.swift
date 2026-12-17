import Foundation

struct StompContent {
    let history: String
    let activeWord: String
}

enum StretchImpactEngine {
    static func elasticScale(progress: Double) -> Double {
        let progress = boundedProgress(progress)
        let phase = progress <= 0.45 ? progress / 0.45 : (1 - progress) / 0.55
        return 1 + 0.35 * sin(phase * .pi / 2)
    }

    static func stompAngle(progress: Double) -> Double {
        let progress = boundedProgress(progress)
        return -24 * (1 - abs(progress * 2 - 1))
    }

    static func warpScale(progress: Double) -> Double {
        1 + boundedProgress(progress)
    }

    static func recoilOffset(progress: Double, width: Double) -> Double {
        let boundedWidth = width.isFinite ? max(0, width) : 0
        return boundedWidth * (1 - boundedProgress(progress))
    }

    static func flexLineIndices(active: Int, lineCount: Int) -> [Int] {
        guard lineCount > 0 else { return [] }
        let active = min(lineCount - 1, max(0, active))
        return Array(max(0, active - 1)...min(lineCount - 1, active + 1))
    }

    static func stompContent(_ words: [String], maximumHistory: Int = 96) -> StompContent {
        guard let activeWord = words.last else { return StompContent(history: "", activeWord: "") }
        let history = words.dropLast().joined(separator: " ")
        return StompContent(history: String(history.suffix(maximumHistory)), activeWord: activeWord)
    }

    static func stompText(_ words: [String], maximumHistory: Int = 96) -> String {
        guard let activeWord = words.last else { return "" }
        let text = words.joined(separator: " ")
        return String(text.suffix(max(0, maximumHistory) + activeWord.count))
    }

    private static func boundedProgress(_ progress: Double) -> Double {
        PresentationPrimitives.progress(position: progress, start: 0, end: 1)
    }
}
