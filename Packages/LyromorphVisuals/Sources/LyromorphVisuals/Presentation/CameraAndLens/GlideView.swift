import SwiftUI

struct GlideView: View {
    let frame: PresentationFrame

    var body: some View {
        let visibleWords = WordLayoutEngine.visibleWords(count: frame.words.count)
        HStack(spacing: fontSize * 0.24) {
            ForEach(visibleWords, id: \.self) { index in
                let word = frame.words[index]
                Text(word.text)
                    .opacity(frame.allowsAmbientMotion ? 0.3 + word.revealProgress * 0.7 : 1)
            }
        }
        .font(TypographyResolver.fittedFont(points: fontSize, weight: .medium, choice: frame.typography.font))
        .foregroundStyle(.white)
        .lineLimit(1)
        .minimumScaleFactor(0.2)
        .offset(x: frame.allowsAmbientMotion ? travel : 0)
        .frame(maxWidth: frame.viewport.width * 0.86, maxHeight: frame.viewport.height * 0.82)
        .clipped()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(frame.lineText)
    }

    private var travel: Double {
        CameraLensEngine.travel(
            progress: lineProgress,
            distance: frame.viewport.width * 0.35
        )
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
            widthFactor: 1.6,
            maximum: 64,
            typography: frame.typography
        )
    }
}
