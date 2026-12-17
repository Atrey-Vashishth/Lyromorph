import SwiftUI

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
            HStack(spacing: fontSize * 0.22) {
                ForEach(visibleWords, id: \.self) { index in
                    let word = frame.words[index]
                    let normalizedX = normalizedPosition(index: index, indices: visibleWords)
                    let offset = CameraLensEngine.fisheyeOffset(
                        normalizedX: normalizedX,
                        normalizedY: sin(Double(index) * 0.9) * 0.35,
                        viewport: frame.viewport
                    )
                    VStack(spacing: fontSize * 0.12) {
                        Image(systemName: accentName(for: word.originalIndex))
                            .font(.system(size: max(1, fontSize * 0.45), weight: .semibold))
                            .foregroundStyle(frame.palette.accent.swiftUIColor)
                            .accessibilityHidden(true)
                        Text(word.text)
                    }
                    .opacity(frame.allowsAmbientMotion ? 0.5 + word.revealProgress * 0.5 : 1)
                    .scaleEffect(frame.allowsAmbientMotion ? 1 + (1 - abs(normalizedX)) * 0.25 : 1)
                    .offset(
                        x: frame.allowsAmbientMotion ? offset.x : 0,
                        y: frame.allowsAmbientMotion ? offset.y : 0
                    )
                }
            }
            .font(.system(size: fontSize, weight: .semibold, design: .rounded))
            .foregroundStyle(.white)
            .lineLimit(1)
            .minimumScaleFactor(0.2)
            .frame(maxWidth: frame.viewport.width * 0.76)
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
            widthFactor: 1.4,
            maximum: 54,
            verticalScale: Self.contentVerticalScale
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
