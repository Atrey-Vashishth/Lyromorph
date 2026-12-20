import Foundation
import LyromorphCore

public enum SyntheticLyricsPreview {
    public static let duration: TimeInterval = 24

    public static func frameState(
        at position: TimeInterval,
        viewport: ViewportSize,
        typography: TypographySettings
    ) -> VisualizerFrameState {
        let position = normalizedPosition(position)
        let track = TrackMetadata(
            persistentID: "synthetic-lyrics-preview",
            title: "Paper Lanterns",
            artist: "Local Synthetic Fixture",
            album: "Original Test Lyrics",
            duration: duration
        )
        return VisualizerFrameState(
            playback: PlaybackSnapshot(
                track: track,
                state: .playing,
                position: position,
                duration: duration,
                sampledAt: position
            ),
            audio: .zero,
            lyrics: fixture,
            palette: palette,
            edgeGlow: EdgeGlowConfig(isEnabled: false),
            viewport: viewport,
            showsClock: false,
            typography: typography
        )
    }

    private static func normalizedPosition(_ position: TimeInterval) -> TimeInterval {
        guard position.isFinite, position > 0 else { return 0 }
        return position.truncatingRemainder(dividingBy: duration)
    }

    private static let palette = ColorPalette(
        primary: RGBColor(red: 0.95, green: 0.62, blue: 0.28),
        secondary: RGBColor(red: 0.24, green: 0.42, blue: 0.68),
        accent: RGBColor(red: 0.56, green: 0.86, blue: 0.9),
        deepBackground: RGBColor(red: 0.025, green: 0.035, blue: 0.075)
    )

    private static let fixture = TimedTrackLyrics(lines: [
        TimedLine(words: [
            TimedWord(text: "Paper", start: 0, end: 1.5),
            TimedWord(text: "lanterns", start: 1.5, end: 3),
            TimedWord(text: "drift", start: 3, end: 4.5),
            TimedWord(text: "above", start: 4.5, end: 6)
        ]),
        TimedLine(words: [
            TimedWord(text: "Silver", start: 6, end: 7.5),
            TimedWord(text: "ripples", start: 7.5, end: 9),
            TimedWord(text: "count", start: 9, end: 10.5),
            TimedWord(text: "the", start: 10.5, end: 11),
            TimedWord(text: "rain", start: 11, end: 12)
        ]),
        TimedLine(words: [
            TimedWord(text: "A", start: 12, end: 12.5),
            TimedWord(text: "patient", start: 12.5, end: 14),
            TimedWord(text: "sparrow", start: 14, end: 15.5),
            TimedWord(text: "folds", start: 15.5, end: 17),
            TimedWord(text: "the", start: 17, end: 17.5),
            TimedWord(text: "dawn", start: 17.5, end: 18)
        ]),
        TimedLine(words: [
            TimedWord(text: "We", start: 18, end: 18.5),
            TimedWord(text: "trade", start: 18.5, end: 20),
            TimedWord(text: "our", start: 20, end: 20.5),
            TimedWord(text: "names", start: 20.5, end: 22),
            TimedWord(text: "for", start: 22, end: 22.5),
            TimedWord(text: "rain", start: 22.5, end: 24)
        ])
    ], quality: .wordSynced, providerID: "synthetic-preview")
}
