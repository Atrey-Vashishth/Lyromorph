import SwiftUI
import LyromorphCore

struct IrisView: View {
    let frame: PresentationFrame

    var body: some View {
        let visibleWords = WordLayoutEngine.reelWords(count: frame.words.count, maximum: 12)
        Group {
            if frame.allowsAmbientMotion {
                let viewport = ViewportSize(
                    width: frame.viewport.width * 0.88,
                    height: frame.viewport.height * 0.82
                )
                let radius = min(viewport.width, viewport.height) * 0.32
                ZStack {
                    Circle()
                        .stroke(frame.palette.accent.swiftUIColor.opacity(0.2), lineWidth: 1)
                        .frame(width: radius * 2, height: radius * 2)
                    ForEach(visibleWords, id: \.self) { index in
                        let word = frame.words[index]
                        let point = CameraLensEngine.orbitPoint(
                            angle: orbitAngle(index: index, indices: visibleWords),
                            radius: radius,
                            viewport: viewport
                        )
                        Text(word.text)
                            .foregroundStyle(index == visibleWords.last ? frame.palette.highlight.swiftUIColor : .white)
                            .opacity(0.45 + word.revealProgress * 0.55)
                            .position(point)
                    }
                }
                .frame(width: viewport.width, height: viewport.height)
            } else {
                HStack(spacing: fontSize * 0.22) {
                    ForEach(visibleWords, id: \.self) { index in
                        Text(frame.words[index].text)
                    }
                }
                .lineLimit(1)
                .minimumScaleFactor(0.25)
            }
        }
        .font(TypographyResolver.fittedFont(points: fontSize, weight: .semibold, choice: frame.typography.font))
        .foregroundStyle(.white)
        .frame(maxWidth: frame.viewport.width * 0.9, maxHeight: frame.viewport.height * 0.82)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(frame.lineText)
    }

    private var lineProgress: Double {
        let line = frame.lyrics.lines[frame.lineIndex]
        return PresentationPrimitives.progress(
            position: frame.playbackPosition,
            start: line.start,
            end: line.end
        )
    }

    private var fontSize: CGFloat {
        let characterCount = max(1, frame.lineText.count)
        return PresentationPrimitives.fontSize(
            viewport: frame.viewport,
            characterCount: characterCount,
            widthFactor: 1.35,
            maximum: 42,
            typography: frame.typography
        )
    }

    private func orbitAngle(index: Int, indices: [Int]) -> Double {
        guard let position = indices.firstIndex(of: index) else { return 0 }
        return Double(position) / Double(max(1, indices.count)) * 2 * .pi + lineProgress * 0.7
    }
}
