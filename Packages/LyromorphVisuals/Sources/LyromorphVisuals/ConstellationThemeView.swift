import SwiftUI
import LyromorphCore

public struct ConstellationThemeView: VisualizerTheme {
    public let id = "constellation"
    public let displayName = "Constellation"
    public let state: VisualizerFrameState

    public init(state: VisualizerFrameState) { self.state = state }

    public var body: some View {
        ZStack {
            state.palette.deepBackground.swiftUIColor.ignoresSafeArea()
            if let lyrics = state.lyrics, let lineIndex = displayLine(lyrics) {
                let line = lyrics.lines[lineIndex]
                let nodes = ConstellationLayout.layout(
                    phraseID: "\(state.playback.track?.persistentID ?? "track")-\(lineIndex)",
                    words: line.words,
                    viewport: state.viewport,
                    showsClock: state.showsClock,
                    edgeThickness: state.edgeGlow.thickness
                )
                TimelineView(.animation(minimumInterval: 1.0 / 60.0, paused: !state.allowsAmbientMotion)) { context in
                    Canvas { graphics, size in
                        drawStars(graphics: graphics, size: size, time: state.allowsAmbientMotion ? context.date.timeIntervalSinceReferenceDate : 0)
                        drawConstellation(graphics: graphics, line: line, nodes: nodes)
                    }
                }
                .accessibilityElement()
                .accessibilityLabel(line.text)
                .transition(.opacity)
            } else {
                VisualEmptyState(quality: state.lyrics?.quality, palette: state.palette, hasTrack: state.playback.track != nil)
            }
        }
    }

    private func displayLine(_ lyrics: TimedTrackLyrics) -> Int? {
        let position = state.playback.position
        if let active = LyricsTimeline.activeLine(in: lyrics, at: position) { return active }
        return lyrics.lines.indices.reversed().first { index in
            let remaining = position - lyrics.lines[index].end
            return remaining >= 0 && remaining < 1.4 && LyricsTimeline.upcomingLine(in: lyrics, at: position) != nil
        }
    }

    private func drawStars(graphics: GraphicsContext, size: CGSize, time: TimeInterval) {
        for index in 0..<56 {
            let x = (Double(index * 83 % 997) / 997 * size.width + time * Double(index % 3 + 1) * 0.7).truncatingRemainder(dividingBy: size.width)
            let y = Double(index * 47 % 541) / 541 * size.height
            let radius = 0.45 + Double(index % 4) * 0.28 + Double(state.audio.bass) * 0.35
            let rect = CGRect(x: x, y: y, width: radius * 2, height: radius * 2)
            graphics.fill(Path(ellipseIn: rect), with: .color(.white.opacity(0.08 + Double(index % 5) * 0.025)))
        }
    }

    private func drawConstellation(graphics: GraphicsContext, line: TimedLine, nodes: [ConstellationNode]) {
        guard !nodes.isEmpty else { return }
        let position = state.playback.position
        let visibleIndices = line.words.indices.filter { line.words[$0].start <= position + 0.02 }
        for index in visibleIndices.dropFirst() {
            guard index < nodes.count else { continue }
            let previous = nodes[index - 1]
            let current = nodes[index]
            let word = line.words[index]
            let progress = min(1, max(0, (position - word.start) / max(0.01, word.end - word.start)))
            let end = CGPoint(
                x: previous.center.x + (current.center.x - previous.center.x) * progress,
                y: previous.center.y + (current.center.y - previous.center.y) * progress
            )
            var path = Path()
            path.move(to: previous.center)
            path.addLine(to: end)
            graphics.stroke(path, with: .color(state.palette.accent.swiftUIColor.opacity(0.5)), lineWidth: 1.2)
        }
        for (index, node) in nodes.enumerated() where index < line.words.count {
            let word = line.words[index]
            let isVisible = word.start <= position + 0.02
            let isActive = position >= word.start && position < word.end
            let bloom = isActive ? 9 + Double(state.audio.bass) * 8 : 3.5
            let color = isActive ? state.palette.accent.swiftUIColor : state.palette.primary.swiftUIColor
            graphics.fill(
                Path(ellipseIn: CGRect(x: node.center.x - bloom, y: node.center.y - bloom, width: bloom * 2, height: bloom * 2)),
                with: .color(color.opacity(isVisible ? 0.16 : 0.025))
            )
            let radius = isActive ? 3.8 : 2.2
            graphics.fill(
                Path(ellipseIn: CGRect(x: node.center.x - radius, y: node.center.y - radius, width: radius * 2, height: radius * 2)),
                with: .color(isVisible ? color : .white.opacity(0.12))
            )
            graphics.draw(
                Text(word.text)
                    .font(.system(size: min(28, node.labelRect.height * 0.58), weight: isActive ? .bold : .medium, design: .rounded))
                    .foregroundStyle(isActive ? .white : .white.opacity(isVisible ? 0.65 : 0.45)),
                at: node.labelCenter,
                anchor: .center
            )
        }
    }
}

#if DEBUG
#Preview("Constellation") {
    ConstellationThemeView(state: .previewFastVocals)
        .frame(width: 1_200, height: 750)
}
#endif
