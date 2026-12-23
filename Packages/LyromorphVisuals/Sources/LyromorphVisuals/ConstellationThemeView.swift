import SwiftUI
import LyromorphCore

public struct ConstellationNodeMetrics: Equatable, Sendable {
    public let wordScale: Double
    public let opacity: Double
    public let sparkleRadius: Double
    public let sparkleOpacity: Double
}

public enum ConstellationVisualMetrics {
    public static let baseSparkleRadius: Double = 11
    public static let maxSparkleRadius: Double = 22

    public static func metrics(
        isVisible: Bool,
        isActive: Bool,
        wordsAgo: Int,
        bass: Float,
        allowsMotion: Bool
    ) -> ConstellationNodeMetrics {
        guard isVisible else {
            return ConstellationNodeMetrics(wordScale: 0.9, opacity: 0.22, sparkleRadius: 0, sparkleOpacity: 0)
        }
        if isActive {
            let clampedBass = bass.isFinite ? Double(min(1, max(0, bass))) : 0
            let radius = allowsMotion
                ? min(maxSparkleRadius, baseSparkleRadius + clampedBass * 9)
                : baseSparkleRadius
            return ConstellationNodeMetrics(
                wordScale: 1.24,
                opacity: 1,
                sparkleRadius: radius,
                sparkleOpacity: allowsMotion ? 0.85 : 0.65
            )
        }
        let age = max(1, wordsAgo)
        let decay = pow(0.86, Double(age))
        let scale = max(0.76, 0.98 - Double(age) * 0.04)
        let opacity = max(0.28, 0.72 * decay)
        return ConstellationNodeMetrics(wordScale: scale, opacity: opacity, sparkleRadius: 0, sparkleOpacity: 0)
    }

    public static func fourPointStar(center: CGPoint, outerRadius: Double, innerRatio: Double = 0.24) -> Path {
        let innerRadius = outerRadius * innerRatio
        var path = Path()
        for i in 0..<8 {
            let angle = Double(i) * (.pi / 4) - (.pi / 2)
            let radius = i.isMultiple(of: 2) ? outerRadius : innerRadius
            let point = CGPoint(
                x: center.x + cos(angle) * radius,
                y: center.y + sin(angle) * radius
            )
            if i == 0 {
                path.move(to: point)
            } else {
                path.addLine(to: point)
            }
        }
        path.closeSubpath()
        return path
    }
}

public struct ConstellationThemeView: VisualizerTheme {
    public let id = "constellation"
    public let displayName = "Constellation"
    public let state: VisualizerFrameState

    public init(state: VisualizerFrameState) { self.state = state }

    public var body: some View {
        ZStack {
            if let lyrics = state.lyrics, let lineIndex = displayLine(lyrics) {
                let line = lyrics.lines[lineIndex]
                let phraseID = "\(state.playback.track?.persistentID ?? "track")-\(lineIndex)"
                let nodes = ConstellationLayout.layout(
                    phraseID: phraseID,
                    words: line.words,
                    viewport: state.viewport,
                    showsClock: state.showsClock,
                    edgeThickness: state.edgeGlow.thickness
                )
                TimelineView(.animation(minimumInterval: state.targetFPS <= 30 ? 1.0 / 30.0 : 1.0 / 60.0, paused: !state.allowsAmbientMotion)) { context in
                    Canvas { graphics, size in
                        drawStars(
                            graphics: graphics,
                            size: size,
                            time: state.allowsAmbientMotion ? context.date.timeIntervalSinceReferenceDate : 0
                        )
                        drawConstellation(graphics: graphics, line: line, nodes: nodes)
                    }
                }
                .id(phraseID)
                .accessibilityElement()
                .accessibilityLabel(line.text)
                .transition(.opacity)
            } else {
                VisualEmptyState(quality: state.lyrics?.quality, palette: state.resolvedArtworkPalette, hasTrack: state.playback.track != nil)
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
        guard size.width > 0, size.height > 0 else { return }
        for index in 0..<56 {
            let x = (Double(index * 83 % 997) / 997 * size.width + time * Double(index % 3 + 1) * 0.7)
                .truncatingRemainder(dividingBy: size.width)
            let y = Double(index * 47 % 541) / 541 * size.height
            let bassBoost = state.allowsAmbientMotion ? Double(state.audio.bass) * 0.35 : 0
            let radius = 0.45 + Double(index % 4) * 0.28 + bassBoost
            let rect = CGRect(x: x, y: y, width: radius * 2, height: radius * 2)
            graphics.fill(Path(ellipseIn: rect), with: .color(.white.opacity(0.08 + Double(index % 5) * 0.025)))
        }
    }

    private func drawConstellation(graphics: GraphicsContext, line: TimedLine, nodes: [ConstellationNode]) {
        guard !nodes.isEmpty else { return }
        let position = state.playback.position
        let visibleIndices = line.words.indices.filter { line.words[$0].start <= position + 0.02 }
        let activeIndex = line.words.indices.first { position >= line.words[$0].start && position < line.words[$0].end }
        let referenceIndex = activeIndex ?? visibleIndices.last ?? 0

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
            let age = max(1, referenceIndex - index)
            let lineOpacity = max(0.18, 0.52 * pow(0.88, Double(age - 1)))
            graphics.stroke(path, with: .color(state.palette.accent.swiftUIColor.opacity(lineOpacity)), lineWidth: 1.2)
        }

        for (index, node) in nodes.enumerated() where index < line.words.count {
            let word = line.words[index]
            let isVisible = word.start <= position + 0.02
            let isActive = index == activeIndex
            let wordsAgo = max(0, referenceIndex - index)
            let metrics = ConstellationVisualMetrics.metrics(
                isVisible: isVisible,
                isActive: isActive,
                wordsAgo: wordsAgo,
                bass: state.audio.bass,
                allowsMotion: state.allowsAmbientMotion
            )

            let color = isActive ? state.palette.highlight.swiftUIColor : state.palette.primary.swiftUIColor
            let bloom = isActive
                ? 10 + (state.allowsAmbientMotion ? Double(state.audio.bass) * 8 : 2)
                : 3.5 * metrics.wordScale
            graphics.fill(
                Path(ellipseIn: CGRect(x: node.center.x - bloom, y: node.center.y - bloom, width: bloom * 2, height: bloom * 2)),
                with: .color(color.opacity(isVisible ? (isActive ? 0.24 : 0.12 * metrics.opacity) : 0.025))
            )

            if metrics.sparkleRadius > 0 {
                let starPath = ConstellationVisualMetrics.fourPointStar(center: node.center, outerRadius: metrics.sparkleRadius)
                graphics.fill(starPath, with: .color(.white.opacity(metrics.sparkleOpacity)))
                graphics.stroke(starPath, with: .color(color.opacity(metrics.sparkleOpacity * 0.7)), lineWidth: 0.75)
            }

            let radius = isActive ? 3.8 : max(1.4, 2.2 * metrics.wordScale)
            graphics.fill(
                Path(ellipseIn: CGRect(x: node.center.x - radius, y: node.center.y - radius, width: radius * 2, height: radius * 2)),
                with: .color(isVisible ? color.opacity(isActive ? 1 : metrics.opacity) : .white.opacity(0.12))
            )

            let baseLabelSize = min(
                max(12, node.labelRect.height * 0.85),
                TypographyResolver.scaled(min(28, node.labelRect.height * 0.58), settings: state.typography)
            )
            let labelSize = max(10, min(baseLabelSize * metrics.wordScale, node.labelRect.height * 1.15))
            graphics.draw(
                Text(word.text)
                    .font(TypographyResolver.fittedFont(points: labelSize, weight: isActive ? .bold : .medium, choice: state.typography.font))
                    .foregroundStyle(isActive ? .white : .white.opacity(metrics.opacity)),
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
