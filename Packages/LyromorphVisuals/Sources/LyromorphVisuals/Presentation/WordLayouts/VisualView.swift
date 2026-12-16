import SwiftUI

struct VisualView: View {
    let frame: PresentationFrame

    var body: some View {
        let visibleWords = WordLayoutEngine.visibleWords(count: frame.words.count)
        HStack(spacing: fontSize * 0.45) {
            Image(systemName: "sparkles")
                .foregroundStyle(frame.palette.accent.swiftUIColor)
                .offset(y: symbolOffset(phase: 0))
            HStack(spacing: fontSize * 0.22) {
                ForEach(visibleWords, id: \.self) { index in
                    let word = frame.words[index]
                    Text(word.text)
                        .opacity(frame.allowsAmbientMotion ? 0.35 + word.revealProgress * 0.65 : 1)
                }
            }
            .font(.system(size: fontSize, weight: .bold, design: .rounded))
            .foregroundStyle(.white)
            .lineLimit(1)
            .minimumScaleFactor(0.25)
            .frame(maxWidth: frame.viewport.width * 0.66)
            Image(systemName: "music.note")
                .foregroundStyle(frame.palette.primary.swiftUIColor)
                .offset(y: symbolOffset(phase: .pi))
        }
        .font(.system(size: max(22, fontSize * 0.62), weight: .semibold))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(frame.lineText)
    }

    private var fontSize: CGFloat {
        let characterCount = max(1, frame.lineText.count)
        return PresentationPrimitives.fontSize(
            viewport: frame.viewport,
            characterCount: characterCount,
            widthFactor: 1.45,
            maximum: 64,
            verticalScale: 1.6
        )
    }

    private func symbolOffset(phase: Double) -> CGFloat {
        guard frame.allowsAmbientMotion else { return 0 }
        return sin(frame.playbackPosition * 1.2 + phase) * 8
    }
}
