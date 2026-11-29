import CoreGraphics
import Foundation
import LyromorphCore

public struct ConstellationNode: Equatable, Sendable {
    public var wordIndex: Int
    public var center: CGPoint
    public var labelCenter: CGPoint
    public var labelRect: CGRect
    public var safeBounds: CGRect
}

public enum ConstellationLayout {
    public static func layout(
        phraseID: String,
        words: [TimedWord],
        viewport: ViewportSize,
        showsClock: Bool,
        edgeThickness: Double
    ) -> [ConstellationNode] {
        guard !words.isEmpty, viewport.width > 100, viewport.height > 100 else { return [] }
        let horizontalMargin = 64 + edgeThickness * 36
        let top = showsClock ? 160.0 : 64.0
        let safe = CGRect(
            x: horizontalMargin,
            y: top,
            width: max(100, viewport.width - horizontalMargin * 2),
            height: max(100, viewport.height - top - 72)
        )
        var scale = 1.0
        while scale >= 0.59 {
            var generator = SeededGenerator(seed: stableSeed(phraseID))
            var nodes: [ConstellationNode] = []
            var succeeded = true
            for (index, word) in words.enumerated() {
                let fontSize = min(32, max(17, viewport.width / 55)) * scale
                let labelSize = CGSize(
                    width: max(48, Double(word.text.count) * fontSize * 0.62 + 16),
                    height: fontSize * 1.45 + 12
                )
                if let node = place(
                    wordIndex: index,
                    labelSize: labelSize,
                    safe: safe,
                    existing: nodes,
                    generator: &generator
                ) {
                    nodes.append(node)
                } else {
                    succeeded = false
                    break
                }
            }
            if succeeded { return nodes }
            scale -= 0.1
        }
        return []
    }

    private static func place(
        wordIndex: Int,
        labelSize: CGSize,
        safe: CGRect,
        existing: [ConstellationNode],
        generator: inout SeededGenerator
    ) -> ConstellationNode? {
        for attempt in 0..<240 {
            let candidate: CGPoint
            if attempt < 160 {
                candidate = CGPoint(
                    x: safe.minX + labelSize.width / 2 + generator.next() * max(1, safe.width - labelSize.width),
                    y: safe.minY + labelSize.height / 2 + generator.next() * max(1, safe.height - labelSize.height)
                )
            } else {
                let gridIndex = (attempt - 160) + wordIndex * 7
                let columns = 10
                let rows = 8
                let column = gridIndex % columns
                let row = (gridIndex / columns) % rows
                candidate = CGPoint(
                    x: safe.minX + labelSize.width / 2 + Double(column) / Double(columns - 1) * max(1, safe.width - labelSize.width),
                    y: safe.minY + labelSize.height / 2 + Double(row) / Double(rows - 1) * max(1, safe.height - labelSize.height)
                )
            }
            let center = CGPoint(x: candidate.x, y: candidate.y - labelSize.height * 0.65)
            let rect = CGRect(
                x: candidate.x - labelSize.width / 2,
                y: candidate.y - labelSize.height / 2,
                width: labelSize.width,
                height: labelSize.height
            )
            guard safe.contains(candidate) else { continue }
            let overlaps = existing.contains { node in
                node.labelRect.insetBy(dx: -8, dy: -8).intersects(rect) ||
                    hypot(node.center.x - center.x, node.center.y - center.y) < 34
            }
            if !overlaps {
                return ConstellationNode(
                    wordIndex: wordIndex,
                    center: center,
                    labelCenter: candidate,
                    labelRect: rect,
                    safeBounds: safe
                )
            }
        }
        return nil
    }

    private static func stableSeed(_ value: String) -> UInt64 {
        var hash: UInt64 = 14_695_981_039_346_656_037
        for byte in value.utf8 {
            hash ^= UInt64(byte)
            hash &*= 1_099_511_628_211
        }
        return hash
    }
}

private struct SeededGenerator {
    var state: UInt64
    init(seed: UInt64) { state = seed == 0 ? 1 : seed }
    mutating func next() -> Double {
        state ^= state << 13
        state ^= state >> 7
        state ^= state << 17
        return Double(state >> 11) / Double(UInt64(1) << 53)
    }
}
