import SwiftUI
import LyromorphCore

struct BranchesView: View {
    nonisolated static let maximumNodes = 16

    nonisolated static func visibleIndices(wordCount: Int) -> [Int] {
        WordLayoutEngine.reelWords(count: wordCount, maximum: maximumNodes)
    }

    let frame: PresentationFrame

    var body: some View {
        let indices = Self.visibleIndices(wordCount: frame.words.count)
        let phraseID = "\(frame.trackID):\(frame.lineIndex)"
        let size = CGSize(width: max(120, frame.viewport.width * 0.88), height: max(120, frame.viewport.height * 0.78))

        Canvas { graphics, canvasSize in
            guard !indices.isEmpty else { return }
            let points = nodePoints(indices: indices, in: canvasSize, phraseID: phraseID)
            for i in 1..<points.count {
                let parentIndex = (i - 1) / 2
                let from = points[parentIndex]
                let to = points[i]
                var path = Path()
                path.move(to: from)
                let mid = CGPoint(x: (from.x + to.x) * 0.5, y: from.y)
                path.addQuadCurve(to: to, control: mid)
                graphics.stroke(
                    path,
                    with: .color(frame.palette.accent.swiftUIColor.opacity(0.45)),
                    lineWidth: 1.5
                )
            }

            for (offset, wordIndex) in indices.enumerated() {
                let word = frame.words[wordIndex]
                let point = points[offset]
                let isActive = offset == indices.count - 1
                let dotRadius: CGFloat = isActive ? 5 : 3
                let dotColor = isActive ? frame.palette.highlight.swiftUIColor : frame.palette.primary.swiftUIColor
                graphics.fill(
                    Path(ellipseIn: CGRect(x: point.x - dotRadius, y: point.y - dotRadius, width: dotRadius * 2, height: dotRadius * 2)),
                    with: .color(dotColor)
                )
                let isTopNode = offset == 0
                let labelAnchor: UnitPoint = isTopNode ? .top : .bottom
                let labelY = isTopNode ? point.y + 12 : point.y - 12
                let text = Text(word.text)
                    .font(TypographyResolver.fittedFont(points: nodeFontSize, weight: isActive ? .bold : .medium, choice: frame.typography.font))
                    .foregroundStyle(isActive ? .white : .white.opacity(0.76))
                graphics.draw(text, at: CGPoint(x: point.x, y: labelY), anchor: labelAnchor)
            }
        }
        .frame(width: size.width, height: size.height)
        .id(phraseID)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(frame.lineText)
    }

    private func nodePoints(indices: [Int], in size: CGSize, phraseID: String) -> [CGPoint] {
        let count = indices.count
        let padX = min(72, size.width * 0.14)
        let padY = min(56, size.height * 0.16)
        let usableW = max(1, size.width - padX * 2)
        let usableH = max(1, size.height - padY * 2)
        let maxDepth = max(1, Int(log2(Double(max(1, count)))))
        return indices.enumerated().map { offset, wordIndex in
            let depth = offset == 0 ? 0 : Int(log2(Double(offset + 1)))
            let levelStart = (1 << depth) - 1
            let levelCount = max(1, min(1 << depth, count - levelStart))
            let positionInLevel = offset - levelStart
            let jitter = (PresentationPrimitives.stableUnit(seed: "\(phraseID):\(wordIndex)") - 0.5) * 0.08
            let xFraction = levelCount == 1 ? 0.5 : (Double(positionInLevel) + 0.5) / Double(levelCount)
            let yFraction = Double(depth) / Double(maxDepth)
            return CGPoint(
                x: padX + usableW * min(0.96, max(0.04, xFraction + jitter)),
                y: padY + usableH * (0.12 + yFraction * 0.78)
            )
        }
    }

    private var nodeFontSize: CGFloat {
        PresentationPrimitives.fontSize(
            viewport: frame.viewport,
            characterCount: max(1, frame.words.map(\.text.count).max() ?? 1),
            widthFactor: 0.55,
            maximum: 28,
            verticalScale: 2.2,
            typography: frame.typography
        )
    }
}
