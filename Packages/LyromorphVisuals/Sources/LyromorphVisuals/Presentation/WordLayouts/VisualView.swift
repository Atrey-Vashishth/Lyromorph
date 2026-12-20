import SwiftUI
import LyromorphCore

struct VisualView: View {
    let frame: PresentationFrame

    var body: some View {
        let visibleWords = WordLayoutEngine.visibleWords(count: frame.words.count)
        ZStack {
            LinearGradient(
                colors: [
                    frame.palette.deepBackground.swiftUIColor.opacity(0.6),
                    frame.palette.primary.swiftUIColor.opacity(0.24),
                    frame.palette.accent.swiftUIColor.opacity(0.18)
                ],
                startPoint: .bottomLeading,
                endPoint: .topTrailing
            )
            .ignoresSafeArea()

            if SharedMetalContext.shared != nil {
                AuroraMetalView(
                    palette: frame.palette,
                    audio: frame.audio,
                    allowsMotion: frame.allowsAmbientMotion,
                    time: frame.playbackPosition,
                    targetFPS: frame.targetFPS
                )
                .opacity(0.86)
                .ignoresSafeArea()
            }

            HStack(spacing: fontSize * 0.45) {
                Image(systemName: "sparkles")
                    .foregroundStyle(frame.palette.accent.swiftUIColor)
                    .offset(y: symbolOffset(phase: 0))
                HStack(spacing: fontSize * 0.22) {
                    ForEach(visibleWords, id: \.self) { index in
                        let word = frame.words[index]
                        let isActive = index == visibleWords.last
                        Text(word.text)
                            .foregroundStyle(isActive ? frame.palette.highlight.swiftUIColor : .white)
                            .scaleEffect(isActive && frame.allowsAmbientMotion ? 1.04 + word.revealProgress * 0.06 : 1)
                            .opacity(frame.allowsAmbientMotion ? 0.42 + word.revealProgress * 0.58 : 1)
                    }
                }
                .font(TypographyResolver.fittedFont(points: fontSize, weight: .bold, choice: frame.typography.font))
                .lineLimit(1)
                .minimumScaleFactor(0.25)
                .frame(maxWidth: frame.viewport.width * 0.68)
                Image(systemName: "music.note")
                    .foregroundStyle(frame.palette.primary.swiftUIColor)
                    .offset(y: symbolOffset(phase: .pi))
            }
            .font(.system(size: max(22, fontSize * 0.62), weight: .semibold))
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(frame.lineText)
    }

    private var fontSize: CGFloat {
        let characterCount = max(1, frame.lineText.count)
        return PresentationPrimitives.fontSize(
            viewport: frame.viewport,
            characterCount: characterCount,
            widthFactor: 1.45,
            maximum: 66,
            verticalScale: 1.6,
            typography: frame.typography
        )
    }

    private func symbolOffset(phase: Double) -> CGFloat {
        guard frame.allowsAmbientMotion else { return 0 }
        return sin(frame.playbackPosition * 1.2 + phase) * 8
    }
}
