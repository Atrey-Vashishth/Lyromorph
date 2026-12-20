# Lyromorph Product Specification Gap Audit

**Date:** 2026-12-17  
**Repository revision audited:** `e7fbcd4` (`main`)  
**Method:** Read-only inspection of app wiring, local packages, shaders, tests, project settings, entitlements, scripts, and documentation. README claims were not treated as implementation evidence. No product code, tests, configuration, dependencies, or commits were changed; this report is the only new file.

## Executive summary

The 75 audited requirements classify as follows. These are implementation-gap counts, **not** product acceptance scores.

| Status | Count |
|---|---:|
| IMPLEMENTED | 21 |
| PARTIAL | 27 |
| MISSING | 25 |
| UNSUPPORTED/CONSTRAINED | 2 |
| **Total** | **75** |

The substantive current core is Apple Music playback/metadata and transport, monotonic playback interpolation, a Music.app-only Core Audio process tap with vDSP analysis, LRCLIB lyrics with optional TTML parsing, artwork-derived palettes and transitions, four classic themes plus 31 newer native styles, a minimal player, reactive edge glow, and app-managed single/mirrored/split displays and screensaver windows.

The largest gaps are:

- no Spotify or generic cross-app system Now Playing source;
- no established supported/licensed universal source of true word timings, and no live verification of the optional Apple TTML endpoint;
- the requested default player, Like/Options, Lyrics pill, full player settings, and immersive artwork are incomplete;
- several requested styles and all three requested terrain/voxel/ridgeline shader treatments are absent; similarly named existing styles are not equivalent;
- no full-bleed parallax/vignette artwork or artwork-masked fluid distortion;
- the current screensaver is not a secure macOS Lock Screen;
- per-screen selection, per-screen independent configuration, portrait-specific behavior, and visibility controls are limited or absent;
- most requested menu-bar font, display, update, and license controls are absent;
- configured refresh rates are not measured 60–120 FPS results, and no evidence establishes the `<10% CPU` target or an end-to-end latency budget.

### Reading the matrix

- **IMPLEMENTED** means substantive current behavior exists and is wired into the app; it does not mean visual, hardware, live-provider, or performance acceptance passed.
- **PARTIAL** means some relevant behavior exists, but an important requested behavior is absent or constrained.
- **MISSING** means no substantive implementation was found; it does not assert platform impossibility.
- **UNSUPPORTED/CONSTRAINED** identifies a literal request whose supported path is unresolved or constrained; the current alternative is described separately.
- **Evidence confidence:** `H` = direct source/catalog/wiring evidence; `Med` = semantic matching or a platform constraint requiring validation.
- **Verification:** `U` = deterministic unit/integration coverage; `I` = `ImageRenderer` image-production coverage only; `M` = manual, visual, hardware, live-provider, or profiling verification still required; `—` = no substantive behavior/direct acceptance coverage to credit.

## 1. Playback and metadata

| ID | Requirement | Status | Source evidence and gap | Confidence; verification |
|---|---|---|---|---|
| PM-01 | Apple Music playback/state integration | IMPLEMENTED | `MusicScriptingClient` targets only `com.apple.Music` and reads position/state/current track (`Packages/LyromorphMusicBridge/Sources/LyromorphMusicBridge/MusicScriptingClient.swift:33-35,71-109`). Notifications schedule scripted refreshes (`MusicPlaybackCoordinator.swift:22-39`), and `AppModel` starts and observes the coordinator (`App/AppModel.swift:102-119,356-363`). Monotonic interpolation and drift correction are in `PlaybackSyncEngine.swift:72-117`. | H; U+M (`PlaybackSyncEngineTests.swift:5-78`) |
| PM-02 | Spotify playback/metadata | MISSING | The only playback client hard-codes `com.apple.Music` (`MusicScriptingClient.swift:33-35`), and the audio tap uses the same sole bundle identifier (`Packages/LyromorphAudio/Sources/LyromorphAudio/MusicProcessTap.swift:12-14,30-57`). No Spotify source, authentication, metadata mapping, or transport is wired. | H; — |
| PM-03 | Generic system Now Playing | UNSUPPORTED/CONSTRAINED | Current ingestion is the Music-only distributed notification and ScriptingBridge path (`MusicNotificationObserver.swift:17-46`; `MusicScriptingClient.swift:33-35`). Apple documents `MPNowPlayingInfoCenter` as setting information for media **your app plays**, not as a demonstrated public cross-app reader [A1]. A supported generic read path remains a platform/product decision; current alternative is a per-player Music bridge. No private `MediaRemote` use was found or assumed acceptable. | H code / Med platform; M |
| PM-04 | Title, artist, and artwork | IMPLEMENTED | `TrackMetadata` models title, artist, album, duration, and artwork (`Packages/LyromorphCore/Sources/LyromorphCore/PlaybackModels.swift:9-31`); Music scripting populates and LRU-caches artwork (`MusicScriptingClient.swift:90-107,160-174`). Minimal Canvas displays title/artist and decoded artwork or a placeholder (`MinimalCanvasThemeView.swift:67-75,118-129`). Scope is Apple Music. | H; U+M |
| PM-05 | Playback transport | IMPLEMENTED | Previous/play-pause/next/seek actions are wired from `AppModel` (`App/AppModel.swift:201-228`) to Music selectors/player position (`MusicScriptingClient.swift:115-137`), with minimal-player buttons and scrubber (`MinimalCanvasThemeView.swift:141-183`). Mock integration verifies seek completion and failure propagation, not live Music control (`Tests/LyromorphAppTests/TransportIntegrationTests.swift:9-80`). | H; U+M |
| PM-06 | Millisecond word-synced lyrics | PARTIAL | Double-precision word bounds and active-word lookup exist (`LyricsModels.swift:10-25`; `VisualPipeline.swift:5-17`). Enhanced LRC produces direct word timing, while standard LRC is explicitly interpolated and plain lyrics are unsynced (`LRCParser.swift:43-76,101-131,141-173`). TTML span parsing exists (`TTMLParser.swift:5-13,57-87`), but Apple TTML is disabled by default (`AppSettings.swift:120-135`) and its `amp-api` endpoint/token flow is not live-verified (`AppleTTMLProvider.swift:11-35`). Public Apple documentation describes developer-token Bearer authorization plus a separate Music User Token [A5], not the exact flow used here. True timing is therefore source-dependent, not universal or accuracy-certified. | H; U+M (`LRCParserTests.swift:5-27`; `HybridProviderTests.swift:5-17`) |
| PM-07 | Provider limitations and fallback behavior | IMPLEMENTED | LRCLIB distinguishes instrumental, synced, and plain records (`LRCLIBProvider.swift:63-70`). Provider failure falls through, then yields an explicit unavailable result (`TrackPipeline.swift:35-48`); pipeline cancellation/cache events are generation-guarded (`TrackPipeline.swift:89-127,162-165`). Empty states distinguish instrumental, untimed, waiting, and next-phrase states (`VisualEmptyState.swift:4-12`). | H; U (`LRCLIBProviderTests.swift:5-18`; `TrackPipelineTests.swift:7-167`) |

## 2. Audio and synchronization

| ID | Requirement | Status | Source evidence and gap | Confidence; verification |
|---|---|---|---|---|
| AU-01 | Real-time Music process audio | IMPLEMENTED | The app discovers the Music Core Audio process, creates a stereo process tap and private aggregate device, and starts an IOProc (`MusicProcessTap.swift:30-57,76-147`). The analysis engine runs at 60 Hz and consumes the ring (`AudioAnalysisEngine.swift:57-100`), started/stopped by app visibility (`App/AppModel.swift:153-161`). Apple documents process taps as mixing specified processes' output [A3]. Real capture remains hardware/permission verification. | H; U+M |
| AU-02 | Real-time system-wide audio | MISSING | Only `stereoMixdownOfProcesses` for the discovered Music process is used (`MusicProcessTap.swift:30-57,76-80`); no global tap or other-system-source selector exists. Apple's `CATapDescription` also lists global-tap initializers [A3], so this is an implementation gap, not a claim that system audio is impossible. | H; — |
| AU-03 | FFT, bass/mid/treble, beat onset | IMPLEMENTED | A 1,024-frame Hann-windowed vDSP DFT computes bands at 20–160 Hz, 160–2,000 Hz, and 2,000–12,000 Hz, RMS, and positive spectral-flux onset envelopes (`VDSPAudioAnalyzer.swift:22-84,109-134`). Synthetic sine tests establish band separation only (`AudioAnalyzerTests.swift:5-29`); beat-detection accuracy and real-program onset behavior are not established. | H; U+M |
| AU-04 | 60–120 FPS rendering | PARTIAL | Audio analysis is scheduled at 60 Hz (`AudioAnalysisEngine.swift:64-67`), the app frame loop sleeps 8 ms in motion or 33 ms otherwise (`App/AppModel.swift:442-463`), classic Constellation requests 60 Hz (`ConstellationThemeView.swift:23-27`), ambient Metal requests 60 FPS, and edge Metal requests 120 FPS (`AmbientCanvasView.swift:20-25`; `MetalEdgeGlowView.swift:17-23`). These are configured cadences/preferences, not measured delivered FPS across styles/displays. | H; M |
| AU-05 | Latency behavior | PARTIAL | Playback uses monotonic anchors and snaps drift above 80 ms (`PlaybackSyncEngine.swift:15-17,76-81,103-117`), which addresses playback-position sync. No audio-capture-to-analysis-to-render latency budget or measurement exists; the profiling script samples only process CPU/RSS/elapsed time (`Scripts/profile-idle.sh:4-16`). Actual word/audio latency remains unverified. | H; U+M (`PlaybackSyncEngineTests.swift:29-78`) |
| AU-06 | IOProc zero allocations, locks, actor hops, logging | IMPLEMENTED | The IOProc performs buffer inspection and calls C ring-write functions without explicit allocation, locks, actor calls, or logging (`MusicProcessTap.swift:115-147`). The C write path uses atomic indices and loops; allocation occurs only at ring creation, outside the callback (`LARSPSCRing.c:13-25,34-74`). Ring tests cover ordering, overrun, downmix, and SPSC concurrency (`SPSCRingBufferTests.swift:4-85`), not real-time-thread allocation instrumentation or deadline adherence. | H; U+M |

## 3. Palette

| ID | Requirement | Status | Source evidence and gap | Confidence; verification |
|---|---|---|---|---|
| PL-01 | Dominant, accent, highlight, secondary colors | PARTIAL | `ColorPalette` has primary, secondary, accent, and deep background (`VisualModels.swift:21-39`). Extraction selects up to three distinct candidates and derives a dark background (`ColorPaletteExtractor.swift:75-116`). There is no independent highlight role; primary is the closest dominant-color analogue. | H; U (`ColorPaletteTests.swift:6-35`) |
| PL-02 | Auto Sync | PARTIAL | Artwork changes automatically trigger detached extraction and application (`App/AppModel.swift:398-438`). There is no global `Auto Sync` setting in `AppSettings` (`AppSettings.swift:111-151`); the only user-facing analogue is the edge-specific **Use album artwork colors** toggle (`EdgeGlowSettingsPopover.swift:37-49`). | H; U+M |
| PL-03 | Cross-track palette transitions | IMPLEMENTED | New artwork starts a `PaletteInterpolator`, including fallback on track removal (`App/AppModel.swift:415-424,427-440`). Interpolation lasts 1.2 seconds and jumps to target when motion is disallowed (`ColorPaletteExtractor.swift:21-49`). | H; U (`ColorPaletteTests.swift:37-49`) |

## 4. Player

| ID | Requirement | Status | Source evidence and gap | Confidence; verification |
|---|---|---|---|---|
| PR-01 | Default rounded artwork card | PARTIAL | Minimal Canvas has rounded, shadowed artwork (`MinimalCanvasThemeView.swift:62-66,118-134`), but default `selectedTheme` is `.constellation`, not Minimal Canvas (`AppSettings.swift:125-137`; `CoreModelTests.swift:117-126`). Startup opens a control window containing menu content (`App/AppModel.swift:102-107`; `ControlWindowController.swift:26-40,49-69`), not this player by default. | H; U+M |
| PR-02 | Dark adaptive background | IMPLEMENTED | Artwork extraction derives `deepBackground` (`ColorPaletteExtractor.swift:108-116`), dedicated display uses it (`DedicatedBackgroundPolicy.swift:3-6`), and Minimal Canvas selects palette-reactive ambient or black (`MinimalCanvasThemeView.swift:54-61`). | H; U+M (`DedicatedBackgroundTests.swift:5-24`) |
| PR-03 | Player title and artist | IMPLEMENTED | Minimal Canvas renders track title and artist with empty-state fallbacks (`MinimalCanvasThemeView.swift:67-75`). | H; M |
| PR-04 | Frosted transport including Like and Options | PARTIAL | Previous/play-pause/next, scrubbing, and an ultra-thin-material HUD exist (`MinimalCanvasThemeView.swift:141-183,221-225`). The complete control list contains no Like or Options action (`MinimalCanvasThemeView.swift:185-217,239-249`), and `TransportActions` supports only play/pause/next/previous/seek (`TransportActions.swift:3-19`). | H; U+M |
| PR-05 | Lyrics pill | MISSING | Minimal Canvas shows an optional active-line caption (`MinimalCanvasThemeView.swift:76-82,136-139`), but its complete bottom controls have no Lyrics pill or lyrics-view action (`MinimalCanvasThemeView.swift:185-217`). | H; — |
| PR-06 | Bottom Settings/view bar | PARTIAL | A bottom frosted bar offers Theme, Display, Clock, Edge Glow, motion, and Backdrop (`MinimalCanvasThemeView.swift:185-225`). Other themes get only Theme and Display (`DedicatedControlsOverlay.swift:34-62`). No bottom **Settings** or **Lyrics** view control matches the requested bar. | H; M |
| PR-07 | Immersive full-bleed artwork | MISSING | Minimal artwork is a bounded card (`MinimalCanvasThemeView.swift:62-66,132-134`); Cutscene artwork is also a bounded rounded card up to 430 points (`CutsceneView.swift:55-86`). Neither supplies full-bleed immersive art. | H; I+M for Cutscene only |
| PR-08 | Settings popover: toggles, sliders, HSV wheel, presets, Test Lyrics | PARTIAL | The actual popover is edge-specific and supplies enable, thickness, intensity, audio response, animation choice, artwork/custom colors, presets, and reset (`EdgeGlowSettingsPopover.swift:10-64`). It has no Test Lyrics action and no full player settings. Debug preview fixtures exist only under `#if DEBUG`, not as a user action (`PreviewFixtures.swift:1-18`). System `ColorPicker` use is not explicit HSV-wheel configuration (`EdgeGlowSettingsPopover.swift:41-49,66-76`). | H; U+M for popover presentation only (`ControlWindowTests.swift:44-71`) |

## 5. Styles

The catalog has four classic and 31 newer entries (`PresentationCatalog.swift:47-68`), all newer entries route to native views (`PresentationRenderer.swift:5-71`). That inventory does not establish equivalence to every requested style.

| ID | Requirement | Status | Source evidence and gap | Confidence; verification |
|---|---|---|---|---|
| ST-01 | Constellation Classic / sparkle treatment | PARTIAL | Classic Constellation draws 56 drifting stars plus linked, timed word nodes (`ConstellationThemeView.swift:14-31,47-99`). It is a substantive constellation, but there is no separately selectable **Sparkle** entry in the exhaustive theme enum (`AppSettings.swift:3-84`), and reference-level sparkle equivalence is unverified. | Med; U+M (`ConstellationLayoutTests.swift`) |
| ST-02 | Reticle with vectors and misty centered art | MISSING | No Reticle case exists in the complete theme enum (`AppSettings.swift:3-84`). Classic Constellation has vectors/stars but no centered artwork (`ConstellationThemeView.swift:11-35`); newer Constellation has orbital stars and horizontal text, also without art (`CameraAndLens/ConstellationView.swift:7-38,50-98`). | H; — |
| ST-03 | Native Messages chat, incoming/outgoing bubbles, geographic/entity-rich MapKit metadata | PARTIAL | Messages + Map alternates custom SwiftUI bubble alignment/colors and shows a typing indicator (`MessagesMapThemeView.swift:14-61,84-118`). Native MapKit imagery/markers exist (`LandmarkSceneCard.swift:16-47`), fed by landmark cues. Local rules recognize a fixed landmark table and limited place names (`LocalRuleEnrichmentProvider.swift:34-60,82-93`); optional LLM cues contain only emoji/landmark structures (`LLMEnrichmentProvider.swift:20-54,124-137`). This is not Messages.app integration or general rich-entity metadata, and live MapKit is unverified. | H; U+M (`VisualPipelineTests.swift:22-34`; `LocalEnrichmentTests.swift`) |
| ST-04 | Notes variant | MISSING | No Notes case appears in the exhaustive 35-theme enum or renderer (`AppSettings.swift:3-84`; `PresentationRenderer.swift:5-71`). Paper & Print entries are different named treatments (`AppSettings.swift:35-39,74-78`). | H; — |
| ST-05 | Mail variant | MISSING | No Mail case or renderer route exists (`AppSettings.swift:3-84`; `PresentationRenderer.swift:5-71`). Messages + Map is not a Mail variant. | H; — |
| ST-06 | Notifications variant | MISSING | No Notifications case or renderer route exists (`AppSettings.swift:3-84`; `PresentationRenderer.swift:5-71`). | H; — |
| ST-07 | Fisheye with motion blur, spring physics, depth | PARTIAL | Fisheye implements bounded 2D projection, rotation, opacity, and scale (`FisheyeView.swift:6-49`; `CameraLensEngine.swift:6-25,61-64`). It has no motion-blur or spring-physics implementation; the separate Follow Focus style's reveal blur (`FollowFocusView.swift:8-21`) cannot be credited to Fisheye. | H; U/I+M (`CameraLensEngineTests.swift:5-32`; `PresentationMatrixTests.swift:7-15`) |
| ST-08 | Fisheye Visual with motion blur, spring physics, depth, icons | PARTIAL | Fisheye Visual adds concentric circles, an aperture, and SF Symbol icons to 2D projection/scaling (`FisheyeVisualView.swift:7-53,85-92`). It lacks motion blur and spring physics; icons do not establish the requested depth model. | H; U/I+M (`FisheyeVisualTests.swift:4-8`; `PresentationMatrixTests.swift:7-15`) |
| ST-09 | Visual with active-word highlight | PARTIAL | Visual renders sparkle/music-note SF Symbols around a horizontal word row (`VisualView.swift:6-31`). All word text is white and only reveal opacity changes (`VisualView.swift:12-26`); there is no distinct active-word highlight or requested shader scene. | H; I+M (`PresentationMatrixTests.swift:7-15`) |
| ST-10 | Codestyle | MISSING | No Codestyle case exists (`AppSettings.swift:3-84`). **Script** is a different monospaced, line-numbered typewriter treatment (`ScriptView.swift:6-33,48-59`), not proof of Codestyle behavior. | H; — |
| ST-11 | Codestyle Visual | MISSING | No Codestyle Visual case or renderer route exists (`AppSettings.swift:3-84`; `PresentationRenderer.swift:5-71`). Script and Visual are separate, non-equivalent entries. | H; — |
| ST-12 | Aurora contour terrain, voxel frequency matrix, monochrome ridgeline shaders | MISSING | All 31 presentation routes render SwiftUI views (`PresentationRenderer.swift:5-71`). The audited Metal inventory has only edge glow and ambient canvas resources (`Packages/LyromorphVisuals/Package.swift:10`; `MetalEdgeGlowView.swift:69-85`; `AmbientCanvasView.swift:74-84`). Their shaders draw a rounded border and three color fields, not terrain/voxels/ridgelines (`Shaders/EdgeGlow.metal:32-62`; `Shaders/AmbientCanvas.metal:21-35`). The edge animation name `auroraDrift` is not an aurora terrain implementation (`VisualModels.swift:42-47`). | H; — |
| ST-13 | Strip | MISSING | No Strip case exists in the exhaustive theme enum (`AppSettings.swift:3-84`). | H; — |
| ST-14 | Branches | MISSING | No Branches case exists in the exhaustive theme enum (`AppSettings.swift:3-84`). Classic constellation links are not a separately implemented Branches style. | H; — |
| ST-15 | Halo | MISSING | No Halo case exists in the exhaustive theme enum (`AppSettings.swift:3-84`). Circular Fisheye strokes are not a Halo implementation. | H; — |
| ST-16 | Ambient Lock Screen style | MISSING | No Ambient Lock Screen theme case exists (`AppSettings.swift:3-84`). Current alternative is an app-managed screensaver over the selected theme, with an optional clock (`DisplayOrchestrator.swift:57-73`; `LockScreenClockOverlay.swift:4-26`), not a named independent style or secure Lock Screen; see LM-01. | H; U+M for screensaver policy only |

## 6. Edge glow

| ID | Requirement | Status | Source evidence and gap | Confidence; verification |
|---|---|---|---|---|
| EG-01 | Glow on all four edges | IMPLEMENTED | A rounded-box signed-distance contour surrounds the viewport, with core and bloom on every side (`Shaders/EdgeGlow.metal:32-44`). The Metal view overlays the full stage (`VisualizerStageView.swift:57-75`). | H; M |
| EG-02 | Notch-aware contour | MISSING | Windows use the entire `screen.frame` (`DisplayOrchestrator.swift:89-107`), while the shader uses fixed viewport bounds and corner radius with no notch/safe-area input (`Shaders/EdgeGlow.metal:9-22,37-40`). `EdgeGlowUniforms` likewise has no safe-area fields (`VisualPipeline.swift:51-70`). Apple provides `NSScreen.safeAreaInsets` for camera-housing-obscured areas [A4], but it is not consumed. | H; M |
| EG-03 | Audio-reactive width, brightness, flow | IMPLEMENTED | Bass/onset increase width, RMS changes brightness, and bass/reactivity alter phase flow (`Shaders/EdgeGlow.metal:41-61`). Audio values and reactivity are passed into uniforms (`MetalEdgeGlowView.swift:97-110`). | H; U+M for uniform layout (`VisualPipelineTests.swift:100-106`) |
| EG-04 | Dynamic and Gradient modes | IMPLEMENTED | `dynamicAlbumArt` and `customGradient` are modeled (`VisualModels.swift:49-52`), mapped to palette or custom colors (`MetalEdgeGlowView.swift:111-123`), and exposed through the settings UI (`EdgeGlowSettingsPopover.swift:37-59`). | H; U+M |
| EG-05 | Thickness, intensity, speed controls | PARTIAL | Thickness, intensity, and audio-response sliders exist (`EdgeGlowSettingsPopover.swift:20-35`), but `EdgeGlowConfig` has no speed property (`VisualModels.swift:59-84`). Animation speeds are fixed in shader constants (`Shaders/EdgeGlow.metal:47-55`). | H; U+M |
| EG-06 | Manual HSV override | PARTIAL | Up to three system color pickers and reset/presets provide manual RGB gradient overrides (`EdgeGlowSettingsPopover.swift:41-58,79-88`), converted through sRGB `NSColor` (`EdgeGlowSettingsPopover.swift:66-76`). There is no explicit HSV model or guaranteed HSV-wheel configuration in source. | H; M |

## 7. Backgrounds

| ID | Requirement | Status | Source evidence and gap | Confidence; verification |
|---|---|---|---|---|
| BG-01 | Pure black background | IMPLEMENTED | Minimal Canvas selects black for `.pureBlack` (`MinimalCanvasThemeView.swift:54-61,210-216`); paused clock-only screensaver also uses black (`VisualizerWindowView.swift:11-17`). Scope is these modes, not a universal per-style background setting. | H; U+M (`DedicatedBackgroundTests.swift:19-24`) |
| BG-02 | Ambient mesh gradient | PARTIAL | Ambient Canvas supplies a palette/audio-reactive procedural background (`AmbientCanvasView.swift:20-43,90-104`). Its shader sums three moving Gaussian-like color fields (`Shaders/AmbientCanvas.metal:21-35`), not an explicit mesh or artwork mask. Whether this satisfies the intended mesh visual requires reference review. | Med; M |
| BG-03 | Full-bleed artwork with parallax and vignette | MISSING | Existing artwork is a centered Minimal or Cutscene card (`MinimalCanvasThemeView.swift:62-66`; `CutsceneView.swift:67-86`). No full-screen artwork layer, parallax input, or vignette implementation was found in the stage (`VisualizerStageView.swift:57-105`). | H; — |
| BG-04 | Audio-reactive fluid distortion mask around centered art | MISSING | Ambient uniforms contain only viewport/time/bass/RMS/colors, with no artwork texture or mask (`AmbientCanvasView.swift:55-66,90-104`). The shader changes color-field intensity/spread only (`Shaders/AmbientCanvas.metal:21-35`); Minimal's centered art has no distortion mask (`MinimalCanvasThemeView.swift:62-66`). | H; — |

## 8. Lock and multi-display

| ID | Requirement | Status | Source evidence and gap | Confidence; verification |
|---|---|---|---|---|
| LM-01 | True secure macOS Lock Screen | UNSUPPORTED/CONSTRAINED | Current behavior creates ordinary app-owned borderless windows at `.screenSaver` level and dismisses them on input (`DisplayOrchestrator.swift:57-87,89-115`; `IdleScreensaverManager.swift:56-79`). It does not authenticate or replace the secure login window. Apple's ScreenSaver API describes installing a `.saver` bundle with a `ScreenSaverView` subclass, which is also a different architecture from this app overlay [A2]. **Constraint to validate:** no supported secure-loginwindow replacement path is established here; do not describe the current screen overlay as a secure Lock Screen. Current alternative is the app-managed idle screensaver. | H code / Med platform; M |
| LM-02 | Lock-player and non-lockscreen visibility controls | MISSING | Persisted settings contain theme, clock, display mode, screensaver timing, backdrop, shortcut, providers, Dock, and motion, but no independent lock-player or non-lockscreen visibility flags (`AppSettings.swift:111-151`). The menu exposes dedicated display/screensaver actions but neither requested visibility control (`MenuBarContentView.swift:60-96`). | H; — |
| LM-03 | Dynamic per-screen multi-select | PARTIAL | Screen-parameter changes rebuild the current mode (`DisplayOrchestrator.swift:14-23,143-155`), but modes are only Single, Mirror, and Split (`AppSettings.swift:87-91`). Single selects `NSScreen.main`, Mirror selects every screen, and Split selects first built-in/external (`DisplayOrchestrator.swift:25-47`); users cannot dynamically checklist arbitrary screens. | H; U+M for single-window behavior (`DisplayOrchestratorTests.swift:8-57`) |
| LM-04 | Portrait adaptation | PARTIAL | Layout and font fitting use viewport width/height (`PresentationPrimitives.swift:15-34`; `MinimalCanvasThemeView.swift:132-134`), and tests cover tall/narrow font fitting (`PresentationMatrixTests.swift:124-134`). There is no explicit portrait screen profile, orientation-specific composition, safe-area handling, or physical portrait-display acceptance. | H; U/I+M |
| LM-05 | Mirrored synchronized playback | IMPLEMENTED | Mirror creates one window per screen with no forced theme (`DisplayOrchestrator.swift:32-34`), and every window receives the same `AppModel` (`DisplayOrchestrator.swift:89-106`). A single shared frame loop updates that model (`App/AppModel.swift:442-463`), providing shared playback/theme state. Physical frame alignment across displays remains unverified. | H; U+M; fresh opt-in physical mirror test skipped |
| LM-06 | Asymmetric display pairing | PARTIAL | Split pairs the first built-in screen as forced Minimal Canvas with the first external screen using the current global theme, falling back to Single when both are unavailable (`DisplayOrchestrator.swift:35-46`). This is one fixed asymmetric pairing, not arbitrary pair selection. | H; M |
| LM-07 | Independently selected styles per screen | PARTIAL | Only the built-in Split window receives a forced theme; all other windows use `model.settings.selectedTheme` (`DisplayOrchestrator.swift:44-45,104-106`; `VisualizerWindowView.swift:19-22`). Settings store one global `selectedTheme`, not per-screen style profiles (`AppSettings.swift:111-151`). | H; M |

## 9. Menu bar and controls

| ID | Requirement | Status | Source evidence and gap | Confidence; verification |
|---|---|---|---|---|
| MB-01 | Open App | IMPLEMENTED | **Open Lyromorph** presents the control window (`MenuBarContentView.swift:82`), which is created/reused and activated by `ControlWindowController` (`ControlWindowController.swift:15-41`). | H; U (`ControlWindowTests.swift:6-42`) |
| MB-02 | Exact requested style selector names | PARTIAL | The menu exposes all current `displayName` values grouped by catalog section (`MenuBarContentView.swift:60-72`; `PresentationCatalog.swift:47-68`). The exhaustive names include Visual, Fisheye, and Fisheye Visual but not Reticle, Notes, Mail, Notifications, Codestyle, Codestyle Visual, Strip, Branches, Halo, or Ambient Lock Screen (`AppSettings.swift:46-84`). | H; U (`PresentationCatalogTests.swift:4-35`) |
| MB-03 | Keep Screen Awake | PARTIAL | An IOKit display-sleep assertion exists, but only automatically while screensaver is visible and Music is playing (`IdleScreensaverManager.swift:81-105`; `ScreensaverPolicy.swift:19-21`). No Keep Screen Awake menu toggle exists in the Support/Display sections (`MenuBarContentView.swift:60-96`). | H; U+M for policy (`CoreModelTests.swift:62-74`) |
| MB-04 | Non-lockscreen Visibility | MISSING | No such persisted option exists (`AppSettings.swift:111-151`), and no menu item exposes it (`MenuBarContentView.swift:60-96`). Dedicated display visibility is only launch/hide (`App/AppModel.swift:175-189`). | H; — |
| MB-05 | Seven requested fonts | MISSING | `AppSettings` has no font selection (`AppSettings.swift:111-151`), and the menu has no font picker (`MenuBarContentView.swift:60-96`). Styles use system rounded/serif/monospaced designs, for example `VisualView.swift:19-28`, `ScriptView.swift:22`, and `BroadsideView.swift:31`, not seven user-selectable fonts. Exact seven names are a product unknown below. | H; — |
| MB-06 | Text-size slider and reset | MISSING | There is no text-size setting in `AppSettings` (`AppSettings.swift:111-151`) and no menu control (`MenuBarContentView.swift:60-96`). Text sizing is computed per style (`PresentationPrimitives.swift:15-34`), not user-adjustable with reset. | H; — |
| MB-07 | Per-screen checklist | MISSING | The menu has only a Single/Mirror/Split picker (`MenuBarContentView.swift:73-80`); orchestration selects main/all/first built-in+external programmatically (`DisplayOrchestrator.swift:25-47`). No screen-identified checklist exists. | H; — |
| MB-08 | Auto Sync, three color pickers, and reset | PARTIAL | The menu opens **Edge Glow Settings…** (`MenuBarContentView.swift:89-93`). That popover offers **Use album artwork colors**, three pickers in custom mode, and Reset (`EdgeGlowSettingsPopover.swift:37-58`), not a global menu-level Auto Sync control or general palette override. | H; U+M for popover presentation |
| MB-09 | Check for Updates | MISSING | The complete Support section has Edge Glow Settings, Permission Setup, Report a Bug, Settings, and Quit, with no update action (`MenuBarContentView.swift:89-96`). No update client is wired in `AppModel`. | H; — |
| MB-10 | License menu item | MISSING | Apache-2.0 text exists in the repository (`LICENSE:1-5`), but the menu has no License action (`MenuBarContentView.swift:89-96`). This row concerns the requested UI entry, not absence of a software license. | H; — |
| MB-11 | Quit | IMPLEMENTED | **Quit Lyromorph** terminates the application (`MenuBarContentView.swift:94-96`). | H; M |

## 10. Design, accessibility, and performance

| ID | Requirement | Status | Source evidence and gap | Confidence; verification |
|---|---|---|---|---|
| DP-01 | Dark glass UI | IMPLEMENTED | Minimal controls and shared overlay use `.ultraThinMaterial` with light strokes (`MinimalCanvasThemeView.swift:221-225`; `DedicatedControlsOverlay.swift:54-60`), the edge popover uses `.regularMaterial` (`EdgeGlowSettingsPopover.swift:61-64`), and themes use dark palette backgrounds (`LyricPresentationView.swift:13-24`). Visual quality still needs manual acceptance. | H; I+M for newer styles |
| DP-02 | Spring animation | IMPLEMENTED | Kinetic Typography applies an active-word spring with response `0.28` and damping `0.62`, disabled when ambient motion is disallowed (`KineticTypographyThemeView.swift:30-37`). This establishes scoped spring behavior, not a universal motion specification. | H; M |
| DP-03 | Reduced motion | IMPLEMENTED | `MotionPolicy` blocks ambient motion for system reduction, user pause, or inactivity (`MotionPolicy.swift:3-6`). SwiftUI reduce-motion is observed (`VisualizerWindowView.swift:8,42-43`) and applied by the stage (`VisualizerStageView.swift:47-54`). Newer-style image tests render both motion states (`PresentationMatrixTests.swift:7-15`); these do not establish visual comfort or all classic behavior. | H; U/I+M (`CoreModelTests.swift:76-86`) |
| DP-04 | Broader accessibility: labels, keyboard, VoiceOver | PARTIAL | Controls include accessibility labels/values and focus handling (`MinimalCanvasThemeView.swift:141-178,200-209,226-228`), and lyric views expose full line text (`PresentationMatrixTests.swift:53-67`). Keyboard traversal is opt-in and can skip when a key window cannot activate (`InteractiveAccessibilityTests.swift:7-55`); it was among the fresh run's five skips. No VoiceOver acceptance is established by labels or image tests. | H; U+M |
| DP-05 | Hidden-window suspension | IMPLEMENTED | Hiding visual lifecycle stops the frame task and calls `audioEngine.setVisible(false)` (`App/AppModel.swift:153-161,196-199`); audio cancels its timer/tap (`AudioAnalysisEngine.swift:48-55,71-81`), and Metal views pause when inactive (`MetalEdgeGlowView.swift:32-49`; `AmbientCanvasView.swift:33-50`). This is visual/audio suspension, not suspension of playback observation, networking, or all app work. Direct long-run verification remains required. | H; M |
| DP-06 | Sustained 60–120 FPS and `<10% CPU` | PARTIAL | Refresh preferences/cadences exist as detailed in AU-04 (`MetalEdgeGlowView.swift:17-23`; `AmbientCanvasView.swift:20-25`; `App/AppModel.swift:442-463`). No benchmark asserts delivered FPS or CPU percentage, and no `<10%` instrumentation/result exists in the test or profiling sources (`Scripts/profile-idle.sh:4-16`). Targets remain unverified, not passed. | H; M |
| DP-07 | Existing profiling and evidence | PARTIAL | `profile-idle.sh` emits six PID/RSS/CPU/elapsed samples at five-second intervals (`Scripts/profile-idle.sh:4-16`), a roughly 25-second process sample rather than long-run, frame-latency, allocation, GPU, energy, or multi-display profiling. The release guide itself lists long-run idle CPU/RSS and other acceptance as unverified (`RELEASE.md:22-30`). | H; M |

## Names are not equivalence

1. **Two Constellations are distinct implementations.** Classic `.constellation` uses seeded free-form word nodes and connecting lines (`ConstellationLayout.swift:13-58`; `ConstellationThemeView.swift:57-99`). Newer `.styleConstellation` uses centered horizontal words, orbital offsets, rings, and stars (`CameraAndLens/ConstellationView.swift:7-38,50-98`). Their identities are separate in the catalog and tests (`PresentationCatalogTests.swift:4-17`; `PresentationMatrixTests.swift:37-40`). Neither establishes Reticle or misty centered artwork.
2. **Messages + Map is a lyric visualization, not Messages.app.** It draws custom bubbles from lyric lines (`MessagesMapThemeView.swift:21-48`). MapKit is native, but content is limited to emoji/landmark enrichment rather than general entities (`LyricsModels.swift:102-128`; `LocalRuleEnrichmentProvider.swift:73-93`).
3. **Fisheye and Fisheye Visual are not motion-blur/spring simulations.** Their source uses 2D offsets, scales, circles, opacity, and icons (`FisheyeView.swift:21-43`; `FisheyeVisualView.swift:20-49`). Blur in the separately named Follow Focus style cannot be transferred to them (`FollowFocusView.swift:11-16`).
4. **Visual and Script do not prove Codestyle, Codestyle Visual, or shader parity.** Visual is an HStack with SF Symbols and text (`VisualView.swift:6-31`); Script is monospaced numbered lyric text (`ScriptView.swift:6-33`). Neither contains aurora terrain, voxel matrices, or ridgeline shaders.
5. **Minimal / Canvas is not the requested complete default player.** It supplies the rounded card and transport subset (`MinimalCanvasThemeView.swift:54-116,141-225`), but is not the default theme and lacks Like, Options, Lyrics pill, full-bleed artwork, and full settings.
6. **AmbientCanvas and Aurora Drift do not establish the requested backgrounds/styles.** AmbientCanvas is three procedural color fields (`Shaders/AmbientCanvas.metal:21-35`); `auroraDrift` is an edge-color animation enum (`VisualModels.swift:42-47`; `Shaders/EdgeGlow.metal:51-54`). Neither is fluid artwork masking or aurora contour terrain.
7. **LockScreenClockOverlay and `.screenSaver` window level do not make a secure Lock Screen.** They are an app clock view and app window policy (`LockScreenClockOverlay.swift:4-26`; `DisplayOrchestrator.swift:57-73`), without secure authentication or an Ambient Lock Screen theme catalog entry.
8. **The 31 newer styles are original native interpretations, not proof of specification equivalence.** Their shared frame captures active-line words, artwork, palette, audio, and enrichment (`PresentationFrame.swift:30-75`), then each route renders its own SwiftUI interpretation (`PresentationRenderer.swift:5-71`). Non-nil images establish renderability only.

## Test and verification reality

### Fresh local baseline supplied during this audit

The requester reported that all invoked commands exited `0`:

- root `swift test`: **29 discovered, 24 passed, 5 opt-in skipped, 0 failed**;
- LyromorphCore: **16/16 passed**;
- LyromorphMusicBridge: **15/15 passed**;
- LyromorphAudio: **10/10 passed**;
- LyromorphLyrics: **39/39 passed**;
- LyromorphVisuals: **54/54 passed**.

**Combined: 163 discovered, 158 passed, 5 skipped, 0 failed.** These figures supersede older documentation prose for this report. The five root skips are not passes.

### What the automated tests actually establish

- **Timing logic, not live synchronization accuracy:** monotonic interpolation, pause/resume, 80 ms drift behavior, seek re-anchoring, race rejection, and transport error propagation use mocks (`PlaybackSyncEngineTests.swift:5-170,249-313`). They do not verify Music.app latency, word-provider truth, or audiovisual sync.
- **Parsing and pipeline behavior, not provider availability/licensing:** enhanced/standard/plain LRC and TTML fixtures establish parser outputs (`LRCParserTests.swift:5-60`; `HybridProviderTests.swift:5-17`). LRCLIB decoding and fallback/cache generation behavior are tested (`LRCLIBProviderTests.swift:5-18`; `TrackPipelineTests.swift:7-167`). No fresh live Apple TTML, LLM, or LRCLIB result is implied.
- **DSP helpers, not real-time capture acceptance:** sine waves establish bass/mid/treble separation (`AudioAnalyzerTests.swift:5-29`), and C ring tests establish ordering/downmix/overrun/SPSC behavior (`SPSCRingBufferTests.swift:4-85`). They do not prove tap permission, actual IOProc real-time safety, onset quality, end-to-end latency, or output-device behavior.
- **Pure visual logic and image production, not visual quality:** palette extraction/interpolation is tested (`ColorPaletteTests.swift:6-49`); the matrix renders every **31 newer styles** at 640×360 with motion enabled/disabled and with empty/instrumental fixtures (`PresentationMatrixTests.swift:7-35`). It checks non-nil `CGImage` output. It does not cover all four classic themes visually, prove reference fidelity, verify edge/ambient Metal on hardware, or replace human accessibility review.
- **App/window logic, not physical display acceptance:** startup, settings migration, transport mocks, single dedicated-window creation, and window reuse/stress are exercised (`AppStartupTests.swift:7-70`; `AppSettingsTests.swift:8-165`; `DisplayOrchestratorTests.swift:8-57`; `UIStressTests.swift:7-58`). They do not establish physical mirroring, portrait layout, reconnect behavior, multi-display synchronization, or actual frame rate.

### What the five skips and test types do not establish

Four opt-in acceptance tests cover live Music state, live LRCLIB, audio ambient fallback, and mirrored displays (`InteractiveAcceptanceTests.swift:11-97`); one covers keyboard traversal (`InteractiveAccessibilityTests.swift:7-55`). They were skipped in the fresh baseline, so this run does **not** newly verify those paths. Environmental skips must never be converted to passes.

The fresh test runs do **not** establish Release packaging, notarization-flow execution, fresh-clone packaging, actual notarization, visual acceptance, hardware acceptance, or live-provider behavior. `Scripts/verify-release.sh` contains additional packaging/notarization-flow steps beyond `swift test` (`Scripts/verify-release.sh:7-23`), and the notarization-flow script itself is a mocked command-flow test, not real Apple notarization (`Scripts/test-notarization-flow.sh:76-105`). No claim that those steps ran is made here.

Still manually unverified includes, at minimum: all style/reference fidelity, classic and Metal rendering, VoiceOver, physical multi-display and portrait behavior, live MapKit, live Apple TTML/LLM providers, actual word-timing accuracy, true process/global audio behavior and latency, delivered 60–120 FPS, long-run CPU/RSS/energy and `<10% CPU`, secure Lock Screen semantics, Developer ID notarization, and clean-account Gatekeeper acceptance.

## Dependency-ordered possible follow-up workstreams

This is a dependency map, not a scope recommendation, prioritization, commitment, or time estimate.

1. **Product, platform, legal, and reference decisions.** Resolve secure Lock Screen meaning, supported Now Playing/Spotify routes, lyric provider/token/licensing policy, exact style/font names, visual references, Like/Options semantics, per-screen behavior, and measurable latency/FPS/CPU acceptance conditions. These answers constrain subsequent interfaces.
2. **Playback-source and timing contracts.** Define source capabilities, source selection, stable cross-source track identity, artwork, transport, audio-source routing, timing provenance, and fallback semantics around the current Music-specific implementation (`Protocols.swift:3-17`; `MusicScriptingClient.swift:20-35`). Required before Spotify/generic Now Playing or system-wide audio can share the app coherently.
3. **Supported lyric acquisition and truthfulness.** Establish supported/licensed providers or import paths, endpoint authentication, true-word availability, cache policy, quality labeling, and live fixtures. Keep estimated word timing distinguishable from direct timing (`LRCParser.swift:43-76`). Add user-facing Test Lyrics only after fixture semantics are defined.
4. **Settings and per-display domain model.** Add migrations for global/per-screen style, font, text size, visibility, palette roles, background, Auto Sync, lock-player, and independent display profiles before building the corresponding controls. Current persistence has one global theme/display mode (`AppSettings.swift:111-176`).
5. **Player and menu-bar control surface.** Implement the chosen default player, complete transport actions, Lyrics/settings views, font/text controls, color/Auto Sync controls, Keep Screen Awake, updates, and license UI against the new settings/source capabilities.
6. **Display orchestration and lock/screensaver behavior.** Build dynamic screen selection, asymmetric pairing, independent styles, portrait/safe-area layouts, mirrored behavior, visibility policy, and the chosen supported lock/screensaver architecture. Preserve the existing hidden-window suspension boundary.
7. **Background, edge, and style rendering.** Implement reference-approved full-bleed/parallax/vignette artwork, fluid art masks, notch contours, speed/HSV controls, missing style variants, and requested shader scenes. This depends on visual references, per-display configuration, and the rendering contracts above.
8. **Additional audio sources and latency engineering.** Add chosen system-wide/source-specific capture, measure end-to-end latency, and retain the allocation-free IOProc boundary (`MusicProcessTap.swift:115-147`; `LARSPSCRing.c:34-74`). Coordinate audio-source choice with playback-source choice from workstream 2.
9. **Performance instrumentation and optimization.** Add reproducible delivered-FPS, CPU, RSS, GPU/energy, allocation, and latency measurements for single/multiple displays, reduced motion, hidden windows, long sessions, and style/shader workloads. Optimize only against recorded acceptance conditions.
10. **Acceptance and release verification.** After implementation, perform human visual/VoiceOver review, physical multi-display/portrait/reconnect tests, live provider/MapKit/audio tests, permission-denial tests, fresh-clone packaging, mocked notarization-flow checks, and separately real Developer ID notarization/Gatekeeper acceptance. Keep skips and unverified paths explicit.

## Explicit unknowns requiring user/product decisions

1. **Secure Lock Screen:** Does “Lock Screen” mean the current idle visual overlay, an installed `.saver` module, or the authenticated macOS login window? What playback, automation, audio capture, settings, Keychain, and multi-display behavior must work while genuinely locked? No secure-loginwindow promise should be made until a supported path is established [A2].
2. **Spotify route and policy:** Should integration use desktop automation, Spotify Web API OAuth, or another supported route? Who owns credentials, scopes, rate limits, privacy, and platform review? Spotify's current-playing endpoint offers authenticated playback metadata but displays policy notes including **“Do not synchronize Spotify content”** [A6]; synchronized lyrics/visuals therefore require explicit policy/legal review rather than an assumption of permission.
3. **Generic Now Playing:** Is a public, supported cross-app read API required, or will each player receive a native bridge? `MPNowPlayingInfoCenter` documents publishing the app's own Now Playing metadata [A1], so it does not by itself settle generic third-party reading. Private `MediaRemote` acceptance/distribution is unresolved and not implemented.
4. **True word timing:** Which providers/imports are supported and licensed for each playback source? Is enhanced LRC coverage sufficient? Is the current optional `amp-api` TTML endpoint an approved supported interface, and what developer/user tokens should it use (`AppleTTMLProvider.swift:14-35` versus public authorization guidance [A5])? Are estimated words acceptable, and how prominently must they be labeled? “Milliseconds” must distinguish data precision from measured sync accuracy.
5. **Lyric content rights and retention:** What display/cache rights apply to LRCLIB, Apple, Spotify-associated tracks, and optional LLM enrichment? Current cache stores lyrics/enrichment until user clearing (`TrackPipeline.swift:115-121`; `PRIVACY.md:12-30`), so provider policy and retention requirements need confirmation.
6. **Style acceptance:** Which exact names are contractual, and are existing native interpretations acceptable for Constellation, Visual, Fisheye, and Fisheye Visual? Reference videos/images and objective acceptance examples are needed for Reticle, Classic sparkle, Messages/Notes/Mail/Notifications, Codestyle variants, Strip, Branches, Halo, and shader scenes.
7. **Player/action definitions:** What should Like and Options do per source? Does Lyrics pill switch view, open a panel, or toggle captions? Which popover controls are global versus edge-only? What is the default launch surface?
8. **Fonts and typography:** What are the exact seven font names, redistribution licenses, fallback behavior, and accessibility requirements? Should text-size adjustment scale every style proportionally or only the player?
9. **Multi-display behavior:** How many screens are supported, how are they identified across reconnects, which settings are per-screen, what defines portrait adaptation, and should mirror synchronize only content or actual frame presentation? Should Split remain a fixed built-in/external pairing?
10. **Performance acceptance:** What numeric end-to-end latency is required, on which Mac/display/audio hardware, and does `<10% CPU` mean app process CPU, one core, or total system capacity? Which styles and screen counts must sustain 60 versus 120 FPS, and under what reduced-motion or battery conditions?

## External platform references

- **[A1] Apple — `MPNowPlayingInfoCenter`:** “An object for setting the Now Playing information for media that your app plays.” <https://developer.apple.com/documentation/mediaplayer/mpnowplayinginfocenter>
- **[A2] Apple — ScreenSaver framework:** describes `.saver` bundles, `ScreenSaverView`, and system-driven screen-saver lifecycle. <https://developer.apple.com/documentation/screensaver>
- **[A3] Apple — `CATapDescription`:** process-mix and global-tap initializers. <https://developer.apple.com/documentation/coreaudio/catapdescription>
- **[A4] Apple — `NSScreen.safeAreaInsets`:** unobscured areas and camera housing guidance. <https://developer.apple.com/documentation/appkit/nsscreen/safeareainsets>
- **[A5] Apple — Apple Music API and authorization:** API scope <https://developer.apple.com/documentation/applemusicapi>; developer-token requirement <https://developer.apple.com/documentation/applemusicapi/generating-developer-tokens>; Music User Token handling <https://developer.apple.com/documentation/applemusicapi/user-authentication-for-musickit>. These sources do not verify the repository's optional TTML endpoint.
- **[A6] Spotify — Get Currently Playing Track:** authenticated metadata/progress response, required scopes, and policy notes. <https://developer.spotify.com/documentation/web-api/reference/get-the-users-currently-playing-track>


---

## Post-Implementation Status Update (Plans 1–5)

Date: 2026-12-20  
Branch: `visual-control-foundation` (uncommitted on top of `17c316b`)

The historical audit above is preserved verbatim. Following the approved **Visual and Control Gap Closure** program (`docs/superpowers/specs/2026-12-17-visual-control-gap-closure-design.md` and `docs/superpowers/plans/2026-12-17-visual-control-gap-closure-roadmap.md`), Plans 1–5 have been implemented in source with strict TDD and zero modifications to `Packages/LyromorphAudio/Sources/LyromorphAudio/MusicProcessTap.swift` or `Packages/LyromorphAudio/Sources/LyromorphAudioRing/`.

### Automated Verification Evidence (`VERIFIED`)

`Scripts/verify-release.sh` exited `0` (`"Release verification complete"`):

- `LyromorphCoreTests`: **28/28 passed**
- `LyromorphMusicBridgeTests`: **15/15 passed**
- `LyromorphAudioTests`: **11/11 passed**
- `LyromorphLyricsTests`: **44/44 passed**
- `LyromorphVisualsTests`: **86/86 passed** (including real Apple M4 GPU offscreen pixel-readback `MetalOffscreenRenderTests`)
- `LyromorphAppTests`: **69 executed — 61 passed, 8 opt-in skipped, 0 failures**
- **Combined:** **253 executed, 245 deterministic passed, 8 opt-in skipped, 0 failures**
- **Live opt-in run (`LYROMORPH_INTERACTIVE=1`) on macOS 27.4 / Apple M4 (10 cores, 16 GB RAM, 2560 × 1664 Retina notched display):** **5/8 passed** (ambient audio fallback, hardware notch safe-area `top=37.5 pt` / `notchWidth=208 pt`, live LRCLIB, live MapKit `MKLocalSearch` for Kyoto, live GitHub releases endpoint); **3/8 skipped** (single display, Music Automation not granted, headless key-window activation).
- **Clean-copy packaging:** `rsync` clean copy → `Scripts/package-app.sh` + `codesign --verify --deep --strict` + `plutil -lint` + `hdiutil verify` all passed (`CLEAN_PACKAGE_VERIFIED`).
- **Live `build/Lyromorph.app` idle launch & profiling (`PID 48106`):** `Scripts/profile-styles.sh 6 1 live-idle` measured `0.0–10.8%` one-core `%CPU` (`88,816–95,648 KiB` RSS, `8–13` threads); `Scripts/profile-idle.sh` measured `0.0–11.9%` one-core `%CPU` (`88,816–118,064 KiB` RSS); clean AppleEvent quit; zero crash logs.
- **Visual inspection fixes verified:** Inspected all 7 real GPU shader PNGs and 46-style landscape + 16-style portrait contact sheets; fixed `FluidAura.metal` center pinch, `RidgelineWaves.metal` linear band interpolation, `FisheyeBlur.metal` golden-angle disc sampling, `BranchesView` top node label anchor, `MailStyleView` singularization & header wrap, and `NotesStyleView`/`NotificationsStyleView` header wrap.
- Release build, hardened-runtime ad-hoc codesign, `Info.plist` lint, bundled `LICENSE.txt` / `AppIcon.png` / `LyromorphVisuals_LyromorphVisuals.bundle` check, mocked notarization command flow (`Scripts/test-notarization-flow.sh`), and DMG CRC32 (`hdiutil verify`) all passed.
- Zero IOProc diff confirmed via `git diff main -- Packages/LyromorphAudio/Sources/LyromorphAudio/MusicProcessTap.swift Packages/LyromorphAudio/Sources/LyromorphAudioRing/`.

### What Closed in Code

- **Plan 1 (Player & Control Foundation):** Real `PlayerView` (Card/Immersive/Lyrics modes), Apple Music `Favorite` with pending-write guard, isolated synthetic `Test Lyrics` preview, `TypographyResolver` (7 system-resolved fonts + clamped scale), `HSVColorWheel` + `ColorPalette.applyingOverrides` / Auto Sync / Reset Colors, `DisplaySleepController`, honest `Lock screen player` screensaver wording, on-demand `UpdateChecker`, bundled Apache-2.0 `LICENSE.txt`, and consolidated menu bar.
- **Plan 2 (Displays, Universal Backgrounds, Safe Areas & Edge Glow):** Persistent `DisplayConfiguration` with legacy migration, `DisplayOrchestrator` UUID identity / mirroring / independent preservation / secondary-display sync guard, `Non-lockscreen Visibility` in-session restore, `SharedMetalContext`, `UniversalBackgroundView` (Pure Black, Ambient Mesh, Full-Bleed Artwork, Fluid Artwork Mask), safe-area/notch-exclusion `EdgeGlow.metal` (128-byte uniform struct) with flow speed control.
- **Plan 3 (Native Styles & Contextual Location Cards):** Catalog expanded to **46 themes** (4 classic + 42 newer); opt-in `ContextualLocationResolver` (local `NLTagger`, word-boundary symbol matching, opt-out default, LRU 32, max 4/track, place-name-only `MKLocalSearch`); upgraded classic `ConstellationThemeView` (bounded 4-point sparkle + history decay); shared `NativeInterfacePrimitives`; 11 new style views (`ReticleView`, `StripView`, `BranchesView`, `HaloView`, `NativeDesignView`, `NotesStyleView`, `MailStyleView`, `NotificationsStyleView`, `AmbientLockScreenView`, `CodestyleView`, `CodestyleVisualView`).
- **Plan 4 (32-Band Spectrum & Metal Shaders):** `AudioEnergySnapshot.spectrumBands` (32 log-spaced smoothed bands 20 Hz–12 kHz in `VDSPAudioAnalyzer`, legacy JSON decode default, smooth `AmbientFallbackGenerator` bands); `AuroraTerrain.metal` (80 B) in `VisualView`, `VoxelSpectrum.metal` (208 B, `maxInstances = 4,096`) in `CodestyleView`, `RidgelineWaves.metal` (176 B, 12 ridges) in `CodestyleVisualView`, and `FisheyeBlur.metal` (48 B, max 12 samples) + `CoreTextWordTextureCache` / `FisheyeMetalWordLayerView` (64-entry LRU) + pure `FisheyeSpringEngine` in `FisheyeView` / `FisheyeVisualView`; `dismantleNSView` and reduced-motion `RenderInvalidation` across Metal views.
- **Plan 5 (Profiling & Acceptance):** Added executable `Scripts/profile-styles.sh` (exits `2` when Lyromorph is not running; emits hardware/display header, one-core `%CPU`, RSS, and thread CSV).

### Manual & Hardware Acceptance Matrix

| Area | Status | Notes |
|---|---|---|
| Core/Bridge/Audio/Lyrics/Visuals/App deterministic unit tests | **VERIFIED** | 245 passed, 0 failed, 8 opt-in skipped (253 executed) |
| Release build, ad-hoc hardened-runtime codesign, clean-copy packaging, DMG CRC32, mocked notarization flow | **VERIFIED** | `Scripts/verify-release.sh` & clean `/tmp` copy exited 0 |
| XcodeGen + Release `xcodebuild` | **VERIFIED** | `Scripts/verify-xcode-project.sh` succeeded (`** BUILD SUCCEEDED **`) |
| Zero modification to Core Audio IOProc / ring buffer | **VERIFIED** | Empty `git diff main` |
| All 7 Metal shaders rendered on real Apple M4 GPU + visual inspection | **VERIFIED** | Offscreen pixel tests passed; fixed `FluidAura`, `RidgelineWaves`, `FisheyeBlur` artifacts |
| SwiftUI visual contact sheets (landscape + portrait) | **PARTIAL / VERIFIED** | Pure SwiftUI styles inspected & layout bugs fixed; `Messages + Map` (`ScrollView`) and live `MTKView`-backed tiles (`Visual`, `Codestyle`, `Codestyle Visual`) still need live interactive eye check |
| Physical notched MacBook safe-area geometry (`1710×1112 @ 2x`, `top=37.5pt`, `notchWidth=208pt`) | **VERIFIED** | `testBuiltInDisplaySafeAreaReadsRealHardwareGeometry` passed + notched `EdgeGlow` GPU render inspected |
| Live MapKit `MKLocalSearch` (`Kyoto`) | **VERIFIED** | `testLiveMapKitContextualLocationSearch` passed (1.85s) |
| Live LRCLIB lookup & live GitHub releases endpoint | **VERIFIED** | `testLRCLIBLiveLookup` (2.48s) & `testLiveUpdateCheckerReachesGitHubEndpoint` (1.03s) passed |
| Live `build/Lyromorph.app` idle launch, RSS/CPU profiling, clean quit, zero crash logs | **VERIFIED** | `0.0–11.9%` one-core `%CPU`, ~`87–115 MB` RSS, `EXITED_CLEANLY`, no crash reports |
| VoiceOver & interactive keyboard focus traversal | **UNVERIFIED** | Headless test host cannot activate key window; no VoiceOver audio audit performed |
| Physical multi-display (mirror, independent, portrait, reconnect) | **UNVERIFIED** | Host has 1 display (`testMirroredDisplayWhenMultipleScreensAvailable` skipped) |
| Live Apple Music `Favorite` scripting & Automation permission prompt | **UNVERIFIED** | Music.app not running / Automation permission not granted (`testMusicPlaybackState` skipped) |
| Live Apple TTML / LLM providers | **UNVERIFIED** | No credentials configured in environment |
| Active-playback delivered 60–120 FPS, energy, and end-to-end latency | **UNVERIFIED** | Idle profile verified; active Music playback session not available |
| Real Developer ID notarization & clean-account Gatekeeper acceptance | **UNVERIFIED** | No Developer ID Application cert / notarytool profile in environment |
| Secure macOS login window / Spotify / generic Now Playing | **OUT OF SCOPE** | Non-goals in approved spec |
