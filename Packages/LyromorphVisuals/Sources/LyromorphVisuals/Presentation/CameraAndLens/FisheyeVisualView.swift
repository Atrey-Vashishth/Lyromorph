import SwiftUI
import LyromorphCore

struct FisheyeVisualView: View {
    static let contentVerticalScale = 2.0
    let frame: PresentationFrame

    var body: some View {
        let visibleWords = WordLayoutEngine.reelWords(count: frame.words.count, maximum: 16)
        ZStack {
            Circle()
                .stroke(frame.palette.accent.swiftUIColor.opacity(0.24), lineWidth: 1.5)
                .frame(width: lensDiameter, height: lensDiameter)
            Circle()
                .stroke(frame.palette.primary.swiftUIColor.opacity(0.14), lineWidth: 1)
                .frame(width: lensDiameter * 0.72, height: lensDiameter * 0.72)
            Image(systemName: "camera.aperture")
                .font(.system(size: max(1, lensDiameter * 0.58), weight: .ultraLight))
                .foregroundStyle(frame.palette.secondary.swiftUIColor.opacity(0.1))
                .rotationEffect(.degrees(frame.allowsAmbientMotion ? lineProgress * 18 : 0))

            if SharedMetalContext.shared != nil && frame.allowsAmbientMotion {
                FisheyeMetalWordLayerView(
                    items: metalWordItems(indices: visibleWords),
                    allowsMotion: frame.allowsAmbientMotion
                )
                .frame(width: max(1, frame.viewport.width * 0.9), height: max(1, frame.viewport.height * 0.82))
            } else {
                swiftUIFallback(indices: visibleWords)
            }
        }
        .frame(maxWidth: frame.viewport.width * 0.9, maxHeight: frame.viewport.height * 0.82)
        .clipped()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(frame.lineText)
    }

    private func swiftUIFallback(indices: [Int]) -> some View {
        HStack(spacing: fontSize * 0.22) {
            ForEach(indices, id: \.self) { index in
                let word = frame.words[index]
                let isActive = index == indices.last
                let normalizedX = normalizedPosition(index: index, indices: indices)
                let offset = CameraLensEngine.fisheyeOffset(
                    normalizedX: normalizedX,
                    normalizedY: sin(Double(index) * 0.9) * 0.35,
                    viewport: frame.viewport
                )
                let spring = FisheyeSpringEngine.sample(
                    normalizedX: normalizedX,
                    revealProgress: word.revealProgress,
                    playbackPosition: frame.playbackPosition,
                    wordStart: word.start,
                    allowsMotion: frame.allowsAmbientMotion
                )
                VStack(spacing: fontSize * 0.12) {
                    Image(systemName: accentName(for: word.originalIndex))
                        .font(.system(size: max(1, fontSize * 0.45), weight: .semibold))
                        .foregroundStyle(frame.palette.accent.swiftUIColor)
                        .accessibilityHidden(true)
                    Text(word.text)
                        .foregroundStyle(isActive ? frame.palette.highlight.swiftUIColor : frame.palette.secondary.swiftUIColor)
                }
                .opacity(frame.allowsAmbientMotion ? 0.5 + word.revealProgress * 0.5 : (isActive ? 1 : 0.78))
                .blur(radius: isActive ? 0 : spring.blurRadius)
                .scaleEffect(spring.scale)
                .offset(
                    x: frame.allowsAmbientMotion ? offset.x : 0,
                    y: frame.allowsAmbientMotion ? offset.y + spring.depthOffset : 0
                )
            }
        }
        .font(TypographyResolver.fittedFont(points: fontSize, weight: .semibold, choice: frame.typography.font))
        .lineLimit(1)
        .minimumScaleFactor(0.2)
        .frame(maxWidth: frame.viewport.width * 0.76)
    }

    private func metalWordItems(indices: [Int]) -> [FisheyeMetalWordItem] {
        let fontName = FisheyeMetalWordLayerView.coreTextFontName(for: frame.typography.font)
        let layerW = max(1.0, frame.viewport.width * 0.9)
        let layerH = max(1.0, frame.viewport.height * 0.82)
        return indices.map { index in
            let word = frame.words[index]
            let isActive = index == indices.last
            let normalizedX = normalizedPosition(index: index, indices: indices)
            let offset = CameraLensEngine.fisheyeOffset(
                normalizedX: normalizedX,
                normalizedY: sin(Double(index) * 0.9) * 0.35,
                viewport: frame.viewport
            )
            let spring = FisheyeSpringEngine.sample(
                normalizedX: normalizedX,
                revealProgress: word.revealProgress,
                playbackPosition: frame.playbackPosition,
                wordStart: word.start,
                allowsMotion: true
            )
            let x = Float(min(0.84, max(-0.84, normalizedX * 0.64 + Double(offset.x) / (layerW * 0.5))))
            let y = Float(min(0.74, max(-0.74, -(Double(offset.y) + spring.depthOffset) / (layerH * 0.5))))
            return FisheyeMetalWordItem(
                text: word.text,
                fontName: fontName,
                fontSizePoints: Int(max(14, min(88, fontSize * 1.35))),
                centerX: x,
                centerY: y,
                scale: Float(spring.scale),
                opacity: Float(isActive ? 1.0 : 0.48 + word.revealProgress * 0.48),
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
            widthFactor: 1.4,
            maximum: 54,
            verticalScale: Self.contentVerticalScale,
            typography: frame.typography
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

    private func normalizedPosition(index: Int, indices: [Int]) -> Double {
        guard indices.count > 1, let position = indices.firstIndex(of: index) else { return 0 }
        return Double(position) / Double(indices.count - 1) * 2 - 1
    }

    private func accentName(for originalIndex: Int) -> String {
        let names = ["music.note", "sparkles", "waveform", "star"]
        let index = CameraLensEngine.accentIndex(
            seed: "\(frame.trackID):\(frame.lineIndex):\(originalIndex):accent",
            symbolCount: names.count
        )
        return names[index]
    }
}
