import SwiftUI
import LyromorphCore

struct CodestyleView: View {
    let frame: PresentationFrame

    var body: some View {
        ZStack {
            fallbackGrid
            if SharedMetalContext.shared != nil {
                VoxelMetalView(
                    palette: frame.palette,
                    audio: frame.audio,
                    allowsMotion: frame.allowsAmbientMotion,
                    time: frame.playbackPosition
                )
                .ignoresSafeArea()
            }
            VStack(spacing: 12) {
                if let activeWord = frame.words.last {
                    Text(activeWord.text)
                        .font(TypographyResolver.fittedFont(points: heroFontSize, weight: .bold, choice: frame.typography.font))
                        .foregroundStyle(frame.palette.highlight.swiftUIColor)
                        .lineLimit(1)
                        .minimumScaleFactor(0.25)
                }
                Text(frame.lineText)
                    .font(TypographyResolver.fittedFont(points: lineFontSize, weight: .medium, choice: frame.typography.font))
                    .foregroundStyle(.white.opacity(0.84))
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
                    .frame(maxWidth: frame.viewport.width * 0.84)
            }
            .padding(24)
        }
        .frame(maxWidth: frame.viewport.width, maxHeight: frame.viewport.height)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(frame.lineText)
    }

    private var fallbackGrid: some View {
        Canvas { graphics, size in
            let bands = SpectrumUniformPacker.pack(bands: frame.audio.spectrumBands)
            let columns = bands.count
            let colWidth = size.width / CGFloat(max(1, columns))
            for col in 0..<columns {
                let normalized = min(1, max(0.06, Double(bands[col])))
                let barHeight = size.height * 0.36 * normalized
                let rect = CGRect(x: CGFloat(col) * colWidth + 1, y: size.height - barHeight, width: max(2, colWidth - 2), height: barHeight)
                graphics.fill(Path(rect), with: .color(frame.palette.primary.swiftUIColor.opacity(0.22)))
            }
        }
    }

    private var heroFontSize: CGFloat {
        PresentationPrimitives.fontSize(
            viewport: frame.viewport,
            characterCount: max(1, frame.words.last?.text.count ?? 1),
            widthFactor: 0.8,
            maximum: 72,
            verticalScale: 1.4,
            typography: frame.typography
        )
    }

    private var lineFontSize: CGFloat {
        PresentationPrimitives.fontSize(
            viewport: frame.viewport,
            characterCount: max(1, frame.lineText.count),
            widthFactor: 1.45,
            maximum: 28,
            verticalScale: 1.6,
            typography: frame.typography
        )
    }
}
