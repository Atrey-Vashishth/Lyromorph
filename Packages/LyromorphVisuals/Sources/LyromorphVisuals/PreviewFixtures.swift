#if DEBUG
import Foundation
import Observation
import LyromorphCore

@Observable
public final class MockVisualizerPlayer {
    public var state: VisualizerFrameState
    public init(state: VisualizerFrameState = .previewFastVocals) { self.state = state }
    public func useInstrumental() {
        state.lyrics = TimedTrackLyrics(lines: [], quality: .instrumental, providerID: "preview")
        state.enrichment = TrackEnrichment(cues: [], providerID: "preview")
    }
}

public extension VisualizerFrameState {
    static let previewFastVocals = VisualizerFrameState(
        playback: PlaybackSnapshot(track: .preview, state: .playing, position: 1.55, duration: 180, sampledAt: 0),
        audio: AudioEnergySnapshot(bass: 0.6, mid: 0.4, treble: 0.3, rms: 0.55, onsetPulse: 0.8, isFallbackAmbient: false, sampledAt: 0),
        lyrics: .preview,
        enrichment: TrackEnrichment(
            cues: [EnrichedCue(lineIndex: 0, wordIndex: 1, emoji: "🚗")],
            providerID: "preview"
        ),
        viewport: ViewportSize(width: 1_440, height: 900)
    )

    static let previewInstrumental = VisualizerFrameState(
        playback: PlaybackSnapshot(track: .preview, state: .playing, position: 40, duration: 180, sampledAt: 0),
        audio: .zero,
        lyrics: TimedTrackLyrics(lines: [], quality: .instrumental, providerID: "preview"),
        viewport: ViewportSize(width: 1_280, height: 800)
    )
}

private extension TrackMetadata {
    static let preview = TrackMetadata(
        persistentID: "preview",
        title: "Night Drive",
        artist: "Lyromorph Preview",
        album: "Neon Studies",
        duration: 180
    )
}

private extension TimedTrackLyrics {
    static let preview = TimedTrackLyrics(lines: [
        TimedLine(words: [
            TimedWord(text: "Night", start: 0, end: 0.7),
            TimedWord(text: "drive", start: 0.7, end: 1.4),
            TimedWord(text: "through", start: 1.4, end: 1.9),
            TimedWord(text: "Tokyo", start: 1.9, end: 2.6)
        ], start: 0, end: 3),
        TimedLine(words: [
            TimedWord(text: "City", start: 4, end: 4.5),
            TimedWord(text: "lights", start: 4.5, end: 5.2)
        ], start: 4, end: 6)
    ], quality: .wordSynced, providerID: "preview")
}
#endif
