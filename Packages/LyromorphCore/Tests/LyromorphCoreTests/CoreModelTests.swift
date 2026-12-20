import XCTest
@testable import LyromorphCore

final class CoreModelTests: XCTestCase {
    func testTimedWordNormalizesInvalidBounds() {
        let word = TimedWord(text: "night", start: -.infinity, end: -2)
        XCTAssertEqual(word.start, 0)
        XCTAssertEqual(word.end, 0)
        XCTAssertTrue(word.isValid)

        let reversed = TimedWord(text: "night", start: 4, end: 2)
        XCTAssertEqual(reversed.start, 4)
        XCTAssertEqual(reversed.end, 4)
        XCTAssertTrue(reversed.isValid)
    }

    func testTimedLineSortsWordsAndContainsTheirBounds() {
        let line = TimedLine(words: [
            TimedWord(text: "later", start: 4, end: 5),
            TimedWord(text: "first", start: 1, end: 2)
        ])
        XCTAssertEqual(line.words.map(\.text), ["first", "later"])
        XCTAssertEqual(line.start, 1)
        XCTAssertEqual(line.end, 5)
        XCTAssertEqual(line.text, "first later")
        XCTAssertTrue(line.isValid)
    }

    func testPlaybackAndAudioValuesAreClamped() {
        let track = TrackMetadata.fixture
        let playback = PlaybackSnapshot(track: track, state: .playing, position: 999, duration: 10, sampledAt: 2)
        XCTAssertEqual(playback.position, 10)

        let audio = AudioEnergySnapshot(bass: 4, mid: -1, treble: .nan, rms: 0.4, onsetPulse: 2, isFallbackAmbient: false, sampledAt: 2)
        XCTAssertEqual(audio.bass, 1)
        XCTAssertEqual(audio.mid, 0)
        XCTAssertEqual(audio.treble, 0)
        XCTAssertEqual(audio.onsetPulse, 1)
        XCTAssertEqual(audio.spectrumBands.count, AudioEnergySnapshot.spectrumBandCount)
        XCTAssertEqual(AudioEnergySnapshot.spectrumBandCount, 32)
        XCTAssertTrue(audio.spectrumBands.allSatisfy { $0 == 0 })

        let normalized = AudioEnergySnapshot(
            bass: 0.2, mid: 0.2, treble: 0.2, rms: 0.2, onsetPulse: 0, isFallbackAmbient: false, sampledAt: 1,
            spectrumBands: [-1, 0.5, .nan, .infinity, 2.0]
        )
        XCTAssertEqual(normalized.spectrumBands.count, 32)
        XCTAssertEqual(normalized.spectrumBands[0], 0)
        XCTAssertEqual(normalized.spectrumBands[1], 0.5)
        XCTAssertEqual(normalized.spectrumBands[2], 0)
        XCTAssertEqual(normalized.spectrumBands[3], 0)
        XCTAssertEqual(normalized.spectrumBands[4], 1)
        XCTAssertEqual(normalized.spectrumBands[31], 0)
    }

    func testAudioEnergySnapshotDecodesLegacyPayloadWithoutSpectrumBands() throws {
        let legacyJSON = """
        {"bass":0.4,"mid":0.3,"treble":0.2,"rms":0.25,"onsetPulse":0.1,"isFallbackAmbient":false,"sampledAt":12.5}
        """.data(using: .utf8)!
        let decoded = try JSONDecoder().decode(AudioEnergySnapshot.self, from: legacyJSON)
        XCTAssertEqual(decoded.bass, 0.4, accuracy: 0.001)
        XCTAssertEqual(decoded.spectrumBands.count, 32)
        XCTAssertTrue(decoded.spectrumBands.allSatisfy { $0 == 0 })
    }

    func testEdgeGlowConfigClampsUnsafeValues() {
        let config = EdgeGlowConfig(thickness: 2, intensity: 9, audioReactivity: -1, cornerRadius: -5)
        XCTAssertEqual(config.thickness, 1)
        XCTAssertEqual(config.intensity, 1.5)
        XCTAssertEqual(config.audioReactivity, 0)
        XCTAssertEqual(config.cornerRadius, 0)
    }

    func testCachedTrackDataJSONRoundTrip() throws {
        let original = CachedTrackData.fixture
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.sortedKeys]
        let data = try encoder.encode(original)
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let decoded = try decoder.decode(CachedTrackData.self, from: data)
        XCTAssertEqual(decoded, original)
        XCTAssertEqual(decoded.schemaVersion, 1)
    }

    func testScreensaverActivationAndDismissPolicy() {
        XCTAssertFalse(ScreensaverPolicy.shouldActivate(idleTime: 179, timeout: 180, isPlaying: true, allowPaused: false))
        XCTAssertTrue(ScreensaverPolicy.shouldActivate(idleTime: 180, timeout: 180, isPlaying: true, allowPaused: false))
        XCTAssertFalse(ScreensaverPolicy.shouldActivate(idleTime: 180, timeout: 180, isPlaying: false, allowPaused: false))
        XCTAssertTrue(ScreensaverPolicy.shouldActivate(idleTime: 180, timeout: 180, isPlaying: false, allowPaused: true))
        XCTAssertFalse(ScreensaverPolicy.shouldDismiss(mouseDelta: 12))
        XCTAssertTrue(ScreensaverPolicy.shouldDismiss(mouseDelta: 12.1))
        XCTAssertTrue(ScreensaverPolicy.shouldPreventDisplaySleep(isVisible: true, isPlaying: true))
        XCTAssertFalse(ScreensaverPolicy.shouldPreventDisplaySleep(isVisible: false, isPlaying: true))
        XCTAssertTrue(ScreensaverPolicy.shouldPresentClockOnly(isScreensaver: true, isPlaying: false))
        XCTAssertFalse(ScreensaverPolicy.shouldPresentClockOnly(isScreensaver: true, isPlaying: true))
        XCTAssertFalse(ScreensaverPolicy.shouldPresentClockOnly(isScreensaver: false, isPlaying: false))
    }

    func testHonestScreensaverPlayerDisabledAndWakePolicy() {
        XCTAssertTrue(ScreensaverPolicy.shouldActivate(
            idleTime: 180, timeout: 180, isPlaying: true, allowPaused: false, playerEnabled: false, showsClock: true
        ))
        XCTAssertFalse(ScreensaverPolicy.shouldActivate(
            idleTime: 180, timeout: 180, isPlaying: true, allowPaused: false, playerEnabled: false, showsClock: false
        ))
        XCTAssertFalse(ScreensaverPolicy.shouldActivate(
            idleTime: 180, timeout: 180, isPlaying: false, allowPaused: true, playerEnabled: false, showsClock: false
        ))
        XCTAssertTrue(ScreensaverPolicy.shouldActivate(
            idleTime: 180, timeout: 180, isPlaying: true, allowPaused: false, playerEnabled: true, showsClock: false
        ))

        XCTAssertTrue(ScreensaverPolicy.shouldPresentClockOnly(
            isScreensaver: true, isPlaying: true, playerEnabled: false, showsClock: true
        ))
        XCTAssertFalse(ScreensaverPolicy.shouldPresentClockOnly(
            isScreensaver: true, isPlaying: true, playerEnabled: true, showsClock: true
        ))
        XCTAssertFalse(ScreensaverPolicy.shouldPresentClockOnly(
            isScreensaver: true, isPlaying: true, playerEnabled: false, showsClock: false
        ))
        XCTAssertTrue(ScreensaverPolicy.shouldPresentClockOnly(
            isScreensaver: true, isPlaying: false, playerEnabled: true, showsClock: true
        ))

        XCTAssertTrue(ScreensaverPolicy.shouldHoldDisplaySleep(keepAwake: true, isPlaying: true, screensaverVisible: false))
        XCTAssertFalse(ScreensaverPolicy.shouldHoldDisplaySleep(keepAwake: true, isPlaying: false, screensaverVisible: false))
        XCTAssertFalse(ScreensaverPolicy.shouldHoldDisplaySleep(keepAwake: false, isPlaying: true, screensaverVisible: false))
        XCTAssertTrue(ScreensaverPolicy.shouldHoldDisplaySleep(keepAwake: false, isPlaying: true, screensaverVisible: true))
        XCTAssertFalse(ScreensaverPolicy.shouldHoldDisplaySleep(keepAwake: false, isPlaying: false, screensaverVisible: true))
        XCTAssertFalse(ScreensaverPolicy.shouldHoldDisplaySleep(keepAwake: true, isPlaying: false, screensaverVisible: true))
    }

    func testMotionPolicyHonorsSystemAndUserPreferences() {
        XCTAssertTrue(MotionPolicy.allowsAmbientMotion(systemReducedMotion: false, userPaused: false))
        XCTAssertFalse(MotionPolicy.allowsAmbientMotion(systemReducedMotion: true, userPaused: false))
        XCTAssertFalse(MotionPolicy.allowsAmbientMotion(systemReducedMotion: false, userPaused: true))
        XCTAssertFalse(MotionPolicy.allowsAmbientMotion(systemReducedMotion: true, userPaused: true))
    }

    func testMotionPolicyStopsWhenWindowInactive() {
        XCTAssertFalse(MotionPolicy.allowsAmbientMotion(systemReducedMotion: false, userPaused: false, isActive: false))
        XCTAssertTrue(MotionPolicy.allowsAmbientMotion(systemReducedMotion: false, userPaused: false, isActive: true))
    }

    func testHUDNeverHidesFocusedControl() {
        XCTAssertFalse(HUDAutoHidePolicy.shouldHide(idleTime: 4, isScrubbing: false, hasFocusedControl: true))
        XCTAssertFalse(HUDAutoHidePolicy.shouldHide(idleTime: 4, isScrubbing: true, hasFocusedControl: false))
        XCTAssertTrue(HUDAutoHidePolicy.shouldHide(idleTime: 3, isScrubbing: false, hasFocusedControl: false))
        XCTAssertFalse(HUDAutoHidePolicy.shouldHide(idleTime: 2.9, isScrubbing: false, hasFocusedControl: false))
    }

    func testLatestOperationAllowsOnlyNewestCompletion() {
        var operations = LatestOperation()
        let first = operations.begin()
        let second = operations.begin()
        XCTAssertFalse(operations.isCurrent(first))
        XCTAssertTrue(operations.isCurrent(second))
    }

    func testMotionPreferenceDefaultsAndLegacyDecoding() throws {
        let settings = AppSettings()
        XCTAssertFalse(settings.ambientMotionPaused)
        let frame = VisualizerFrameState(playback: .stopped, audio: .zero, viewport: ViewportSize(width: 100, height: 100))
        XCTAssertTrue(frame.allowsAmbientMotion)

        let data = try JSONEncoder().encode(settings)
        var object = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
        object.removeValue(forKey: "ambientMotionPaused")
        let legacyData = try JSONSerialization.data(withJSONObject: object)
        let decoded = try JSONDecoder().decode(AppSettings.self, from: legacyData)
        XCTAssertFalse(decoded.ambientMotionPaused)
    }

    func testDefaultSettingsMatchActivationPolicy() {
        let settings = AppSettings()
        XCTAssertEqual(settings.screensaverTimeout, 180)
        XCTAssertFalse(settings.allowScreensaverWhenPaused)
        XCTAssertEqual(settings.selectedTheme, .constellation)
        XCTAssertEqual(settings.displayMode, .single)
        XCTAssertFalse(settings.appleTTMLProviderEnabled)
        XCTAssertFalse(settings.llmEnrichmentEnabled)
        XCTAssertFalse(settings.showDockIcon)
    }

    func testVisualControlSettingsDecodeLegacyPayloadWithCurrentDefaults() throws {
        let legacy = AppSettings()
        let data = try JSONEncoder().encode(legacy)
        var object = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
        let visualControlKeys = [
            "typography",
            "autoSyncColors",
            "lyricTextOverride",
            "highlightOverride",
            "secondaryTextOverride",
            "backgroundMode",
            "keepAwakeDuringPlayback",
            "screensaverPlayerEnabled",
            "nonLockscreenVisibility",
            "contextualLocationCardsEnabled"
        ]
        visualControlKeys.forEach { object.removeValue(forKey: $0) }

        let legacyData = try JSONSerialization.data(withJSONObject: object)
        let decoded = try JSONDecoder().decode(AppSettings.self, from: legacyData)

        XCTAssertEqual(decoded.typography, TypographySettings())
        XCTAssertTrue(decoded.autoSyncColors)
        XCTAssertNil(decoded.lyricTextOverride)
        XCTAssertNil(decoded.highlightOverride)
        XCTAssertNil(decoded.secondaryTextOverride)
        XCTAssertEqual(decoded.backgroundMode, .ambientMesh)
        XCTAssertFalse(decoded.keepAwakeDuringPlayback)
        XCTAssertTrue(decoded.screensaverPlayerEnabled)
        XCTAssertTrue(decoded.nonLockscreenVisibility)
        XCTAssertFalse(decoded.contextualLocationCardsEnabled)
        XCTAssertEqual(decoded.selectedTheme, legacy.selectedTheme)
        XCTAssertEqual(decoded.edgeGlow, legacy.edgeGlow)
    }

    func testPureBlackLegacyBackdropMigratesBackgroundMode() throws {
        var legacy = AppSettings()
        legacy.backdropMode = .pureBlack
        let data = try JSONEncoder().encode(legacy)
        var object = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
        object.removeValue(forKey: "backgroundMode")

        let legacyData = try JSONSerialization.data(withJSONObject: object)
        let decoded = try JSONDecoder().decode(AppSettings.self, from: legacyData)

        XCTAssertEqual(decoded.backdropMode, .pureBlack)
        XCTAssertEqual(decoded.backgroundMode, .pureBlack)
    }

    func testTypographySettingsClampAndFontRawValueRoundTrips() {
        XCTAssertEqual(TypographySettings(textScale: -1).textScale, 0.75)
        XCTAssertEqual(TypographySettings(textScale: 1).textScale, 1)
        XCTAssertEqual(TypographySettings(textScale: 2).textScale, 1.5)
        XCTAssertEqual(TypographySettings(textScale: .nan).textScale, 1)

        XCTAssertEqual(LyricFontChoice.allCases.count, 7)
        for font in LyricFontChoice.allCases {
            XCTAssertEqual(LyricFontChoice(rawValue: font.rawValue), font)
        }
    }

    func testPaletteDecodesLegacyWithoutHighlight() throws {
        let palette = ColorPalette(
            primary: RGBColor(red: 0.1, green: 0.2, blue: 0.3),
            secondary: RGBColor(red: 0.4, green: 0.5, blue: 0.6),
            accent: RGBColor(red: 0.7, green: 0.8, blue: 0.9),
            deepBackground: RGBColor(red: 0.01, green: 0.02, blue: 0.03)
        )
        let data = try JSONEncoder().encode(palette)
        var object = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
        object.removeValue(forKey: "highlight")

        let legacyData = try JSONSerialization.data(withJSONObject: object)
        let legacyPalette = try JSONDecoder().decode(ColorPalette.self, from: legacyData)

        XCTAssertEqual(legacyPalette.highlight, legacyPalette.accent)
        XCTAssertEqual(legacyPalette, palette)
    }
}

extension TrackMetadata {
    static let fixture = TrackMetadata(
        persistentID: "ABC123",
        title: "Night Drive",
        artist: "Lyromorph",
        album: "Test Album",
        duration: 184.4,
        artworkData: Data([1, 2, 3])
    )
}

extension CachedTrackData {
    static let fixture = CachedTrackData(
        schemaVersion: CachedTrackData.currentSchemaVersion,
        cachedAt: Date(timeIntervalSince1970: 1_700_000_000),
        lyrics: TimedTrackLyrics(
            lines: [TimedLine(words: [TimedWord(text: "night", start: 1, end: 2)])],
            quality: .wordSynced,
            providerID: "test"
        ),
        enrichment: TrackEnrichment(
            cues: [EnrichedCue(lineIndex: 0, wordIndex: 0, emoji: "🌙", landmark: nil)],
            providerID: "test-rules"
        )
    )
}
