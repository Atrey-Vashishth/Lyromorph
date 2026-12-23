import Foundation
import Testing
@testable import LyromorphCore

@Suite("Atelier feature models")
struct AtelierFeaturesTests {
    @Test("BPMEstimator detects steady 120 BPM onsets and locks breathing duration")
    func bpmEstimatorDetectsTempo() {
        var estimator = BPMEstimator()
        // 120 BPM = 0.5s beat interval
        for beat in 0..<8 {
            let t = Double(beat) * 0.5
            let hit = AudioEnergySnapshot(bass: 0.9, mid: 0.4, treble: 0.2, rms: 0.7, onsetPulse: 0.8, isFallbackAmbient: false, sampledAt: t)
            let gap = AudioEnergySnapshot(bass: 0.2, mid: 0.1, treble: 0.1, rms: 0.2, onsetPulse: 0.1, isFallbackAmbient: false, sampledAt: t + 0.2)
            estimator.ingest(audio: hit, now: t)
            estimator.ingest(audio: gap, now: t + 0.2)
        }
        #expect(estimator.currentBPM == 120)
        // 8 beats at 120 BPM = 4.0 seconds
        #expect(abs(estimator.breathingDuration - 4.0) < 0.01)

        // Fallback resets after stale timeout
        let fallback = AudioEnergySnapshot.zero
        estimator.ingest(audio: fallback, now: 20.0)
        #expect(estimator.currentBPM == nil)
        #expect(estimator.breathingDuration == 4.0)
    }

    @Test("ThemeRotationEngine cycles on track change and interval triggers")
    func themeRotationCycles() {
        let config = ThemeRotationConfig(
            isEnabled: true,
            themes: [.constellation, .styleVisual, .styleHalo],
            trigger: .onTrackChange
        )
        var engine = ThemeRotationEngine()
        engine.reset(currentTheme: .constellation, config: config, now: 0)
        #expect(engine.nextThemeOnTrackChange(config: config, now: 1) == .styleVisual)
        #expect(engine.nextThemeOnTrackChange(config: config, now: 2) == .styleHalo)
        #expect(engine.nextThemeOnTrackChange(config: config, now: 3) == .constellation)
        #expect(engine.nextThemeIfDue(config: config, now: 500) == nil)

        let timed = ThemeRotationConfig(
            isEnabled: true,
            themes: [.constellation, .styleVisual],
            trigger: .everyTwoMinutes
        )
        engine.reset(currentTheme: .constellation, config: timed, now: 100)
        #expect(engine.nextThemeIfDue(config: timed, now: 150) == nil)
        #expect(engine.nextThemeIfDue(config: timed, now: 221) == .styleVisual)
        #expect(engine.nextThemeIfDue(config: timed, now: 300) == nil)
        #expect(engine.nextThemeIfDue(config: timed, now: 342) == .constellation)
    }

    @Test("TapToTimeSession enforces monotonic stamps, undo, timed lyrics, and LRC export")
    func tapToTimeSessionExportsLRC() {
        var session = TapToTimeSession(lines: ["  First line  ", "", "Second line"])
        #expect(session.lines == ["First line", "Second line"])
        let first = session.stampCurrentLine(at: 12.34)
        #expect(first)
        let second = session.stampCurrentLine(at: 10.00) // clamped monotonic >= 12.39
        #expect(second)
        #expect(session.isComplete)
        let overflow = session.stampCurrentLine(at: 20.0)
        #expect(!overflow)

        let undone = session.stepBack()
        #expect(undone)
        #expect(!session.isComplete)
        let restamped = session.stampCurrentLine(at: 15.50)
        #expect(restamped)

        let timed = session.buildTimedLyrics(trackDuration: 60)
        #expect(timed.quality == .lineInterpolated)
        #expect(timed.lines.count == 2)
        #expect(timed.lines[0].text == "First line")
        #expect(timed.lines[1].start == 15.50)

        let lrc = session.exportLRC()
        #expect(lrc.contains("[00:12.34]First line"))
        #expect(lrc.contains("[00:15.50]Second line"))

        // Verify hundredths carry across second/minute boundaries (59.996 -> 01:00.00, not 00:59.00)
        var boundary = TapToTimeSession(lines: ["Carry"])
        let carryOK = boundary.stampCurrentLine(at: 59.996)
        #expect(carryOK)
        #expect(boundary.exportLRC() == "[01:00.00]Carry")
    }

    @Test("MiniPlayerConfig persists custom origin and decodes legacy JSON safely")
    func miniPlayerConfigCustomOrigin() throws {
        let config = MiniPlayerConfig(isEnabled: true, pinBesideNotch: false, floatPlayerWindowOnTop: true, customOriginX: 120.5, customOriginY: 340.25)
        let data = try JSONEncoder().encode(config)
        let decoded = try JSONDecoder().decode(MiniPlayerConfig.self, from: data)
        #expect(decoded == config)

        let legacy = try JSONDecoder().decode(MiniPlayerConfig.self, from: Data(#"{"isEnabled":true}"#.utf8))
        #expect(legacy.isEnabled == true)
        #expect(legacy.customOriginX == nil)
        #expect(legacy.customOriginY == nil)
    }

    @Test("SleepTimerPolicy computes gentle 15s fade factor and remaining formatting")
    func sleepTimerPolicy() {
        #expect(SleepTimerPolicy.fadeVolumeFactor(remainingSeconds: 20) == 1.0)
        #expect(abs(SleepTimerPolicy.fadeVolumeFactor(remainingSeconds: 7.5) - 0.5) < 0.001)
        #expect(SleepTimerPolicy.fadeVolumeFactor(remainingSeconds: 0) == 0.0)
        #expect(SleepTimerPolicy.formattedRemaining(0) == "0:00")
        #expect(SleepTimerPolicy.formattedRemaining(61.2) == "1:02")
    }

    @Test("LyromorphDeepLink parses supported automation URLs and rejects invalid ones")
    func deepLinkParsing() {
        #expect(LyromorphDeepLink.parse(URL(string: "lyromorph://open")!) == .open)
        #expect(LyromorphDeepLink.parse(URL(string: "lyromorph://toggle-display")!) == .toggleDisplay)
        #expect(LyromorphDeepLink.parse(URL(string: "lyromorph://toggle-floating")!) == .toggleFloatingLyrics)
        #expect(LyromorphDeepLink.parse(URL(string: "lyromorph://toggle-mini")!) == .toggleMiniPlayer)
        #expect(LyromorphDeepLink.parse(URL(string: "lyromorph://toggle-wallpaper")!) == .toggleWallpaper)
        #expect(LyromorphDeepLink.parse(URL(string: "lyromorph://lyrics")!) == .showLyrics)
        #expect(LyromorphDeepLink.parse(URL(string: "lyromorph://export-card")!) == .exportCard)
        #expect(LyromorphDeepLink.parse(URL(string: "lyromorph://theme/constellation")!) == .selectTheme(.constellation))
        #expect(LyromorphDeepLink.parse(URL(string: "lyromorph://scene/Late%20Night")!) == .applyScene("Late Night"))
        #expect(LyromorphDeepLink.parse(URL(string: "lyromorph://sleep/30")!) == .sleepTimer(minutes: 30))
        #expect(LyromorphDeepLink.parse(URL(string: "lyromorph://sleep/off")!) == .sleepTimer(minutes: 0))
        #expect(LyromorphDeepLink.parse(URL(string: "https://example.com/open")!) == nil)
        #expect(LyromorphDeepLink.parse(URL(string: "lyromorph://theme/not-a-theme")!) == nil)
        #expect(LyromorphDeepLink.parse(URL(string: "lyromorph://sleep/999")!) == nil)
    }

    @Test("AppSettings round-trips Atelier fields and decodes legacy JSON safely")
    func settingsRoundTripAndLegacyDecode() throws {
        var settings = AppSettings()
        settings.desktopWallpaper = DesktopWallpaperConfig(isEnabled: true, dimWhenPaused: false, opacity: 0.72)
        settings.notificationToast = NotificationToastConfig(isEnabled: true, durationSeconds: 4.5, showMenuBarWaveform: true)
        settings.themeRotation = ThemeRotationConfig(isEnabled: true, themes: [.constellation, .styleHalo], trigger: .everyFiveMinutes)
        settings.tempoLockedBreathing = false

        let encoded = try JSONEncoder().encode(settings)
        let decoded = try JSONDecoder().decode(AppSettings.self, from: encoded)
        #expect(decoded.desktopWallpaper == settings.desktopWallpaper)
        #expect(decoded.notificationToast == settings.notificationToast)
        #expect(decoded.themeRotation == settings.themeRotation)
        #expect(decoded.tempoLockedBreathing == false)

        var jsonObject = try #require(try JSONSerialization.jsonObject(with: encoded) as? [String: Any])
        jsonObject.removeValue(forKey: "desktopWallpaper")
        jsonObject.removeValue(forKey: "notificationToast")
        jsonObject.removeValue(forKey: "themeRotation")
        jsonObject.removeValue(forKey: "tempoLockedBreathing")
        let legacyData = try JSONSerialization.data(withJSONObject: jsonObject)
        let legacy = try JSONDecoder().decode(AppSettings.self, from: legacyData)
        #expect(legacy.desktopWallpaper.isEnabled == false)
        #expect(legacy.notificationToast.isEnabled == false)
        #expect(legacy.themeRotation.isEnabled == false)
        #expect(legacy.tempoLockedBreathing == true)
    }
}
