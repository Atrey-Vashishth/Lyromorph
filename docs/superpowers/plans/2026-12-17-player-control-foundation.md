# Player and Control Foundation Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Ship a real default player with Favorite, immersive/lyrics modes, isolated Test Lyrics, shared visual settings, typography/color controls, wake/screensaver policy, and update/license actions while preserving existing behavior.

**Architecture:** Add backward-compatible value models to LyromorphCore, Favorite scripting to LyromorphMusicBridge, reusable player/settings components at the App/Visuals seam, then replace the control window's menu duplicate with the real player. This is the first of five subsystem plans implementing the approved visual/control design; display orchestration, additional styles, Metal shaders, and final acceptance have their own plans.

**Tech Stack:** Swift 6, SwiftUI, AppKit, ScriptingBridge, IOKit, Foundation networking, XCTest, ImageRenderer.

**Spec:** `docs/superpowers/specs/2026-12-17-visual-control-gap-closure-design.md`

## Global Constraints

- macOS 15.0+, Apple Silicon, strict Swift 6 concurrency, Xcode 16.4+.
- Keep dependencies local and existing module boundaries intact.
- The Core Audio IOProc must perform zero allocations, zero locks, and zero actor hops; this plan does not modify audio capture.
- Do not add paid APIs, Accessibility permission, SIP changes, virtual audio drivers, Music.app plug-ins, or third-party runtime dependencies.
- Preserve denied-permission, missing-lyrics/artwork, reduced-motion, and hidden-window fallbacks.
- Write a failing test before each behavior change, watch it fail, then implement the smallest coherent fix.
- Do not expose Spotify, generic Now Playing, secure-loginwindow rendering, or automatic updates.
- Do not execute any commit step without separate user approval. If commits are not authorized, leave changes uncommitted and report the exact files instead.

## Review Focus

- Existing `AppSettings.v1` payloads lack every new key; decoding must preserve all legacy values and current defaults. **Pinned by Task 1, Steps 1–4.**
- A Favorite response may arrive after the user changes tracks; it must not update the new track or report stale success. **Pinned by Task 2, Steps 1–4.**
- Test Lyrics may run during real playback; preview timers and fixtures must not mutate live playback, providers, caches, or transport. **Pinned by Task 4, Steps 1–4.**
- Music may be paused or hidden while wake/screensaver settings change; assertions must follow playback/policy rather than window visibility alone. **Pinned by Task 7, Steps 1–4.**
- Update responses may be malformed, missing a tag, non-2xx, or offline; none may produce a false update result or crash. **Pinned by Task 8, Steps 1–4.**

---

### Task 1: Additive Visual Settings and Migration

**Files:**
- Modify: `Packages/LyromorphCore/Sources/LyromorphCore/AppSettings.swift`
- Modify: `Packages/LyromorphCore/Sources/LyromorphCore/VisualModels.swift`
- Create: `Packages/LyromorphCore/Sources/LyromorphCore/TypographySettings.swift`
- Test: `Packages/LyromorphCore/Tests/LyromorphCoreTests/CoreModelTests.swift`

**Interfaces:**
- Consumes: existing `AppSettings`, `ColorPalette`, `RGBColor`, and `MinimalBackdropMode` decoding.
- Produces:
  ```swift
  public enum LyricFontChoice: String, Codable, CaseIterable, Hashable, Sendable {
      case sfPro, sfRounded, newYork, helveticaNeue, avenirNext, futura, didot
      public var displayName: String { get }
  }

  public enum BackgroundMode: String, Codable, CaseIterable, Hashable, Sendable {
      case pureBlack, ambientMesh, fullBleedArtwork, fluidArtworkMask
  }

  public struct TypographySettings: Codable, Hashable, Sendable {
      public var font: LyricFontChoice
      public var textScale: Double // clamped to 0.75...1.5
      public init(font: LyricFontChoice = .sfPro, textScale: Double = 1)
  }
  ```
- `AppSettings` gains `typography`, `autoSyncColors`, `lyricTextOverride`, `highlightOverride`, `secondaryTextOverride`, `backgroundMode`, `keepAwakeDuringPlayback`, `screensaverPlayerEnabled`, `nonLockscreenVisibility`, and `contextualLocationCardsEnabled`.
- `ColorPalette` gains `highlight: RGBColor`; its memberwise initializer accepts `highlight: RGBColor? = nil` and uses accent when nil.

- [ ] **Step 1: Write the failing migration/default tests**

Add `testVisualControlSettingsDecodeLegacyPayloadWithCurrentDefaults` and `testPaletteDecodesLegacyWithoutHighlight`. Encode a fixture using the current pre-change `AppSettings` defaults, decode after the change, and assert:

```swift
XCTAssertEqual(decoded.typography, TypographySettings())
XCTAssertTrue(decoded.autoSyncColors)
XCTAssertEqual(decoded.backgroundMode, .ambientMesh)
XCTAssertFalse(decoded.keepAwakeDuringPlayback)
XCTAssertTrue(decoded.screensaverPlayerEnabled)
XCTAssertTrue(decoded.nonLockscreenVisibility)
XCTAssertFalse(decoded.contextualLocationCardsEnabled)
XCTAssertEqual(decoded.selectedTheme, legacy.selectedTheme)
XCTAssertEqual(decoded.edgeGlow, legacy.edgeGlow)
XCTAssertEqual(legacyPalette.highlight, legacyPalette.accent)
```

Also test `.pureBlack` legacy backdrop migration, text scales `-1`, `1`, `2`, and `.nan` clamping to `0.75`, `1`, `1.5`, and `1`, and all seven font raw-value round trips.

- [ ] **Step 2: Run the tests to verify they fail**

Run: `swift test --package-path Packages/LyromorphCore --filter CoreModelTests/testVisualControlSettingsDecodeLegacyPayloadWithCurrentDefaults`
Expected: compilation failure because the new settings/properties do not exist.

- [ ] **Step 3: Implement additive settings with explicit decoding defaults**

Add the types and properties above. Extend `CodingKeys` and `init(from:)` with `decodeIfPresent` defaults. Map missing `backgroundMode` from legacy `backdropMode`; preserve `backdropMode` for compatibility. Add explicit `ColorPalette.init(from:)` so missing highlight derives from accent. Keep all existing raw identifiers and defaults unchanged.

- [ ] **Step 4: Run focused and package tests**

Run: `swift test --package-path Packages/LyromorphCore`
Expected: all LyromorphCore tests pass, including all pre-existing settings/catalog tests.

- [ ] **Step 5: Commit only with separate approval**

```bash
git add Packages/LyromorphCore/Sources/LyromorphCore/AppSettings.swift Packages/LyromorphCore/Sources/LyromorphCore/VisualModels.swift Packages/LyromorphCore/Sources/LyromorphCore/TypographySettings.swift Packages/LyromorphCore/Tests/LyromorphCoreTests/CoreModelTests.swift
git commit -m "feat: add visual control settings migration"
```

### Task 2: Favorite Track Through MusicBridge

**Files:**
- Modify: `Packages/LyromorphCore/Sources/LyromorphCore/PlaybackModels.swift`
- Modify: `Packages/LyromorphMusicBridge/Sources/LyromorphMusicBridge/MusicScriptingClient.swift`
- Modify: `Packages/LyromorphMusicBridge/Sources/LyromorphMusicBridge/PlaybackSyncEngine.swift`
- Modify: `Packages/LyromorphVisuals/Sources/LyromorphVisuals/TransportActions.swift`
- Modify: `App/AppModel.swift`
- Test: `Tests/LyromorphAppTests/TestMusicScripting.swift`
- Test: `Tests/LyromorphAppTests/TransportIntegrationTests.swift`

**Interfaces:**
- Consumes: existing Music scripting permission, refresh, and transport-error paths.
- Produces:
  ```swift
  public protocol MusicScripting: Sendable {
      // existing requirements remain
      func setFavorited(_ favorited: Bool, forTrackID trackID: String) async throws
  }

  public func setFavorited(_ favorited: Bool, forTrackID trackID: String) async throws // PlaybackSyncEngine
  public var isFavoriteWritePending: Bool { get } // AppModel
  public var toggleFavorite: @Sendable () -> Void // TransportActions property
  ```
- `TrackMetadata` gains `isFavorited: Bool`, default false with backward-compatible decoding.

- [ ] **Step 1: Write failing Favorite behavior tests**

Extend `PermissionScripting` with a configurable track, Favorite value, write delay/error, and call counts. Add tests:

```swift
func testFavoriteCompletionRefreshesAuthoritativeValue() async
func testFavoriteFailurePreservesCurrentTrackAndSurfacesError() async
func testLateFavoriteCompletionCannotOverwriteNewerTrack() async
func testFavoriteWithoutTrackDoesNotScript() async
```

The race test starts a delayed Favorite write for track A, injects track B, then releases the write. Assert track B's `isFavorited` and identity remain authoritative and no success state from A is applied to B.

- [ ] **Step 2: Run tests to verify they fail**

Run: `swift test --filter TransportIntegrationTests`
Expected: compilation failure because Favorite APIs/properties are absent.

- [ ] **Step 3: Implement Favorite read/write with generation guarding**

Read Music's `favorited` property in `currentTrack()` and write it through the current track object after verifying `persistentID`. `PlaybackSyncEngine.setFavorited` writes then awaits `refresh()`.

In `AppModel`, add a monotonically increasing operation token and pending flag. Capture the source track ID and target value; after the write/refresh, apply state only if the operation is latest and the current track ID still matches. Use `performTransport` error semantics. Add `TransportActions.toggleFavorite` and wire it from `transportActions()`.

- [ ] **Step 4: Run integration and package tests**

Run: `swift test --filter TransportIntegrationTests && swift test --package-path Packages/LyromorphMusicBridge && swift test --package-path Packages/LyromorphCore`
Expected: all invoked tests pass; no live Music test is claimed.

- [ ] **Step 5: Commit only with separate approval**

```bash
git add Packages/LyromorphCore/Sources/LyromorphCore/PlaybackModels.swift Packages/LyromorphMusicBridge/Sources/LyromorphMusicBridge/MusicScriptingClient.swift Packages/LyromorphMusicBridge/Sources/LyromorphMusicBridge/PlaybackSyncEngine.swift Packages/LyromorphVisuals/Sources/LyromorphVisuals/TransportActions.swift App/AppModel.swift Tests/LyromorphAppTests/TestMusicScripting.swift Tests/LyromorphAppTests/TransportIntegrationTests.swift
git commit -m "feat: add Apple Music favorite control"
```

### Task 3: Real Player Presentation and View Modes

**Files:**
- Create: `App/PlayerPresentationState.swift`
- Create: `App/PlayerView.swift`
- Modify: `App/AppModel.swift`
- Test: `Tests/LyromorphAppTests/PlayerPresentationTests.swift`

**Interfaces:**
- Consumes: Task 1 settings and Task 2 Favorite transport.
- Produces:
  ```swift
  enum PlayerViewMode: Hashable { case card, immersive, lyrics }

  struct PlayerPresentationState: Hashable {
      private(set) var mode: PlayerViewMode
      mutating func showCard()
      mutating func toggleImmersive()
      mutating func toggleLyrics()
  }
  ```
- `PlayerView` consumes `AppModel`, local presentation state, and existing `VisualizerStageView`; Task 4 adds its preview state.

- [ ] **Step 1: Write failing mode and player integration tests**

Test the exact transitions: card → immersive → card; card → lyrics → card; immersive → lyrics → immersive; repeated Lyrics toggles never lose the return mode. Add an `ImageRenderer` smoke test at `360×560` and `900×650` with real fixtures for all three modes. Assert Favorite/Lyrics/Settings controls exist and lyric mode uses the currently selected theme rather than mutating `settings.selectedTheme`.

- [ ] **Step 2: Run tests to verify they fail**

Run: `swift test --filter PlayerPresentationTests`
Expected: compilation failure because player presentation types/views do not exist.

- [ ] **Step 3: Implement Card, Immersive, and Lyrics modes**

Build Card with centered rounded artwork, adaptive background, title/artist, optional active-line caption, Favorite/Previous/Play-Pause/Next/Options, Lyrics pill, and bottom Settings/view controls. Build Immersive with aspect-fill artwork, scrim/vignette, bounded breathing only when motion is allowed, and floating frosted transport. Lyrics embeds the selected `VisualizerStageView` and restores the previous mode on exit.

Use existing transport, palette, empty-state, reduced-motion, focus, and auto-hide policies. Options contains existing theme/display/clock/glow/motion/backdrop actions. Settings presents the existing `EdgeGlowSettingsPopover` in this task; Task 6 replaces it with the consolidated panel. Do not change the saved default theme or open a second control window.

- [ ] **Step 4: Run player and startup tests**

Run: `swift test --filter PlayerPresentationTests && swift test --filter AppStartupTests && swift test --filter ControlWindowTests`
Expected: all invoked tests pass on both tested sizes without duplicate windows.

- [ ] **Step 5: Commit only with separate approval**

```bash
git add App/PlayerPresentationState.swift App/PlayerView.swift App/AppModel.swift Tests/LyromorphAppTests/PlayerPresentationTests.swift
git commit -m "feat: add native player presentation modes"
```

### Task 4: Isolated Synthetic Test Lyrics

**Files:**
- Create: `Packages/LyromorphVisuals/Sources/LyromorphVisuals/SyntheticLyricsPreview.swift`
- Modify: `App/PlayerPresentationState.swift`
- Modify: `App/PlayerView.swift`
- Test: `Packages/LyromorphVisuals/Tests/LyromorphVisualsTests/SyntheticLyricsPreviewTests.swift`
- Test: `Tests/LyromorphAppTests/PlayerPresentationTests.swift`

**Interfaces:**
- Consumes: `VisualizerFrameState`, `PresentationFrame`, and Task 3 player modes.
- Produces:
  ```swift
  public enum SyntheticLyricsPreview {
      public static let duration: TimeInterval // 24 seconds
      public static func frameState(
          at position: TimeInterval,
          viewport: ViewportSize,
          typography: TypographySettings
      ) -> VisualizerFrameState
  }
  ```
- `PlayerPresentationState` gains `isPreviewing`, `startPreview()`, and `stopPreview()`; entering preview records no real track identifier or playback position.

- [ ] **Step 1: Write failing determinism and isolation tests**

Assert the fixture contains only original synthetic text, clamps negative/NaN positions to zero, wraps only the local preview position at 24 seconds, and returns identical lyrics/track identity for identical input. In App tests, start real playback with a counting scripting fake, run preview start/stop, and assert zero additional scripting, transport, provider, and cache calls and no change to `model.frameState.playback` or `model.frameState.lyrics`.

- [ ] **Step 2: Run tests to verify they fail**

Run: `swift test --package-path Packages/LyromorphVisuals --filter SyntheticLyricsPreviewTests && swift test --filter PlayerPresentationTests`
Expected: compilation failure because the synthetic preview API/state is absent.

- [ ] **Step 3: Implement the local preview**

Create a small original fixture with direct word timings and a placeholder gradient/artwork-free state. `PlayerView` owns the preview start date and uses a bounded `TimelineView` only while previewing, visible, and motion-allowed. Preview shows `Preview — not Now Playing`; stopping it restores the exact previous player mode and live state. No provider, MusicBridge, cache, or AppModel playback mutation is allowed in this path.

- [ ] **Step 4: Run preview and visuals tests**

Run: `swift test --package-path Packages/LyromorphVisuals --filter SyntheticLyricsPreviewTests && swift test --filter PlayerPresentationTests`
Expected: all preview determinism, reduced-motion, and isolation tests pass.

- [ ] **Step 5: Commit only with separate approval**

```bash
git add Packages/LyromorphVisuals/Sources/LyromorphVisuals/SyntheticLyricsPreview.swift Packages/LyromorphVisuals/Tests/LyromorphVisualsTests/SyntheticLyricsPreviewTests.swift App/PlayerPresentationState.swift App/PlayerView.swift Tests/LyromorphAppTests/PlayerPresentationTests.swift
git commit -m "feat: add isolated lyric preview"
```

### Task 5: Shared Typography and Effective Palette

**Files:**
- Create: `Packages/LyromorphVisuals/Sources/LyromorphVisuals/TypographyResolver.swift`
- Modify: `Packages/LyromorphVisuals/Sources/LyromorphVisuals/Presentation/PresentationFrame.swift`
- Modify: `Packages/LyromorphVisuals/Sources/LyromorphVisuals/Presentation/PresentationPrimitives.swift`
- Modify: `Packages/LyromorphVisuals/Sources/LyromorphVisuals/VisualizerStageView.swift`
- Modify: `Packages/LyromorphVisuals/Sources/LyromorphVisuals/ConstellationThemeView.swift`
- Modify: `Packages/LyromorphVisuals/Sources/LyromorphVisuals/KineticTypographyThemeView.swift`
- Modify: `Packages/LyromorphVisuals/Sources/LyromorphVisuals/MessagesMapThemeView.swift`
- Modify: `Packages/LyromorphVisuals/Sources/LyromorphVisuals/MinimalCanvasThemeView.swift`
- Modify: `Packages/LyromorphCore/Sources/LyromorphCore/VisualModels.swift`
- Modify: `App/AppModel.swift`
- Test: `Packages/LyromorphVisuals/Tests/LyromorphVisualsTests/TypographyResolverTests.swift`
- Test: `Packages/LyromorphVisuals/Tests/LyromorphVisualsTests/PresentationMatrixTests.swift`
- Test: `Packages/LyromorphVisuals/Tests/LyromorphVisualsTests/ColorPaletteTests.swift`

**Interfaces:**
- Consumes: Task 1 `TypographySettings`, `LyricFontChoice`, and palette override fields.
- Produces:
  ```swift
  public enum TypographyResolver {
      public static func scaled(_ points: Double, settings: TypographySettings) -> Double
      public static func font(points: Double, weight: Font.Weight, settings: TypographySettings) -> Font
  }

  extension ColorPalette {
      public func applyingOverrides(
          autoSync: Bool,
          lyricText: RGBColor?,
          highlight: RGBColor?,
          secondaryText: RGBColor?
      ) -> ColorPalette
  }
  ```
- `VisualizerFrameState` and `PresentationFrame` expose typography settings to every classic/new renderer.

- [ ] **Step 1: Write failing typography/palette tests**

Assert seven font choices resolve with system fallback, `20` points scales to `15` at `0.75` and `30` at `1.5`, and all results remain finite. Assert Auto Sync ignores overrides, manual mode maps lyric/highlight/secondary overrides to primary/highlight/secondary, and Reset-equivalent nil overrides preserve the extracted palette. Add matrix fixtures at maximum scale with long lines and tall/narrow viewports; assert finite fitting and full accessible line text.

- [ ] **Step 2: Run tests to verify they fail**

Run: `swift test --package-path Packages/LyromorphVisuals --filter TypographyResolverTests && swift test --package-path Packages/LyromorphVisuals --filter PresentationMatrixTests`
Expected: compilation failure because typography/effective-palette APIs are absent.

- [ ] **Step 3: Route every renderer through shared typography and palette resolution**

Implement system designs for SF Pro/SF Rounded/New York and named system-font lookup with fallback for the remaining fonts. Apply the resolver to all classic and 31 newer styles; preserve weight/design intent and viewport clamps. `AppModel.frameState(for:)` applies overrides to the current interpolated palette without changing the cached extracted palette. Toggling Auto Sync on reuses current artwork; no network is involved.

- [ ] **Step 4: Run all visuals tests**

Run: `swift test --package-path Packages/LyromorphVisuals`
Expected: all visuals tests pass, including normal/reduced-motion and long-line matrix coverage.

- [ ] **Step 5: Commit only with separate approval**

```bash
git add Packages/LyromorphVisuals/Sources/LyromorphVisuals/TypographyResolver.swift Packages/LyromorphVisuals/Sources/LyromorphVisuals/Presentation Packages/LyromorphVisuals/Sources/LyromorphVisuals/VisualizerStageView.swift Packages/LyromorphVisuals/Sources/LyromorphVisuals/ConstellationThemeView.swift Packages/LyromorphVisuals/Sources/LyromorphVisuals/KineticTypographyThemeView.swift Packages/LyromorphVisuals/Sources/LyromorphVisuals/MessagesMapThemeView.swift Packages/LyromorphVisuals/Sources/LyromorphVisuals/MinimalCanvasThemeView.swift Packages/LyromorphVisuals/Tests/LyromorphVisualsTests/TypographyResolverTests.swift Packages/LyromorphVisuals/Tests/LyromorphVisualsTests/PresentationMatrixTests.swift Packages/LyromorphVisuals/Tests/LyromorphVisualsTests/ColorPaletteTests.swift Packages/LyromorphCore/Sources/LyromorphCore/VisualModels.swift App/AppModel.swift
git commit -m "feat: add shared lyric typography and palette controls"
```

### Task 6: Reusable Visual Settings and Accessible HSV Wheel

**Files:**
- Create: `Packages/LyromorphVisuals/Sources/LyromorphVisuals/HSVColor.swift`
- Create: `Packages/LyromorphVisuals/Sources/LyromorphVisuals/HSVColorWheel.swift`
- Create: `Packages/LyromorphVisuals/Sources/LyromorphVisuals/VisualSettingsPanel.swift`
- Modify: `Packages/LyromorphVisuals/Sources/LyromorphVisuals/EdgeGlowSettingsPopover.swift`
- Modify: `App/PlayerView.swift`
- Modify: `App/SettingsView.swift`
- Test: `Packages/LyromorphVisuals/Tests/LyromorphVisualsTests/HSVColorTests.swift`
- Test: `Tests/LyromorphAppTests/PlayerPresentationTests.swift`

**Interfaces:**
- Consumes: Task 1 settings and Task 5 palette/typography.
- Produces:
  ```swift
  public struct HSVColor: Equatable, Sendable {
      public var hue: Double       // 0...1
      public var saturation: Double // 0...1
      public var brightness: Double // 0...1
      public init(hue: Double, saturation: Double, brightness: Double)
      public init(rgb: RGBColor)
      public var rgb: RGBColor { get }
  }

  public struct VisualSettingsPanel: View {
      public init(
          settings: Binding<AppSettings>,
          onTestLyrics: @escaping @Sendable () -> Void,
          onAdvancedSettings: @escaping @Sendable () -> Void
      )
  }
  ```

- [ ] **Step 1: Write failing conversion and panel tests**

Test HSV/RGB round trips for black, white, the three RGB primaries, arbitrary colors, NaN, and out-of-range inputs. Test wheel drag positions at center and all four cardinal points, plus keyboard brightness adjustment. Player tests assert the Settings button presents the panel, Test Lyrics invokes Task 4, and Reset Colors clears all three overrides and enables Auto Sync.

- [ ] **Step 2: Run tests to verify they fail**

Run: `swift test --package-path Packages/LyromorphVisuals --filter HSVColorTests && swift test --filter PlayerPresentationTests`
Expected: compilation failure because HSV/settings panel types are absent.

- [ ] **Step 3: Implement the reusable panel and wheel**

Build a translucent side panel with visual toggles/sliders, seven-font picker, text-size Reset, Auto Sync and three color controls, Reset Colors, presets, Test Lyrics, existing edge controls, and an advanced-settings link. Implement hue/saturation wheel, brightness slider, swatches, and equivalent labeled sliders/hex value for keyboard/VoiceOver. Reuse the panel in the existing Settings scene instead of maintaining a second edge-control implementation.

- [ ] **Step 4: Run panel and visuals tests**

Run: `swift test --package-path Packages/LyromorphVisuals --filter HSVColorTests && swift test --filter PlayerPresentationTests && swift test --filter ControlWindowTests`
Expected: all invoked tests pass with one reusable control-window presentation.

- [ ] **Step 5: Commit only with separate approval**

```bash
git add Packages/LyromorphVisuals/Sources/LyromorphVisuals/HSVColor.swift Packages/LyromorphVisuals/Sources/LyromorphVisuals/HSVColorWheel.swift Packages/LyromorphVisuals/Sources/LyromorphVisuals/VisualSettingsPanel.swift Packages/LyromorphVisuals/Sources/LyromorphVisuals/EdgeGlowSettingsPopover.swift Packages/LyromorphVisuals/Tests/LyromorphVisualsTests/HSVColorTests.swift App/PlayerView.swift App/SettingsView.swift Tests/LyromorphAppTests/PlayerPresentationTests.swift
git commit -m "feat: add reusable visual settings panel"
```

### Task 7: Wake and Honest Screensaver Policy

**Files:**
- Create: `App/DisplaySleepController.swift`
- Modify: `App/IdleScreensaverManager.swift`
- Modify: `App/AppModel.swift`
- Modify: `App/VisualizerWindowView.swift`
- Modify: `Packages/LyromorphCore/Sources/LyromorphCore/ScreensaverPolicy.swift`
- Test: `Packages/LyromorphCore/Tests/LyromorphCoreTests/CoreModelTests.swift`
- Test: `Tests/LyromorphAppTests/DisplaySleepControllerTests.swift`

**Interfaces:**
- Consumes: Task 1 `keepAwakeDuringPlayback` and `screensaverPlayerEnabled` settings.
- Produces:
  ```swift
  @MainActor
  final class DisplaySleepController {
      init(createAssertion: @escaping (String) -> UInt32,
           releaseAssertion: @escaping (UInt32) -> Void)
      func update(isPlaying: Bool, keepAwake: Bool, screensaverVisible: Bool)
      func stop()
  }

  public static func shouldActivate(
      idleTime: TimeInterval,
      timeout: TimeInterval,
      isPlaying: Bool,
      allowPaused: Bool,
      playerEnabled: Bool,
      showsClock: Bool
  ) -> Bool

  public static func shouldPresentClockOnly(
      isScreensaver: Bool,
      isPlaying: Bool,
      playerEnabled: Bool,
      showsClock: Bool
  ) -> Bool

  public static func shouldHoldDisplaySleep(
      keepAwake: Bool,
      isPlaying: Bool,
      screensaverVisible: Bool
  ) -> Bool
  ```

- [ ] **Step 1: Write failing policy/assertion tests**

Cover playing with hidden windows and Keep Awake true, pause/stop, setting disabled, screensaver visible with Keep Awake false, repeated updates without duplicate assertions, and idempotent stop. Test screensaver player disabled: clock shown when `showsClock` is true and no overlay when false. Test enabled player uses normal assigned-style routing rather than forcing Ambient Lock Screen.

- [ ] **Step 2: Run tests to verify they fail**

Run: `swift test --filter DisplaySleepControllerTests && swift test --package-path Packages/LyromorphCore --filter CoreModelTests`
Expected: compilation failure because the controller/new policy inputs are absent.

- [ ] **Step 3: Centralize assertion lifecycle and screensaver selection**

Move IOKit assertion ownership out of `IdleScreensaverManager` into `DisplaySleepController`. `AppModel` updates it after playback, lifecycle, and relevant settings changes. Keep Awake follows Music playback regardless of window visibility; existing visible-screensaver playback behavior remains. Update clock-only/activation policy so player-disabled idle mode never renders artwork, lyrics, shaders, or edge player.

- [ ] **Step 4: Run policy and app tests**

Run: `swift test --package-path Packages/LyromorphCore && swift test --filter DisplaySleepControllerTests && swift test --filter DedicatedBackgroundTests && swift test --filter DisplayOrchestratorTests`
Expected: all invoked tests pass; assertions are created/released exactly once per state transition.

- [ ] **Step 5: Commit only with separate approval**

```bash
git add App/DisplaySleepController.swift App/IdleScreensaverManager.swift App/AppModel.swift App/VisualizerWindowView.swift Packages/LyromorphCore/Sources/LyromorphCore/ScreensaverPolicy.swift Packages/LyromorphCore/Tests/LyromorphCoreTests/CoreModelTests.swift Tests/LyromorphAppTests/DisplaySleepControllerTests.swift
git commit -m "feat: centralize wake and screensaver policy"
```

### Task 8: Manual Update Check and Bundled License

**Files:**
- Create: `App/UpdateChecker.swift`
- Create: `App/Resources/LICENSE.txt`
- Modify: `App/AppModel.swift`
- Modify: `App/Info.plist` only if the bundle lacks a marketing-version value
- Test: `Tests/LyromorphAppTests/UpdateCheckerTests.swift`
- Test: `Tests/LyromorphAppTests/LicenseResourceTests.swift`
- Modify: `PRIVACY.md`

**Interfaces:**
- Consumes: bundle marketing version and explicit user action only.
- Produces:
  ```swift
  enum UpdateCheckResult: Equatable {
      case upToDate(current: String)
      case updateAvailable(current: String, latest: String, url: URL)
      case unavailable(String)
  }

  struct UpdateChecker: Sendable {
      init(currentVersion: String, session: URLSession)
      func checkLatestRelease() async -> UpdateCheckResult
  }
  ```
- The endpoint is exactly `https://api.github.com/repos/Atrey-Vashishth/Lyromorph/releases/latest`; no background caller is permitted.

- [ ] **Step 1: Write failing update/license tests**

Use mocked URL protocol responses for newer/equal/older semantic tags, optional leading `v`, malformed/missing `tag_name`/`html_url`, non-2xx, timeout/offline, and invalid JSON. Assert only a valid newer tag returns `updateAvailable`. Verify `App/Resources/LICENSE.txt` exactly equals root `LICENSE` and `PRIVACY.md` documents on-demand GitHub metadata/IP behavior with no background checks.

- [ ] **Step 2: Run tests to verify they fail**

Run: `swift test --filter UpdateCheckerTests && swift test --filter LicenseResourceTests`
Expected: compilation failure because UpdateChecker does not exist; license/resource assertions fail.

- [ ] **Step 3: Implement on-demand checking and license resource**

Implement a short-timeout GET with no credentials and semantic numeric component comparison. Validate HTTPS release URLs before offering to open them. Return user-safe errors without logging response bodies. Copy root `LICENSE` verbatim into the app resource and expose it through a readable License view. Update privacy documentation.

- [ ] **Step 4: Run tests and resource verification**

Run: `swift test --filter UpdateCheckerTests && swift test --filter LicenseResourceTests && swift build`
Expected: all invoked tests/build pass and the app target contains the license resource.

- [ ] **Step 5: Commit only with separate approval**

```bash
git add App/UpdateChecker.swift App/Resources/LICENSE.txt App/AppModel.swift App/Info.plist Tests/LyromorphAppTests/UpdateCheckerTests.swift Tests/LyromorphAppTests/LicenseResourceTests.swift PRIVACY.md
git commit -m "feat: add manual update and license views"
```

### Task 9: Replace Control Window and Consolidate Menu Actions

**Files:**
- Modify: `App/ControlWindowController.swift`
- Modify: `App/MenuBarContentView.swift`
- Modify: `App/SettingsView.swift`
- Modify: `App/LyromorphApp.swift` only if Settings/openSettings wiring requires it
- Modify: `App/AppModel.swift`
- Test: `Tests/LyromorphAppTests/AppStartupTests.swift`
- Test: `Tests/LyromorphAppTests/ControlWindowTests.swift`
- Create: `Tests/LyromorphAppTests/MenuBarContentTests.swift`
- Modify: `README.md`
- Modify: `SUPPORT.md`

**Interfaces:**
- Consumes: all prior tasks in this plan.
- Produces: `Open Lyromorph` opens the real player; menu actions mutate the same `AppModel.settings` and call the same model methods as player controls. Display selection and Non-lockscreen Visibility remain unexposed until their subsystem plan implements them.

- [ ] **Step 1: Write failing startup/menu integration tests**

Assert startup presents one player window before permission lookup finishes. Assert Open Lyromorph reuses it after close. Exercise every new menu action and compare resulting model state/call counts with the corresponding player action: style, Keep Screen Awake, Lock screen player, font, text scale/reset, Auto Sync/colors/reset, update, license, Settings, Permission Setup, Report a Bug, and Quit routing. Assert no background update task is started at app launch.

- [ ] **Step 2: Run tests to verify they fail**

Run: `swift test --filter AppStartupTests && swift test --filter ControlWindowTests && swift test --filter MenuBarContentTests`
Expected: failures because the control window still contains `MenuBarContentView` and requested menu actions are absent.

- [ ] **Step 3: Integrate the player and complete this plan's menu scope**

Replace `ControlWindowRootView`'s menu duplicate with `PlayerView`, preserving onboarding and settings presentations. Use native submenus for style, font, and colors. Add only fully wired actions from Tasks 1–8; do not add placeholder display checkboxes or visibility toggles. Keep existing transport scrubber/actions working in the menu or remove duplicate transport UI in favor of the player without changing behavior. Update README/SUPPORT for the actual controls and honest screensaver wording.

- [ ] **Step 4: Run the full verification suite**

Run: `Scripts/verify-release.sh`
Expected: all package/app tests, Release build, packaging, mocked notarization-flow, code-sign checks, plist/icon/resource checks, and DMG verification exit 0. Record any skipped interactive tests; do not claim visual/hardware/live-provider acceptance.

- [ ] **Step 5: Commit only with separate approval**

```bash
git add App/ControlWindowController.swift App/MenuBarContentView.swift App/SettingsView.swift App/LyromorphApp.swift App/AppModel.swift Tests/LyromorphAppTests/AppStartupTests.swift Tests/LyromorphAppTests/ControlWindowTests.swift Tests/LyromorphAppTests/MenuBarContentTests.swift README.md SUPPORT.md
git commit -m "feat: ship native player control surface"
```

## Plan Self-Review

- **Spec coverage:** This plan intentionally covers the approved design's domain foundation (except per-display/spectrum models), player, Favorite, Test Lyrics, typography/colors, settings, wake/screensaver controls, update/license, and relevant menu/startup integration. Later plans cover display assignments/backgrounds/edge geometry, additional native styles/contextual cards, Metal shader presentations/fisheye upgrades, and final profiling/acceptance.
- **Type consistency:** `TypographySettings`, `BackgroundMode`, `ColorPalette.highlight`, Favorite scripting, `PlayerPresentationState`, `SyntheticLyricsPreview`, `VisualSettingsPanel`, `DisplaySleepController`, and `UpdateChecker` names are the contracts later tasks/plans must reuse.
- **Verification boundary:** Unit/integration/image tests establish logic and image production only. Live Favorite, VoiceOver, delivered FPS/CPU, physical displays/notches, and visual quality remain manual evidence.
- **Commit boundary:** Commit commands are prepared for frequent review checkpoints but remain disabled until the user separately approves commits.
