import SwiftUI

struct FisheyeView: View {
    let frame: PresentationFrame

    var body: some View {
        let visibleWords = WordLayoutEngine.visibleWords(count: frame.words.count)
        let phase = CameraLensEngine.lensPhase(
            position: frame.playbackPosition,
            allowsMotion: frame.allowsAmbientMotion
        )
        ZStack {
            Circle()
                .stroke(
                    frame.palette.accent.swiftUIColor.opacity(0.2),
                    style: StrokeStyle(lineWidth: 1.5, dash: [5, 9])
                )
                .frame(width: lensDiameter, height: lensDiameter)
                .rotationEffect(.degrees(phase * 360))
                .accessibilityHidden(true)
            HStack(spacing: fontSize * 0.2) {
                ForEach(visibleWords, id: \.self) { index in
                    let word = frame.words[index]
                    let normalizedX = normalizedPosition(index: index, indices: visibleWords)
                    let curve = sin(phase * 2 * .pi + Double(word.originalIndex) * 0.45) * 0.18
                    let offset = CameraLensEngine.fisheyeOffset(
                        normalizedX: normalizedX,
                        normalizedY: (1 - word.revealProgress) * 0.6 + curve,
                        viewport: frame.viewport
                    )
                    Text(word.text)
                        .opacity(frame.allowsAmbientMotion ? 0.45 + word.revealProgress * 0.55 : 1)
                        .scaleEffect(frame.allowsAmbientMotion ? 1 + (1 - abs(normalizedX)) * 0.35 : 1)
                        .offset(
                            x: frame.allowsAmbientMotion ? offset.x : 0,
                            y: frame.allowsAmbientMotion ? offset.y : 0
                        )
                }
            }
            .font(.system(size: fontSize, weight: .bold, design: .rounded))
            .foregroundStyle(.white)
            .lineLimit(1)
            .minimumScaleFactor(0.2)
        }
        .frame(maxWidth: frame.viewport.width * 0.9, maxHeight: frame.viewport.height * 0.82)
        .clipped()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(frame.lineText)
    }

    private var lensDiameter: CGFloat {
        min(frame.viewport.width, frame.viewport.height) * 0.72
    }

    private var fontSize: CGFloat {
        let characterCount = max(1, frame.lineText.count)
        return PresentationPrimitives.fontSize(
            viewport: frame.viewport,
            characterCount: characterCount,
            widthFactor: 1.55,
            maximum: 62,
            verticalScale: 1.35
        )
    }

    private func normalizedPosition(index: Int, indices: [Int]) -> Double {
        guard indices.count > 1, let position = indices.firstIndex(of: index) else { return 0 }
        return Double(position) / Double(indices.count - 1) * 2 - 1
    }
}
