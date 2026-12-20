import SwiftUI

struct FollowFocusView: View {
    let frame: PresentationFrame

    var body: some View {
        let visibleWords = WordLayoutEngine.visibleWords(count: frame.words.count)
        HStack(spacing: fontSize * 0.24) {
            ForEach(visibleWords, id: \.self) { index in
                let word = frame.words[index]
                Text(word.text)
                    .foregroundStyle(index == visibleWords.last ? frame.palette.highlight.swiftUIColor : .white)
                    .opacity(frame.allowsAmbientMotion ? 0.55 + word.revealProgress * 0.45 : 1)
                    .scaleEffect(frame.allowsAmbientMotion ? CameraLensEngine.focusScale(progress: word.revealProgress) : 1)
                    .blur(radius: frame.allowsAmbientMotion ? (1 - word.revealProgress) * 4 : 0)
            }
        }
        .font(TypographyResolver.fittedFont(points: fontSize, weight: .semibold, choice: frame.typography.font))
        .lineLimit(1)
        .minimumScaleFactor(0.2)
        .offset(y: frame.allowsAmbientMotion ? travel : 0)
        .frame(maxWidth: frame.viewport.width * 0.86, maxHeight: frame.viewport.height * 0.82)
        .clipped()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(frame.lineText)
    }

    private var travel: Double {
        CameraLensEngine.travel(progress: lineProgress, distance: 28)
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
            widthFactor: 1.55,
            maximum: 62,
            typography: frame.typography
        )
    }
}
