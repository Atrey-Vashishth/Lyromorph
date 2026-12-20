import Foundation
import Testing
@testable import LyromorphCore

@Suite("Power-user core models and policies")
struct PowerUserModelsTests {
    @Test("TimedTrackLyrics shifts line and word timestamps and clamps at zero")
    func timedTrackLyricsShift() {
        let line1 = TimedLine(
            words: [
                TimedWord(text: "Hello", start: 1.0, end: 1.5),
                TimedWord(text: "world", start: 1.5, end: 2.2)
            ],
            start: 1.0,
            end: 2.2
        )
        let line2 = TimedLine(
            words: [TimedWord(text: "Again", start: 0.2, end: 0.8)],
            start: 0.2,
            end: 0.8
        )
        let lyrics = TimedTrackLyrics(lines: [line1, line2], quality: .wordSynced, providerID: "lrclib")

        let forward = lyrics.shifted(by: 0.5)
        #expect(forward.quality == .wordSynced)
        #expect(forward.providerID == "lrclib")
        #expect(abs(forward.lines[0].start - 0.7) < 0.0001)
        #expect(abs(forward.lines[0].end - 1.3) < 0.0001)
        #expect(abs(forward.lines[1].words[0].start - 1.5) < 0.0001)
        #expect(abs(forward.lines[1].words[1].end - 2.7) < 0.0001)

        let clamped = lyrics.shifted(by: -1.5)
        #expect(clamped.lines[0].start == 0)
        #expect(clamped.lines[0].end == 0)
        #expect(clamped.lines[1].start == 0)
        #expect(abs(clamped.lines[1].end - 0.7) < 0.0001)
        #expect(clamped.lines[1].words[0].start == 0)
        #expect(clamped.lines[1].words[0].end == 0)
        #expect(clamped.lines[1].words[1].start == 0)
        #expect(abs(clamped.lines[1].words[1].end - 0.7) < 0.0001)

        let nonFinite = lyrics.shifted(by: .nan)
        #expect(nonFinite == lyrics)
    }

    @Test("CachedTrackData clamps lyricTimingOffset and decodes legacy JSON as zero")
    func cachedTrackDataTimingOffset() throws {
        let lyrics = TimedTrackLyrics(lines: [], quality: .instrumental, providerID: "none")
        let enrichment = TrackEnrichment(cues: [], providerID: "none")

        let tooHigh = CachedTrackData(lyrics: lyrics, enrichment: enrichment, lyricTimingOffset: 5.0)
        let tooLow = CachedTrackData(lyrics: lyrics, enrichment: enrichment, lyricTimingOffset: -5.0)
        let nan = CachedTrackData(lyrics: lyrics, enrichment: enrichment, lyricTimingOffset: .nan)
        #expect(tooHigh.lyricTimingOffset == 2.0)
        #expect(tooLow.lyricTimingOffset == -2.0)
        #expect(nan.lyricTimingOffset == 0)

        let legacyJSON = """
        {
          "schemaVersion": 1,
          "cachedAt": 0,
          "lyrics": { "lines": [], "quality": "instrumental", "providerID": "none" },
          "enrichment": { "cues": [], "providerID": "none" }
        }
        """
        let decoded = try JSONDecoder().decode(CachedTrackData.self, from: Data(legacyJSON.utf8))
        #expect(decoded.schemaVersion == 1)
        #expect(decoded.lyricTimingOffset == 0)
    }

    @Test("LyricRomanizer skips Latin text and transliterates CJK, Hangul, and Cyrillic")
    func lyricRomanizerTransformsScripts() {
        #expect(LyricRomanizer.romanize("") == nil)
        #expect(LyricRomanizer.romanize("   ") == nil)
        #expect(LyricRomanizer.romanize("Hello world 123!") == nil)
        #expect(LyricRomanizer.romanize("Café naïve résumé") == nil)

        let ja = LyricRomanizer.romanize("東京の夜")
        #expect(ja != nil)
        #expect(ja != "東京の夜")
        #expect(ja?.containsLatinLetters == true)

        let ko = LyricRomanizer.romanize("사랑해")
        #expect(ko != nil)
        #expect(ko != "사랑해")
        #expect(ko?.containsLatinLetters == true)

        let ru = LyricRomanizer.romanize("Привет мир")
        #expect(ru != nil)
        #expect(ru != "Привет мир")
        #expect(ru?.lowercased().contains("privet") == true)
    }

    @Test("SceneProfile provides 4 built-in presets and round-trips JSON")
    func sceneProfilePresetsAndCodable() throws {
        let presets = SceneProfile.builtInProfiles
        #expect(presets.count == 4)
        #expect(Set(presets.map(\.id)).count == 4)
        #expect(presets.allSatisfy { $0.isBuiltIn })

        let custom = SceneProfile(
            id: "custom-1",
            name: "Late Vinyl",
            theme: .styleEcho,
            backgroundMode: .fullBleedArtwork,
            showsClock: true,
            edgeGlowEnabled: true,
            edgeGlowStyle: .auroraDrift,
            isBuiltIn: false
        )
        let data = try JSONEncoder().encode(custom)
        let decoded = try JSONDecoder().decode(SceneProfile.self, from: data)
        #expect(decoded == custom)

        let settings = custom.applied(to: AppSettings())
        #expect(settings.selectedTheme == .styleEcho)
        #expect(settings.backgroundMode == .fullBleedArtwork)
        #expect(settings.showsClock == true)
        #expect(settings.edgeGlow.isEnabled == true)
        #expect(settings.edgeGlow.animationStyle == .auroraDrift)
    }

    @Test("QuickSwitcherSearch ranks profiles and themes fuzzily")
    func quickSwitcherFuzzySearch() {
        let profiles = SceneProfile.builtInProfiles
        let all = QuickSwitcherSearch.search(query: "", profiles: profiles)
        #expect(all.count == profiles.count + VisualizerThemeKind.allCases.count)
        #expect(all.prefix(profiles.count).allSatisfy { $0.kind == .profile })

        let neon = QuickSwitcherSearch.search(query: "neon", profiles: profiles)
        #expect(neon.first?.kind == .profile)
        #expect(neon.first?.title == "Neon Drive")

        let fuzzy = QuickSwitcherSearch.search(query: "kty", profiles: profiles)
        #expect(fuzzy.contains { $0.theme == .kineticTypography })

        let emptyMatch = QuickSwitcherSearch.search(query: "zzzz-no-match-999", profiles: profiles)
        #expect(emptyMatch.isEmpty)
    }

    @Test("AudioGainSettings clamps, gates, scales bands, and leaves fallback ambient untouched")
    func audioGainApplication() {
        let clamped = AudioGainSettings(sensitivity: 10.0, noiseGate: 0.9)
        #expect(clamped.sensitivity == 2.5)
        #expect(clamped.noiseGate == 0.25)

        let lowClamped = AudioGainSettings(sensitivity: -1.0, noiseGate: -0.5)
        #expect(lowClamped.sensitivity == 0.5)
        #expect(lowClamped.noiseGate == 0.0)

        var bands = Array(repeating: Float(0.05), count: AudioEnergySnapshot.spectrumBandCount)
        bands[0] = 0.4
        bands[1] = 0.8
        let live = AudioEnergySnapshot(
            bass: 0.5,
            mid: 0.08,
            treble: 0.7,
            rms: 0.3,
            onsetPulse: 0.05,
            isFallbackAmbient: false,
            sampledAt: 12.0,
            spectrumBands: bands
        )
        let gain = AudioGainSettings(sensitivity: 1.5, noiseGate: 0.1)
        let adjusted = gain.apply(to: live)
        #expect(abs(adjusted.bass - 0.75) < 0.0001)
        #expect(adjusted.mid == 0)
        #expect(adjusted.treble == 1.0)
        #expect(abs(adjusted.rms - 0.45) < 0.0001)
        #expect(adjusted.onsetPulse == 0)
        #expect(abs(adjusted.spectrumBands[0] - 0.6) < 0.0001)
        #expect(adjusted.spectrumBands[1] == 1.0)
        #expect(adjusted.spectrumBands[2] == 0)
        #expect(adjusted.isFallbackAmbient == false)

        let fallback = AudioEnergySnapshot(
            bass: 0.2,
            mid: 0.15,
            treble: 0.1,
            rms: 0.18,
            onsetPulse: 0.05,
            isFallbackAmbient: true,
            sampledAt: 13.0,
            spectrumBands: bands
        )
        #expect(gain.apply(to: fallback) == fallback)
    }

    @Test("PowerPacingPolicy selects expected FPS and frame loop interval")
    func powerPacingPolicyDecisions() {
        #expect(PowerPacingPolicy.targetFPS(allowsMotion: false, isLowPowerMode: false, isOnBattery: false, batterySaverEnabled: true) == 0)
        #expect(PowerPacingPolicy.targetFPS(allowsMotion: true, isLowPowerMode: true, isOnBattery: false, batterySaverEnabled: false) == 30)
        #expect(PowerPacingPolicy.targetFPS(allowsMotion: true, isLowPowerMode: false, isOnBattery: true, batterySaverEnabled: true) == 30)
        #expect(PowerPacingPolicy.targetFPS(allowsMotion: true, isLowPowerMode: false, isOnBattery: true, batterySaverEnabled: false) == 60)
        #expect(PowerPacingPolicy.targetFPS(allowsMotion: true, isLowPowerMode: false, isOnBattery: false, batterySaverEnabled: true) == 60)

        #expect(PowerPacingPolicy.frameLoopIntervalMilliseconds(targetFPS: 0) == 33)
        #expect(PowerPacingPolicy.frameLoopIntervalMilliseconds(targetFPS: 30) == 33)
        #expect(PowerPacingPolicy.frameLoopIntervalMilliseconds(targetFPS: 60) == 8)
    }

    @Test("MenuBarTickerFormatter collapses whitespace and truncates cleanly")
    func menuBarTickerFormatting() {
        #expect(MenuBarTickerFormatter.format(line: nil) == nil)
        #expect(MenuBarTickerFormatter.format(line: "   \n\t  ") == nil)
        #expect(MenuBarTickerFormatter.format(line: "  Hello\n  world  ") == "Hello world")
        let truncated = MenuBarTickerFormatter.format(line: "This is a very long lyric line that should be truncated cleanly", maxCharacters: 24)
        #expect(truncated != nil)
        #expect((truncated?.count ?? 0) <= 24)
        #expect(truncated?.hasSuffix("…") == true)
    }

    @Test("AppSettings decodes legacy JSON with safe defaults for power-user fields")
    func appSettingsLegacyDecodeDefaults() throws {
        let legacyJSON = """
        {
          "edgeGlow": {
            "isEnabled": true,
            "thickness": 0.35,
            "intensity": 0.8,
            "animationStyle": "flowingGradient",
            "colorMode": { "dynamicAlbumArt": {} },
            "audioReactivity": 0.65,
            "cornerRadius": 28,
            "speed": 1.0
          },
          "selectedTheme": "constellation",
          "showsClock": true,
          "displayMode": "single",
          "screensaverTimeout": 180,
          "allowScreensaverWhenPaused": false,
          "backdropMode": "ambientCanvas",
          "appleTTMLProviderEnabled": false,
          "llmEnrichmentEnabled": false
        }
        """
        let decoded = try JSONDecoder().decode(AppSettings.self, from: Data(legacyJSON.utf8))
        #expect(decoded.showRomanization == false)
        #expect(decoded.showMenuBarLyricTicker == false)
        #expect(decoded.showDiagnosticsHUD == false)
        #expect(decoded.batterySaverFramePacing == true)
        #expect(decoded.audioGain == AudioGainSettings())
        #expect(decoded.customSceneProfiles.isEmpty)
    }
}

private extension String {
    var containsLatinLetters: Bool {
        range(of: #"\p{Latin}"#, options: .regularExpression) != nil
    }
}
