import Foundation
import LyromorphCore

public struct PresentationWord: Equatable, Sendable {
    public let text: String
    public let originalIndex: Int
    public let start: TimeInterval
    public let end: TimeInterval
    public let revealProgress: Double
}

public struct PresentationFrame: Equatable, Sendable {
    public let trackID: String
    public let lyrics: TimedTrackLyrics
    public let lineIndex: Int
    public let lineText: String
    public let words: [PresentationWord]
    public let playbackPosition: TimeInterval
    public let enrichment: TrackEnrichment?
    public let artworkData: Data?
    public let palette: ColorPalette
    public let viewport: ViewportSize
    public let audio: AudioEnergySnapshot
    public let allowsAmbientMotion: Bool
    public let typography: TypographySettings
    public let targetFPS: Int

    public var quality: SyncQuality {
        lyrics.quality
    }

    public init?(state: VisualizerFrameState) {
        guard let lyrics = state.lyrics,
              lyrics.quality != .instrumental,
              let lineIndex = LyricsTimeline.activeLine(in: lyrics, at: state.playback.position),
              !lyrics.lines[lineIndex].words.isEmpty else {
            return nil
        }

        let line = lyrics.lines[lineIndex]
        self.trackID = state.playback.track?.persistentID ?? ""
        self.lyrics = lyrics
        self.lineIndex = lineIndex
        self.lineText = line.text

        var revealedCount = 0
        for word in line.words {
            let revealProgress = PresentationPrimitives.progress(
                position: state.playback.position,
                start: word.start,
                end: word.end
            )
            guard revealProgress > 0 || (revealedCount == 0 && state.playback.position >= word.start) else { break }
            revealedCount += 1
        }
        self.words = WordLayoutEngine.visibleWords(count: revealedCount).map { index in
            let word = line.words[index]
            return PresentationWord(
                text: word.text,
                originalIndex: index,
                start: word.start,
                end: word.end,
                revealProgress: PresentationPrimitives.progress(
                    position: state.playback.position,
                    start: word.start,
                    end: word.end
                )
            )
        }
        self.playbackPosition = state.playback.position
        self.enrichment = state.enrichment
        self.artworkData = state.playback.track?.artworkData
        self.palette = state.palette
        self.viewport = state.viewport
        self.audio = state.audio
        self.allowsAmbientMotion = state.allowsAmbientMotion
        self.typography = state.typography
        self.targetFPS = state.targetFPS
    }
}
