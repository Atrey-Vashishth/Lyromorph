import SwiftUI
import Testing
@testable import LyromorphVisuals
import LyromorphCore

@Suite("Atelier visual components")
struct AtelierVisualsTests {
    @Test("TrackChangeToastView, LyricJournalView, TapToTimeEditorView, and DiagnosticsOverlayView with BPM render")
    @MainActor
    func atelierViewsRender() {
        let track = TrackMetadata(persistentID: "A1", title: "Midnight Rain", artist: "Artist", album: "Album", duration: 200)
        let palette = ColorPalette.neutral

        #expect(ImageRenderer(content: TrackChangeToastView(track: track, palette: palette).frame(width: 300, height: 64)).cgImage != nil)

        let quote = SavedLyricQuote(
            text: "Lines linger in the dark",
            trackID: "A1",
            trackTitle: "Midnight Rain",
            artist: "Artist",
            album: "Album",
            timestamp: 42
        )
        let history = ListeningHistoryEntry(
            trackID: "A1",
            title: "Midnight Rain",
            artist: "Artist",
            album: "Album",
            playCount: 3
        )
        #expect(ImageRenderer(content: LyricJournalView(quotes: [quote], history: [history], currentTrackID: "A1")).cgImage != nil)

        let editor = TapToTimeEditorView(
            trackTitle: "Midnight Rain",
            trackDuration: 200,
            initialLines: ["First line", "Second line"],
            currentPosition: { 12.5 },
            isPlaying: true,
            onTogglePlayPause: {},
            onSave: { _ in },
            onDismiss: {}
        )
        #expect(ImageRenderer(content: editor).cgImage != nil)

        let diag = DiagnosticsSnapshot(
            deliveredFPS: 60,
            targetFPS: 60,
            audioSource: "Live Tap",
            powerMode: "AC Power",
            lyricOffsetSeconds: 0.05,
            lyricsProvider: "lrclib",
            detectedBPM: 124
        )
        #expect(ImageRenderer(content: DiagnosticsOverlayView(snapshot: diag)).cgImage != nil)

        let cardWithOverride = LyricCardExportSheet(
            track: track,
            lyrics: nil,
            palette: palette,
            typography: TypographySettings(font: .sfRounded, textScale: 1.0),
            overrideLines: ["Saved quote line"],
            onDismiss: {}
        )
        #expect(ImageRenderer(content: cardWithOverride).cgImage != nil)

        let stageWithoutControls = VisualizerStageView(
            state: VisualizerFrameState.presentationFixture(position: 0.5),
            theme: .constellation,
            showsDedicatedControls: false,
            diagnosticsTopPadding: 54,
            diagnosticsAlignment: .topTrailing
        )
        #expect(ImageRenderer(content: stageWithoutControls.frame(width: 400, height: 600)).cgImage != nil)

        let embeddedPanel = VisualSettingsPanel(
            settings: .constant(AppSettings()),
            embeddedInSettings: true,
            onTestLyrics: {},
            onAdvancedSettings: {}
        )
        #expect(ImageRenderer(content: embeddedPanel.frame(width: 660, height: 520)).cgImage != nil)
    }
}
