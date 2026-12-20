import SwiftUI

struct PortalView: View {
    let frame: PresentationFrame

    var body: some View {
        let visibleWords = WordLayoutEngine.reelWords(count: frame.words.count, maximum: 12)
        HStack(spacing: fontSize * 0.22) {
            ForEach(visibleWords, id: \.self) { index in
                let word = frame.words[index]
                let progress = SceneEngine.portalProgress(
                    position: frame.playbackPosition,
                    start: word.start,
                    end: word.end
                )
                ZStack {
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .stroke(frame.palette.accent.swiftUIColor.opacity(0.35), lineWidth: 1.5)
                    Text(word.text)
                        .padding(.horizontal, fontSize * 0.34)
                        .padding(.vertical, fontSize * 0.18)
                        .background(frame.palette.primary.swiftUIColor.opacity(0.72), in: Capsule())
                        .padding(7)
                }
                .rotation3DEffect(
                    .degrees(frame.allowsAmbientMotion ? (1 - progress) * 80 : 0),
                    axis: (x: 1, y: 0, z: 0),
                    perspective: 0.55
                )
                .offset(y: frame.allowsAmbientMotion ? (1 - progress) * 28 : 0)
                .opacity(frame.allowsAmbientMotion ? 0.35 + progress * 0.65 : 1)
            }
        }
        .font(TypographyResolver.fittedFont(points: fontSize, weight: .semibold, choice: frame.typography.font))
        .foregroundStyle(.white)
        .lineLimit(1)
        .minimumScaleFactor(0.25)
        .frame(maxWidth: frame.viewport.width * 0.88, maxHeight: frame.viewport.height * 0.82)
        .clipped()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(frame.lineText)
    }

    private var fontSize: CGFloat {
        let characterCount = max(1, frame.lineText.count)
        return PresentationPrimitives.fontSize(
            viewport: frame.viewport,
            characterCount: characterCount,
            widthFactor: 1.4,
            maximum: 52,
            verticalScale: 1.4,
            typography: frame.typography
        )
    }
}
