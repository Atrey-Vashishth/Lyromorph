import Foundation
import Testing
@testable import LyromorphCore

@Suite("Studio features core models and policies")
struct StudioFeaturesTests {
    @Test("FloatingLyricsConfig clamps opacity and decodes safely")
    func floatingLyricsConfigClamping() throws {
        let low = FloatingLyricsConfig(opacity: 0.1)
        #expect(low.opacity == 0.4)
        let high = FloatingLyricsConfig(opacity: 2.0)
        #expect(high.opacity == 1.0)
        let nan = FloatingLyricsConfig(customOriginX: .nan, customOriginY: .infinity, opacity: .nan)
        #expect(nan.customOriginX == nil)
        #expect(nan.customOriginY == nil)
        #expect(nan.opacity == 0.92)
    }

    @Test("AppSettings round-trips all studio fields and tolerates unknown pinned themes")
    func appSettingsRoundTripAndLegacyDecoding() throws {
        var settings = AppSettings()
        settings.floatingLyrics = FloatingLyricsConfig(isEnabled: true, clickThrough: false, position: .top, opacity: 0.85)
        settings.miniPlayer = MiniPlayerConfig(isEnabled: true, pinBesideNotch: false, floatPlayerWindowOnTop: true)
        settings.showLyricTranslation = true
        settings.translationTargetLanguage = "es"
        settings.autoThemeByEnergy = true
        settings.pinnedThemesByTrackID = ["TRACK-1": .styleVisual]
        settings.playbackSource = .spotify
        settings.launchAtLogin = true
        settings.autoHideWhenPausedSeconds = 30

        let encoded = try JSONEncoder().encode(settings)
        let decoded = try JSONDecoder().decode(AppSettings.self, from: encoded)
        #expect(decoded.floatingLyrics == settings.floatingLyrics)
        #expect(decoded.miniPlayer == settings.miniPlayer)
        #expect(decoded.showLyricTranslation == true)
        #expect(decoded.translationTargetLanguage == "es")
        #expect(decoded.autoThemeByEnergy == true)
        #expect(decoded.pinnedThemesByTrackID["TRACK-1"] == .styleVisual)
        #expect(decoded.playbackSource == .spotify)
        #expect(decoded.launchAtLogin == true)
        #expect(decoded.autoHideWhenPausedSeconds == 30)

        var jsonObject = try JSONSerialization.jsonObject(with: encoded) as! [String: Any]
        jsonObject["pinnedThemesByTrackID"] = ["TRACK-1": "styleVisual", "TRACK-OLD": "deletedFutureTheme"]
        let patchedData = try JSONSerialization.data(withJSONObject: jsonObject)
        let patched = try JSONDecoder().decode(AppSettings.self, from: patchedData)
        #expect(patched.pinnedThemesByTrackID.count == 1)
        #expect(patched.pinnedThemesByTrackID["TRACK-1"] == .styleVisual)
    }

    @Test("VibeThemeSelector enforces dwell hysteresis, ignores fallback ambient, and respects pins")
    func vibeThemeSelectorBehavior() {
        var selector = VibeThemeSelector(dwellSeconds: 15.0)
        let fallback = AudioEnergySnapshot(bass: 0.9, mid: 0.9, treble: 0.9, rms: 0.9, onsetPulse: 0.9, isFallbackAmbient: true, sampledAt: 0)
        #expect(selector.recommendedTheme(for: fallback, now: 1, pinnedTheme: nil) == nil)

        let calm = AudioEnergySnapshot(bass: 0.1, mid: 0.1, treble: 0.1, rms: 0.1, onsetPulse: 0.1, isFallbackAmbient: false, sampledAt: 2)
        #expect(selector.recommendedTheme(for: calm, now: 2, pinnedTheme: nil) == .constellation)

        let hype = AudioEnergySnapshot(bass: 0.9, mid: 0.8, treble: 0.7, rms: 0.85, onsetPulse: 0.8, isFallbackAmbient: false, sampledAt: 5)
        // Starts dwell timer at t=5; must not switch before t=20
        #expect(selector.recommendedTheme(for: hype, now: 5, pinnedTheme: nil) == nil)
        #expect(selector.recommendedTheme(for: hype, now: 12, pinnedTheme: nil) == nil)
        #expect(selector.recommendedTheme(for: hype, now: 20, pinnedTheme: nil) == .kineticTypography)

        // Pinned theme overrides immediately
        #expect(selector.recommendedTheme(for: calm, now: 21, pinnedTheme: .messagesMap) == .messagesMap)
    }

    @Test("AutoHideOnPausePolicy triggers only after timeout while paused")
    func autoHideOnPausePolicy() {
        #expect(AutoHideOnPausePolicy.shouldAutoHide(isPlaying: true, pausedSince: 0, now: 100, timeoutSeconds: 15) == false)
        #expect(AutoHideOnPausePolicy.shouldAutoHide(isPlaying: false, pausedSince: 10, now: 24, timeoutSeconds: 15) == false)
        #expect(AutoHideOnPausePolicy.shouldAutoHide(isPlaying: false, pausedSince: 10, now: 25, timeoutSeconds: 15) == true)
        #expect(AutoHideOnPausePolicy.shouldAutoHide(isPlaying: false, pausedSince: 10, now: 100, timeoutSeconds: 0) == false)
    }

    @Test("LyricCardAspectRatio exposes expected pixel sizes")
    func lyricCardSizes() {
        #expect(LyricCardAspectRatio.square.pixelSize.width == 1_080)
        #expect(LyricCardAspectRatio.square.pixelSize.height == 1_080)
        #expect(LyricCardAspectRatio.story.pixelSize.width == 1_080)
        #expect(LyricCardAspectRatio.story.pixelSize.height == 1_920)
    }
}
