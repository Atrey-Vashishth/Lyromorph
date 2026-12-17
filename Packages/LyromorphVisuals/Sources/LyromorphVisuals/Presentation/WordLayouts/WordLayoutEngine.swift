import CoreGraphics

enum WordLayoutEngine {
    struct ShipReveal: Equatable {
        let opacity: Double
        let offset: Double
    }

    static func shipReveal(progress: Double, allowsMotion: Bool) -> ShipReveal {
        let progress = PresentationPrimitives.progress(position: progress, start: 0, end: 1)
        guard allowsMotion else { return ShipReveal(opacity: 1, offset: 0) }
        return ShipReveal(opacity: 0.25 + progress * 0.75, offset: (1 - progress) * 18)
    }

    static func slantVisibleCharacters(_ text: String, progress: Double) -> String {
        guard progress.isFinite else { return "" }
        let boundedProgress = min(1, max(0, progress))
        let visibleCount = Int((Double(text.count) * boundedProgress).rounded(.down))
        return String(text.prefix(visibleCount))
    }

    static func reelWords(count: Int, maximum: Int) -> [Int] {
        let boundedCount = max(0, count)
        let boundedMaximum = max(0, maximum)
        return Array(max(0, boundedCount - boundedMaximum)..<boundedCount)
    }

    static func visibleWords(count: Int) -> [Int] {
        reelWords(count: count, maximum: 24)
    }

    static func scatterOffsets(count: Int, seed: String) -> [CGPoint] {
        scatterOffsets(indices: Array(0..<max(0, count)), seed: seed)
    }

    static func scatterOffsets(indices: [Int], seed: String) -> [CGPoint] {
        indices.map { index in
            let x = PresentationPrimitives.stableUnit(seed: "\(seed):\(index):x")
            let y = PresentationPrimitives.stableUnit(seed: "\(seed):\(index):y")
            return CGPoint(x: x * 160 - 80, y: y * 120 - 60)
        }
    }

    static func mosaicColumns(viewportWidth: CGFloat, wordCount: Int) -> Int {
        guard wordCount > 1, viewportWidth.isFinite, viewportWidth >= 240 else { return 1 }
        let fittingColumns = Int(min(4, viewportWidth / 240))
        return min(wordCount, max(1, fittingColumns))
    }
}
