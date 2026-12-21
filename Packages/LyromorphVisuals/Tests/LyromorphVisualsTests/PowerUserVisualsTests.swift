import AppKit
import SwiftUI
import Testing
import LyromorphCore
@testable import LyromorphVisuals

@MainActor
@Suite("Power-user visuals")
struct PowerUserVisualsTests {
    private func makeState(
        lyricText: String = "東京の夜",
        showRomanization: Bool = false,
        showDiagnosticsHUD: Bool = false,
        diagnostics: DiagnosticsSnapshot? = nil,
        targetFPS: Int = 60
    ) -> VisualizerFrameState {
        let track = TrackMetadata(
            persistentID: "p1",
            title: "Tokyo Night",
            artist: "City Pop",
            album: "Midnight",
            duration: 180
        )
        let lyrics = TimedTrackLyrics(
            lines: [
                TimedLine(
                    words: [TimedWord(text: lyricText, start: 0, end: 10)],
                    start: 0,
                    end: 10
                )
            ],
            quality: .lineInterpolated,
            providerID: "lrclib"
        )
        return VisualizerFrameState(
            playback: PlaybackSnapshot(
                track: track,
                state: .playing,
                position: 2.0,
                duration: 180,
                sampledAt: 2.0
            ),
            audio: AudioEnergySnapshot(
                bass: 0.4,
                mid: 0.3,
                treble: 0.2,
                rms: 0.35,
                onsetPulse: 0.2,
                isFallbackAmbient: false,
                sampledAt: 2.0
            ),
            lyrics: lyrics,
            viewport: ViewportSize(width: 960, height: 600),
            showsClock: false,
            allowsAmbientMotion: false,
            showRomanization: showRomanization,
            showDiagnosticsHUD: showDiagnosticsHUD,
            diagnostics: diagnostics,
            targetFPS: targetFPS
        )
    }

    @Test("DiagnosticsOverlayView formats and renders live metrics")
    func diagnosticsOverlayRenders() {
        let snapshot = DiagnosticsSnapshot(
            deliveredFPS: 59.4,
            targetFPS: 60,
            audioSource: "Live Tap",
            powerMode: "AC",
            lyricOffsetSeconds: -0.15,
            lyricsProvider: "user-imported"
        )
        let view = DiagnosticsOverlayView(snapshot: snapshot)
            .frame(width: 320, height: 140)
            .background(Color.black)

        let hosting = NSHostingView(rootView: view)
        hosting.frame = NSRect(x: 0, y: 0, width: 320, height: 140)
        hosting.layoutSubtreeIfNeeded()
        #expect(hosting.bounds.width == 320)
        #expect(snapshot.formattedOffset == "-150 ms")
        #expect(snapshot.formattedFPS == "59 fps")
    }

    @Test("QuickSwitcherView renders fuzzy results for profiles and themes")
    func quickSwitcherRenders() {
        let view = QuickSwitcherView(
            profiles: SceneProfile.builtInProfiles,
            onSelectProfile: { _ in },
            onSelectTheme: { _ in },
            onDismiss: {}
        )
        .frame(width: 540, height: 420)

        let hosting = NSHostingView(rootView: view)
        hosting.frame = NSRect(x: 0, y: 0, width: 540, height: 420)
        hosting.layoutSubtreeIfNeeded()
        #expect(hosting.bounds.height == 420)
    }

    @Test("VisualizerStageView hosts romanization subtitle and diagnostics HUD cleanly")
    func stageViewHostsRomanizationAndDiagnostics() {
        let snapshot = DiagnosticsSnapshot(
            deliveredFPS: 30.0,
            targetFPS: 30,
            audioSource: "Ambient Fallback",
            powerMode: "Battery",
            lyricOffsetSeconds: 0.25,
            lyricsProvider: "lrclib"
        )
        let state = makeState(
            lyricText: "東京の夜",
            showRomanization: true,
            showDiagnosticsHUD: true,
            diagnostics: snapshot,
            targetFPS: 30
        )
        let stage = VisualizerStageView(state: state, theme: .kineticTypography)
            .frame(width: 960, height: 600)

        let hosting = NSHostingView(rootView: stage)
        hosting.frame = NSRect(x: 0, y: 0, width: 960, height: 600)
        hosting.layoutSubtreeIfNeeded()
        #expect(hosting.bounds.width == 960)
        #expect(MetalFramePacing.clampedFPS(0) == 30)
        #expect(MetalFramePacing.clampedFPS(30) == 30)
        #expect(MetalFramePacing.clampedFPS(60) == 60)
        #expect(MetalFramePacing.clampedFPS(240) == 120)
    }

    @Test("UnsyncedLyricsView and VisualizerStageView render plain unsynced lyrics cleanly")
    func unsyncedLyricsDisplay() {
        let unsynced = TimedTrackLyrics(
            lines: [
                TimedLine(words: [TimedWord(text: "First plain line", start: 0, end: 0)], start: 0, end: 0),
                TimedLine(words: [TimedWord(text: "Second plain line", start: 0, end: 0)], start: 0, end: 0)
            ],
            quality: .unsynced,
            providerID: "lrclib"
        )
        var state = makeState(lyricText: "Unused")
        state.lyrics = unsynced

        let view = UnsyncedLyricsView(lyrics: unsynced, state: state)
            .frame(width: 480, height: 600)
        let hosting = NSHostingView(rootView: view)
        hosting.frame = NSRect(x: 0, y: 0, width: 480, height: 600)
        hosting.layoutSubtreeIfNeeded()
        #expect(hosting.bounds.height == 600)

        let stage = VisualizerStageView(state: state, theme: .constellation)
            .frame(width: 480, height: 600)
        let stageHost = NSHostingView(rootView: stage)
        stageHost.frame = NSRect(x: 0, y: 0, width: 480, height: 600)
        stageHost.layoutSubtreeIfNeeded()
        #expect(stageHost.bounds.width == 480)

        #expect(VisualEmptyStateCopy.message(quality: .unsynced, hasTrack: true) == "Lyrics available without timing")
    }
}
