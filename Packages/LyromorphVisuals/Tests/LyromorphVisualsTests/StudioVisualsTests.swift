import AppKit
import SwiftUI
import Testing
@testable import LyromorphVisuals
import LyromorphCore

@Suite("Studio visual components")
struct StudioVisualsTests {
    @Test("LyricCardExporter renders valid 1080x1080 and 1080x1920 PNG cards")
    @MainActor
    func lyricCardExporterProducesPNG() throws {
        let palette = ColorPalette(
            primary: LyromorphCore.RGBColor(red: 0.78, green: 0.18, blue: 0.22),
            secondary: LyromorphCore.RGBColor(red: 0.35, green: 0.08, blue: 0.12),
            accent: LyromorphCore.RGBColor(red: 0.96, green: 0.56, blue: 0.28),
            deepBackground: LyromorphCore.RGBColor(red: 0.04, green: 0.03, blue: 0.035)
        )
        for ratio in LyricCardAspectRatio.allCases {
            let payload = LyricCardPayload(
                title: "Champakali",
                artist: "Arpit Bala",
                album: "Keychain Laalu",
                artworkData: nil,
                palette: palette,
                selectedLines: ["Ek hawa chali mehki champakali", "Ek sote se man ko yun utha diya"],
                typography: TypographySettings(font: .sfRounded, textScale: 1.0),
                aspectRatio: ratio
            )
            let png = try #require(LyricCardExporter.renderPNG(payload: payload))
            let image = try #require(NSBitmapImageRep(data: png))
            #expect(image.pixelsWide == ratio.pixelSize.width)
            #expect(image.pixelsHigh == ratio.pixelSize.height)
        }
    }

    @Test("Karaoke, FloatingLyrics, MiniPlayerPill, and VersionPicker render cleanly")
    @MainActor
    func studioViewsRender() throws {
        var state = VisualizerFrameState.presentationFixture(position: 0.5)
        state.showRomanization = true
        state.showTranslation = true
        state.translatedLines = [0: "Translated first line"]

        #expect(ImageRenderer(content: KaraokeLyricsSheetView(state: state, onSeek: { _ in }).frame(width: 600, height: 500)).cgImage != nil)
        #expect(ImageRenderer(content: FloatingLyricsView(state: state, config: FloatingLyricsConfig(isEnabled: true, clickThrough: false))).cgImage != nil)
        #expect(ImageRenderer(content: MiniPlayerPillView(state: state)).cgImage != nil)

        let candidate = LyricsCandidate(
            id: "cand-1",
            title: "Song",
            artist: "Artist",
            album: "Album",
            duration: 180,
            quality: .lineInterpolated,
            providerID: "lrclib",
            lyrics: state.lyrics!
        )
        let picker = LyricsVersionPickerView(
            trackTitle: "Song",
            candidates: [candidate],
            isLoading: false,
            onSelect: { _ in },
            onRefresh: {},
            onDismiss: {}
        )
        #expect(ImageRenderer(content: picker).cgImage != nil)
    }
}
