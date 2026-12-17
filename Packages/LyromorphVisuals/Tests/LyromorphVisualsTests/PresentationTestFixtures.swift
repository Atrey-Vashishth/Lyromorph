import Foundation
import LyromorphCore

extension VisualizerFrameState {
    static func presentationFixture(
        position: TimeInterval,
        allowsAmbientMotion: Bool = true,
        words: [TimedWord]? = nil,
        trackID: String = "fixture-track",
        viewport: ViewportSize = ViewportSize(width: 640, height: 360),
        artworkData: Data? = nil
    ) -> VisualizerFrameState {
        let words = words ?? [
            TimedWord(text: "one", start: 0, end: 1),
            TimedWord(text: "two", start: 1, end: 2)
        ]
        let duration = max(2, words.map(\.end).max() ?? 2)
        let track = TrackMetadata(
            persistentID: trackID,
            title: "Fixture Track",
            artist: "Fixture Artist",
            album: "Fixture Album",
            duration: duration,
            artworkData: artworkData
        )
        let lyrics = TimedTrackLyrics(
            lines: [TimedLine(words: words)],
            quality: .wordSynced,
            providerID: "fixture"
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
            lyrics: lyrics,
            viewport: viewport,
            allowsAmbientMotion: allowsAmbientMotion
        )
    }
}
