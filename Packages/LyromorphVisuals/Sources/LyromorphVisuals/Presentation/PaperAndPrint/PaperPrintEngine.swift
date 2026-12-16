import Foundation

enum PaperPrintEngine {
    static func typesetPage(progress: Double, pageCount: Int) -> Int {
        guard pageCount > 0 else { return 0 }
        let boundedProgress = PresentationPrimitives.progress(position: progress, start: 0, end: 1)
        return min(pageCount - 1, Int(boundedProgress * Double(pageCount)))
    }

    static func highlightWidth(progress: Double, textWidth: Double) -> Double {
        guard textWidth.isFinite, textWidth > 0 else { return 0 }
        return PresentationPrimitives.progress(position: progress, start: 0, end: 1) * textWidth
    }

    static func paperSeed(trackID: String, lineIndex: Int) -> Double {
        PresentationPrimitives.stableUnit(seed: "paper:\(trackID):\(lineIndex)")
    }
}
