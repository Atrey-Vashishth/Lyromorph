# Lyromorph System Architecture

Living document for the macOS 15.0+ / Swift 6 implementation. `decision.md` records why; this file records the concrete system.

## Dependency Graph and Layout

Dependencies point downward. No package imports `App`, and no renderer imports a playback, network, or audio implementation.

```text
App
├── LuminaCore
├── LuminaMusicBridge ─── LuminaCore
├── LuminaAudio ──────── LuminaCore
├── LuminaLyrics ─────── LuminaCore
└── LuminaVisuals ────── LuminaCore
```

```text
App/                         XcodeGen target, entry point, menu bar/control window, onboarding/settings
  LyromorphApp.swift
  AppModel.swift
  DisplayOrchestrator.swift
  IdleScreensaverManager.swift
  GlobalShortcut.swift
  VisualizerWindow.swift
  SettingsView.swift
  OnboardingView.swift
Packages/
  LuminaCore/                Sendable contracts, settings, protocols, no implementation services
  LuminaMusicBridge/         Music notifications, ScriptingBridge actor, artwork cache, sync clock
  LuminaAudio/               Process tap, C11-atomic SPSC ring target, vDSP analyzer, ambient fallback
  LuminaLyrics/              LRCLIB, LRC parser/interpolator, local and optional hybrid providers, cache
  LuminaVisuals/             Themes, Metal edge glow/canvas, palette extraction, shared stage
```

`LuminaCore` imports Foundation and SwiftUI only for the view-facing `VisualizerTheme` contract. Platform service types remain in their owning packages. `LuminaAudio` also builds the `LuminaAudioRing` C target so the IOProc uses C11 atomics without Swift runtime calls. The root `Package.swift` builds the same `App/` sources as an executable when `xcodegen` is unavailable; `project.yml` remains the canonical distributable app target. `Scripts/package-app.sh` creates an ad-hoc-signed `build/Lyromorph.app` with the real `Info.plist`, bundle ID, and visual resources. A normal `WindowGroup` exposes playback controls on launch alongside `MenuBarExtra`, so startup does not depend solely on the status item.

## Core Data Contracts

All value contracts are `Sendable`; persisted contracts are `Codable`. Times are seconds relative to track start unless explicitly named `sampledAt`, which uses `CACurrentMediaTime()`’s monotonic timebase.

```swift
public enum PlaybackState: String, Codable, Sendable { case playing, paused, stopped }
public enum SyncQuality: String, Codable, Sendable {
    case wordSynced, lineInterpolated, unsynced, instrumental
}

public struct TrackMetadata: Codable, Hashable, Sendable {
    public var persistentID: String
    public var title: String
    public var artist: String
    public var album: String
    public var duration: TimeInterval
    public var artworkData: Data?
}

public struct PlaybackSnapshot: Codable, Sendable {
    public var track: TrackMetadata?
    public var state: PlaybackState
    public var position: TimeInterval
    public var duration: TimeInterval
    public var sampledAt: TimeInterval
}

public struct AudioEnergySnapshot: Codable, Sendable {
    public var bass: Float       // 20–160 Hz, normalized 0...1
    public var mid: Float        // 160–2,000 Hz, normalized 0...1
    public var treble: Float     // 2,000–12,000 Hz, normalized 0...1
    public var rms: Float        // normalized 0...1
    public var onsetPulse: Float // normalized 0...1
    public var isFallbackAmbient: Bool
    public var sampledAt: TimeInterval
}

public struct TimedWord: Codable, Hashable, Sendable {
    public var text: String
    public var start: TimeInterval
    public var end: TimeInterval
}

public struct TimedLine: Codable, Hashable, Sendable {
    public var words: [TimedWord]
    public var start: TimeInterval
    public var end: TimeInterval
    public var text: String { words.map(\.text).joined(separator: " ") }
}

public struct TimedTrackLyrics: Codable, Sendable {
    public var lines: [TimedLine]
    public var quality: SyncQuality
    public var providerID: String
}

public struct LandmarkCoordinate: Codable, Hashable, Sendable {
    public var latitude: Double
    public var longitude: Double
}

public struct LandmarkCue: Codable, Hashable, Sendable {
    public var name: String
    public var coordinate: LandmarkCoordinate
    public var altitude: Double
    public var pitch: Double
    public var heading: Double
}

public struct EnrichedCue: Codable, Hashable, Sendable {
    public var lineIndex: Int
    public var wordIndex: Int?
    public var emoji: String?
    public var landmark: LandmarkCue?
}

public struct TrackEnrichment: Codable, Sendable {
    public var cues: [EnrichedCue]
    public var providerID: String
}

public struct RGBColor: Codable, Hashable, Sendable {
    public var red: Double
    public var green: Double
    public var blue: Double
    public var opacity: Double
}

public struct ColorPalette: Codable, Sendable {
    public var primary: RGBColor
    public var secondary: RGBColor
    public var accent: RGBColor
    public var deepBackground: RGBColor
}

public enum EdgeGlowAnimationStyle: String, Codable, Sendable {
    case flowingGradient, breathingPulse, spectrumWave, auroraDrift
}
public enum EdgeGlowColorMode: Codable, Sendable {
    case dynamicAlbumArt
    case customGradient([RGBColor])
}

public struct EdgeGlowConfig: Codable, Sendable {
    public var isEnabled: Bool
    public var thickness: Double       // clamped 0...1
    public var intensity: Double       // clamped 0...1.5
    public var animationStyle: EdgeGlowAnimationStyle
    public var colorMode: EdgeGlowColorMode
    public var audioReactivity: Double // clamped 0...1
    public var cornerRadius: Double    // points
}

public struct ViewportSize: Codable, Hashable, Sendable {
    public var width: Double
    public var height: Double
}

public struct VisualizerFrameState: Sendable {
    public var playback: PlaybackSnapshot
    public var audio: AudioEnergySnapshot
    public var lyrics: TimedTrackLyrics?
    public var enrichment: TrackEnrichment?
    public var palette: ColorPalette
    public var edgeGlow: EdgeGlowConfig
    public var viewport: ViewportSize
    public var showsClock: Bool
    public var allowsAmbientMotion: Bool
}
```

Track metadata and playback snapshots carry optional artwork so notifications remain useful before a ScriptingBridge artwork fetch completes. Palette interpolation in `LuminaVisuals` takes 1.2 seconds. `TimedWord` and `TimedLine` require finite times, `0 <= start <= end`; words and lines are stored in nondecreasing start order.

### Provider and Store Protocols

```swift
public protocol PlaybackSource: Sendable {
    var snapshots: AsyncStream<PlaybackSnapshot> { get }
    func currentSnapshot() async -> PlaybackSnapshot
}

public protocol LyricsProvider: Sendable {
    var id: String { get }
    var priority: Int { get }
    func lyrics(for track: TrackMetadata) async throws -> TimedTrackLyrics?
}

public protocol EnrichmentProvider: Sendable {
    var id: String { get }
    func enrich(track: TrackMetadata, lyrics: TimedTrackLyrics) async throws -> TrackEnrichment
}

public protocol TrackCacheStore: Sendable {
    func load(for track: TrackMetadata) async throws -> CachedTrackData?
    func save(_ data: CachedTrackData, for track: TrackMetadata) async throws
    func clear() async throws
}

@MainActor
public protocol VisualizerTheme: View, Sendable {
    var id: String { get }
    var displayName: String { get }
    var state: VisualizerFrameState { get }
}
```

`CachedTrackData` contains `schemaVersion`, `lyrics`, `enrichment`, and `cachedAt`. Current schema version is **1**. Provider results are accepted only after validating cue indices, finite coordinates/times, and monotonic lyric timing.

## Playback Bridge

- `MusicNotificationObserver` observes only `DistributedNotificationCenter.default()` and never launches Music.app. `playerInfo` dictionaries become track/state events; `com.apple.Music.playerInfo` stops carrying useful state after quit, so `NSWorkspace` termination notifications reset state to `.stopped`.
- `MusicScriptingClient` is a serial, non-main `actor`. Every `SBApplication` query and transport command executes in its isolated methods, never on the main thread. `PermissionStatus` is `unknown`, `notDetermined`, `granted`, or `denied`; Apple Event error `-1743` maps to `.denied`. Permission preflight uses `AEDeterminePermissionToAutomateTarget`; only the explicit onboarding action sets `askIfNeeded = true`.
- Artwork `Data` is cached in memory by track persistent ID, bounded to 25 entries. Failed fetches are not permanently cached.
- `PlaybackSyncEngine` owns a monotonic anchor `(position, CACurrentMediaTime)` and emits `AsyncStream<PlaybackSnapshot>`. Playing position advances at clock delta; paused/stopped positions freeze. Notifications, transport actions, track changes, and wake-from-sleep re-anchor immediately.
- While playing, one ScriptingBridge drift poll occurs every **2.0 s**. Each query uses its request/response midpoint as measurement time; response latency never moves an anchor backward. Drift `> 0.080 s` snaps to the latency-corrected position; `<= 0.080 s` is ignored. A revision plus latest-refresh counter prevents older AppleEvent responses or stopped errors from overwriting newer track anchors. `interpolatedPosition(at:)` clamps to `0...duration`.
- UI consumption is throttled to one `@MainActor` `VisualizerFrameState` delivery per display frame, at most 120 Hz.

## Audio Pipeline and Real-Time Rules

### Process Tap Lifecycle

`MusicProcessTap` finds `kAudioHardwarePropertyProcessObjectList` entries whose bundle ID is `com.apple.Music`, creates a stereo-mixdown `CATapDescription` with `.unmuted`, then creates a private aggregate device and IOProc. Process-list and workspace termination notifications trigger teardown/re-attach. Capture starts only when a Lyromorph window is visible.

### SPSC Ring Specification

- Storage: preallocated `UnsafeMutablePointer<Float>`; interleaved stereo is downmixed before writing.
- Capacity: **32,768 frames** (`65,536` mono floats), rounded to a power of two.
- Indices: monotonically increasing `UInt64` read/write counters; C11 acquire/release atomic ordering in `LuminaAudioRing`. One producer (IOProc) and one consumer (DSP timer).
- Overrun policy: preserve unread storage and drop newest incoming frames when free space is zero. Only the consumer writes `readIndex`, eliminating dual-owner index/storage races. The producer never allocates, overwrites unread samples, or waits; write return values report accepted frames.
- IOProc: no heap allocation, Swift/Objective-C locks, actor hops, logging, or synchronous permission/API calls.
- DSP: dedicated background timer at approximately **60 Hz**, **1,024-frame** Hann-windowed real FFT using `vDSP`/`Accelerate`. Band math uses the aggregate input stream’s actual sample rate, with 48 kHz only as a pre-attach fallback.
- Smoothing: band/RMS attack **0.35**, release **0.08** per 60 Hz update; onset is positive spectral flux with a decaying pulse envelope.

If permission is denied, no process exists, or no real frames arrive for **0.5 s**, the analyzer emits `isFallbackAmbient = true`: a smooth sum of low-frequency sine breathing components. Recovery to real capture clears the flag without restarting the UI.

### Metal Edge Glow Uniforms

Uniforms use std140-like explicit `Float`/`SIMD` fields in one Swift/Mirrored Metal struct; no packed Swift `Bool` crosses the ABI.

```text
viewportSize       float2   points
time               float    seconds
thickness          float    normalized
intensity          float    0...1.5
audioReactivity    float    0...1
bass               float    0...1
onsetPulse         float    0...1
rms                float    0...1
animationStyle     uint32   EdgeGlowAnimationStyle raw index
colorCount         uint32   2...4
cornerRadius       float    points
colors             float4[4] linear RGBA
```

The transparent, click-through `MTKView` uses a fragment-only perimeter signed-distance mask, palette flow, bloom from bass/onset, and four styles: flowing gradient, breathing pulse, spectrum wave, aurora drift. Its click-through behavior is `hitTest == nil` plus `isOpaque == false`; `MTKView` itself has no `ignoresMouseEvents` property. Swift’s inline four-`SIMD4<Float>` tuple gives the uniform block a tested **112-byte** stride. Rendering pauses when hidden and uses `preferredFramesPerSecond = 120` where supported. Ambient Canvas uses a separate blurred palette/artwork shader driven by RMS and bass. Both `.metal` files are copied from `LuminaVisuals/Shaders` and compiled once by `MTLDevice.makeLibrary(source:)`; this avoids a build-time dependency on Xcode’s optional Metal Toolchain.

## Lyrics, Enrichment, and Cache

### Provider Priority

Higher `priority` runs first. Defaults:

1. `AppleTTMLProvider` — priority **200**, registered only when explicitly enabled and a personal `media-user-token` exists.
2. `LRCLIBProvider` — priority **100**, zero-key default.
3. Instrumental/unsynced fallback — local terminal result, not a network provider.

Enrichment tries `LLMEnrichmentProvider` only when explicitly enabled/configured, then `LocalRuleEnrichmentProvider`. Apple TTML `401`/expiry disables that attempt, exposes a Settings refresh badge, and continues down the lyrics chain. Offline/unconfigured/invalid LLM responses fall back locally. No theme imports a provider.

### LRCLIB and Timing

`LRCLIBProvider` calls `https://lrclib.net/api/get`, then `/api/search` with cleaned title/artist (removing remaster and featured-artist suffixes). Enhanced LRC `<mm:ss.xx>` tags become direct `TimedWord` values. Standard `[mm:ss.xx]` lines are interpolated using trimmed character count plus a lightweight English syllable estimate. Commas add a short hold; line ends receive a bounded hold capped so instrumental gaps remain clean. Every interpolation is monotonic and remains inside its line’s available interval.

`LocalRuleEnrichmentProvider` caps emoji at **2 per line**. `NLTagger(.nameType)` identifies place names; a curated landmark dictionary supplies exact coordinates and 3D camera presets. Instrumental sections may receive mood/setting landmark cues without inventing an explicit lyrical mention.

### Cache Schema

Path: `~/Library/Application Support/Lyromorph/Cache/<trackHash>.json`. On first initialization, an existing `Lumina/Cache` directory is copied only when the Lyromorph cache directory does not yet exist; the legacy directory remains intact for rollback. A successful copy or an already-resolved migration writes `~/Library/Application Support/Lyromorph/.legacy-cache-migration-resolved`. That marker prevents a later manual cache reset from recopying legacy data; a failed copy writes no marker and can retry on the next launch.

`trackHash = SHA-256(normalizedArtist + "\u{1F}" + normalizedTitle + "\u{1F}" + roundedDuration)`; normalization lowercases, trims, strips punctuation/diacritics, collapses whitespace, and rounds duration to the nearest second. JSON is encoder-sorted, written to a same-directory temporary file, then atomically replaced. `DiskTrackCacheStore` is an actor with a **25-track** in-memory LRU in front of disk. Corrupt or unsupported-version entries are ignored and may be replaced.

```json
{
  "schemaVersion": 1,
  "cachedAt": "2026-11-24T00:00:00Z",
  "lyrics": { "lines": [], "quality": "lineInterpolated", "providerID": "lrclib" },
  "enrichment": { "cues": [], "providerID": "local-rules" }
}
```

`AppModel` keeps exactly one `TrackPipeline.events` observer per pipeline instance. Startup does not cancel/replace that observer, avoiding premature `AsyncStream` termination; provider rebuilds explicitly cancel the old observer, set `pipelineTask = nil`, stop the old pipeline, and observe the replacement. `TrackPipeline` cancels previous-track tasks, yields cache hits immediately, otherwise performs lyrics → enrichment asynchronously and publishes partial lyrics before enrichment completes when possible. Transient empty/`providerID="none"` failures are never cached. Cached data triggers a refresh only when an enabled provider has higher priority than the cached result (Apple TTML 200, LRCLIB 100, unknown 0), or when LLM enrichment is newly enabled; lower-priority defaults never downgrade Apple TTML or LLM results. Successful upgrades replace the same provider-independent track key.

## Visual Stage and Themes

`VisualizerStageView` cross-dissolves themes and reserves an upper safe zone for `LockScreenClockOverlay`. Empty, loading, unsynced, and instrumental states use stable placeholders rather than stale prior-track words. `VisualEmptyStateCopy` distinguishes no track from an active track waiting for lyrics, so an active song never produces the incorrect “Play something in Apple Music” message. `MotionPolicy` combines `accessibilityReduceMotion`, the persisted `ambientMotionPaused` setting, and window `isActive`. Reduced-motion mode freezes star drift, map flyovers, chat scroll/typing animations, Metal time/audio reactivity, and decorative springs; palette changes complete immediately. `RenderInvalidation` suppresses identical static inputs, so Metal views redraw only on actual visual changes instead of every playback tick. The frame loop slows from 8 ms to 33 ms while motion is disabled. Lyric timestamps and transport state still update normally.

- **Constellation:** deterministic phrase seed, non-overlapping label rectangles, minimum node spacing, safe margins for clock/edge glow. Active nodes bloom; connecting lines animate; completed phrases linger then dissolve. Background star drift/shimmer uses bass.
- **Kinetic Typography:** timestamp-driven spring entry, onset scale punch, up to two matched emoji cues per line, dimmed prior words, clean phrase clearing, viewport-based dynamic type fitting.
- **Messages + Map:** grouped dark chat bubbles, lookahead typing indicator, bounded upward scrolling. Landmark cues insert `MapStyle.imagery(elevation: .realistic)` cards with pitched camera and slow heading drift. At most **2** live `Map` views remain mounted; older cards use static placeholders and release MapKit resources.
- **Minimal / Canvas:** centered artwork, metadata, optional single-line synced caption, ambient Metal or pure-black backdrop. Glass transport/HUD and cursor hide after **3 s** inactivity, but keyboard input reveals them and focused controls never auto-hide. Transport controls expose VoiceOver names, 36 pt targets, pressed feedback, and keyboard shortcuts. The scrubber announces elapsed/total time.

Preview fixtures use a mock frame-state player for long/short/fast/instrumental content. Production themes consume only immutable `VisualizerFrameState` values.

## Windowing and Lifecycle

```text
menuBarIdle
  ├── launch single ───────> dedicatedSingle
  ├── launch mirrored ─────> dedicatedMirrored
  ├── launch split ────────> dedicatedSplit
  └── idle + playback ─────> screensaverActive

dedicated* <── layout/settings/display changes ──> dedicated*
dedicated* ── close/hide ──> menuBarIdle
screensaverActive ── key/jitter >12pt/close ──> menuBarIdle or prior dedicated state
```

`DisplayOrchestrator` rebuilds borderless windows on `NSApplication.didChangeScreenParametersNotification`. Every window reapplies its `NSScreen.frame` after attaching `NSHostingController`; this prevents SwiftUI sizing from collapsing the window to 0×0 before presentation. Split mode puts Minimal/Canvas and controls on the built-in display and the selected lyric theme, clock, and glow on the external display. Mirror creates independent render hosts with the same frame state.

`IdleScreensaverManager` uses `CGEventSource.secondsSinceLastEventType` with `CGEventType(rawValue: UInt32.max)` (`kCGAnyInputEventType`), default timeout **180 s**. Auto-start requires `isPlaying || allowScreensaverWhenPaused`. Paused overlays render only the clock and optional edge glow. It holds `kIOPMAssertionTypePreventUserIdleDisplaySleep` only while visible and playing, releases it on dismiss/pause, and hides the cursor while active.

Hidden windows suspend Metal and audio DSP/capture. ScriptingBridge drift polling stops when not playing; notification observation remains lightweight. Global display toggle uses Carbon `RegisterEventHotKey`, not Accessibility APIs.

## Settings, Permissions, and Hybrid Secrets

`AppSettings` is Codable/Sendable and mirrored to `UserDefaults`: glow config, selected theme, clock, display mode, idle timeout, paused behavior, backdrop mode, shortcut, hybrid enables, `showDockIcon`, and `ambientMotionPaused`. Current settings and onboarding state use `com.lyromorph.music`; missing values fall back to legacy `com.lumina.music` without deleting the old suite. `LSUIElement` defaults to true; the Dock toggle changes `NSApplication.ActivationPolicy` at runtime. Settings decoding defaults the later `showDockIcon` and `ambientMotionPaused` keys to false for backward compatibility. Settings includes General, Edge Glow, Displays/Screensaver, and Advanced / Hybrid Providers.

Onboarding checks Music automation and System Audio Recording independently and deep-links to System Settings. Skipping audio permission explicitly leaves ambient fallback available.

`KeychainSecretsStore` stores only optional `media-user-token`, LLM API key, and LLM base URL account data in the macOS Keychain under `com.lyromorph.music.secrets`. Reads fall back to `com.lumina.music.secrets` when no current value exists, writes use only the current service, and deletion clears both services. Base URL is validated as HTTPS, except local loopback HTTP for Ollama; embedded URL usernames/passwords are rejected. Credential edits use `nil = unchanged` and blank = explicitly clear, with separate dirty-field tracking so Test cannot erase an unrelated token. Keychain success is checked before fields clear or token warnings reset. `LatestOperation` rejects stale async completions, and inputs remain disabled during save/test operations. Secrets never enter `AppSettings`, logs, source, or cache JSON. Advanced Settings supports enable toggles, credential entry, Test Connection, token-expiry status, and Clear Track Cache.

## Verification Baseline

Verified locally on 2026-11-28 with Apple Swift 6.4.2:

- `Packages/LuminaCore`: **12 tests passed**.
- `Packages/LuminaMusicBridge`: **12 tests passed**.
- `Packages/LuminaAudio`: **9 tests passed**; the SPSC suite also passed **5 consecutive stress runs**.
- `Packages/LuminaLyrics`: **29 tests passed**, including cache-reset migration and real Keychain fallback, precedence, current-only writes, and dual deletion on unique test services.
- `Packages/LuminaVisuals`: **10 tests passed**, including the 112-byte shader ABI, static-render invalidation, and playback-aware empty-state checks.
- `Tests/LyromorphAppTests`: **4 integration tests passed**: onscreen-window creation, deterministic cached-lyrics observer delivery (mutation-proven against the old cancellation bug), direct bug-report contact, and legacy settings migration. `AppModel` accepts optional `MusicPlaybackCoordinator` and cache-directory injection for isolated tests; production defaults are unchanged.
- Root `swift build -c release`: **passed** for the complete app and every package dependency.
- `Scripts/verify-release.sh`: **passed** all 76 tests, Release packaging, mocked notarization command-flow regression checks, plist/resource checks, hardened-runtime ad-hoc signature verification, and DMG checksum validation. The app identifies as `Lyromorph` / `com.lyromorph.music`; public notarization was not attempted.

`xcodegen` is not installed on the verification machine, so `xcodegen generate`, the generated `.xcodeproj`, and the `xcodebuild` app-target check remain unrun. Xcode’s optional Metal Toolchain is also absent; runtime shader source compilation is the implemented path. Music.app automation, System Audio Recording consent, physical multi-monitor layouts, MapKit satellite rendering, and GPU/idle-power measurements require an interactive signed-app run and are not claimed as automated test coverage.
