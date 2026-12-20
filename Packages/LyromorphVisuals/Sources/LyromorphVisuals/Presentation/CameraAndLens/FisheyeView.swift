import SwiftUI
import LyromorphCore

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
                    frame.palette.accent.swiftUIColor.opacity(0.22),
                    style: StrokeStyle(lineWidth: 1.5, dash: [5, 9])
                )
                .frame(width: lensDiameter, height: lensDiameter)
                .rotationEffect(.degrees(phase * 360))
                .accessibilityHidden(true)

            if SharedMetalContext.shared != nil && frame.allowsAmbientMotion {
                FisheyeMetalWordLayerView(
                    items: metalWordItems(indices: visibleWords, phase: phase),
                    allowsMotion: frame.allowsAmbientMotion
                )
                .frame(width: max(1, frame.viewport.width * 0.9), height: max(1, frame.viewport.height * 0.82))
            } else {
                swiftUIFallback(indices: visibleWords, phase: phase)
            }
        }
        .frame(maxWidth: frame.viewport.width * 0.9, maxHeight: frame.viewport.height * 0.82)
        .clipped()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(frame.lineText)
    }

    private func swiftUIFallback(indices: [Int], phase: Double) -> some View {
        HStack(spacing: fontSize * 0.2) {
            ForEach(indices, id: \.self) { index in
                let word = frame.words[index]
                let isActive = index == indices.last
                let normalizedX = normalizedPosition(index: index, indices: indices)
                let curve = sin(phase * 2 * .pi + Double(word.originalIndex) * 0.45) * 0.18
                let offset = CameraLensEngine.fisheyeOffset(
                    normalizedX: normalizedX,
                    normalizedY: (1 - word.revealProgress) * 0.6 + curve,
                    viewport: frame.viewport
                )
                let spring = FisheyeSpringEngine.sample(
                    normalizedX: normalizedX,
                    revealProgress: word.revealProgress,
                    playbackPosition: frame.playbackPosition,
                    wordStart: word.start,
                    allowsMotion: frame.allowsAmbientMotion
                )
                Text(word.text)
                    .foregroundStyle(isActive ? frame.palette.highlight.swiftUIColor : frame.palette.secondary.swiftUIColor)
                    .opacity(frame.allowsAmbientMotion ? 0.45 + word.revealProgress * 0.55 : (isActive ? 1 : 0.78))
                    .blur(radius: isActive ? 0 : spring.blurRadius)
                    .scaleEffect(spring.scale)
                    .offset(
                        x: frame.allowsAmbientMotion ? offset.x : 0,
                        y: frame.allowsAmbientMotion ? offset.y + spring.depthOffset : 0
                    )
            }
        }
        .font(TypographyResolver.fittedFont(points: fontSize, weight: .bold, choice: frame.typography.font))
        .lineLimit(1)
        .minimumScaleFactor(0.2)
    }

    private func metalWordItems(indices: [Int], phase: Double) -> [FisheyeMetalWordItem] {
        let fontName = FisheyeMetalWordLayerView.coreTextFontName(for: frame.typography.font)
        let layerW = max(1.0, frame.viewport.width * 0.9)
        let layerH = max(1.0, frame.viewport.height * 0.82)
        return indices.map { index in
            let word = frame.words[index]
            let isActive = index == indices.last
            let normalizedX = normalizedPosition(index: index, indices: indices)
            let curve = sin(phase * 2 * .pi + Double(word.originalIndex) * 0.45) * 0.18
            let offset = CameraLensEngine.fisheyeOffset(
                normalizedX: normalizedX,
                normalizedY: (1 - word.revealProgress) * 0.6 + curve,
                viewport: frame.viewport
            )
            let spring = FisheyeSpringEngine.sample(
                normalizedX: normalizedX,
                revealProgress: word.revealProgress,
                playbackPosition: frame.playbackPosition,
                wordStart: word.start,
                allowsMotion: true
            )
            let x = Float(min(0.85, max(-0.85, normalizedX * 0.68 + Double(offset.x) / (layerW * 0.5))))
            let y = Float(min(0.75, max(-0.75, -(Double(offset.y) + spring.depthOffset) / (layerH * 0.5))))
            return FisheyeMetalWordItem(
                text: word.text,
                fontName: fontName,
                fontSizePoints: Int(max(14, min(96, fontSize * 1.4))),
                centerX: x,
                centerY: y,
                scale: Float(spring.scale),
                opacity: Float(isActive ? 1.0 : 0.45 + word.revealProgress * 0.5),
                blurRadius: Float(isActive ? 0 : spring.blurRadius),
                isActive: isActive,
                tint: isActive ? frame.palette.highlight : frame.palette.secondary
            )
        }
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
            verticalScale: 1.35,
            typography: frame.typography
        )
    }

    private func normalizedPosition(index: Int, indices: [Int]) -> Double {
        guard indices.count > 1, let position = indices.firstIndex(of: index) else { return 0 }
        return Double(position) / Double(indices.count - 1) * 2 - 1
    }
}
