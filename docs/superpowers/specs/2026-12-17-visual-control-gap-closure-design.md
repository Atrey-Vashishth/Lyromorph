# Visual and Control Gap Closure Design

Date: 2026-12-17  
Status: Approved

## Intent

Close the largest native visual and control gaps identified in `docs/research/2026-12-17-product-spec-gap-audit.md` while preserving Lyromorph's working Apple Music, lyric, audio, and release foundations.

The result should feel like one coherent macOS product: a useful default player, a complete menu-bar controller, configurable per-display presentations, honest screensaver behavior, and substantially richer native lyric and shader styles.

## Why

The audit found a substantive engine behind an incomplete product surface. Rebuilding playback or adding integrations first would put the largest visual gaps behind new API, credential, licensing, and policy decisions. The user selected visual/control work first so most requested capabilities can ship without those blockers.

## Goals

- Add the requested default card player, immersive artwork, lyric view, working Favorite action, options, settings, and synthetic Test Lyrics preview.
- Complete the menu-bar controls for styles, displays, wake behavior, visibility, typography, colors, updates, license, and quit.
- Replace fixed Single/Mirror/Split selection with persistent per-screen enablement and mirrored or independent assignments.
- Add the missing native lyric styles and improve similarly named existing styles where the requested behavior differs.
- Add universal black, ambient, full-bleed artwork, and fluid-art backgrounds.
- Add aurora terrain, voxel spectrum, and ridgeline Metal presentations with kinetic lyrics.
- Add safe-area-aware edge geometry, speed control, and an accessible HSV color wheel.
- Preserve settings migration, reduced motion, accessibility, hidden-window suspension, and the real-time audio callback boundary.
- Add meaningful performance measurements and keep all unperformed visual/hardware checks explicitly unverified.

## Non-goals

- Spotify, generic system Now Playing, private MediaRemote, or system-wide audio capture.
- Rendering over or replacing the authenticated macOS login window.
- A universal source or guarantee of true word-level lyric timing.
- Automatic app updates, background update checks, or a new updater framework.
- Music.app plug-ins, Accessibility permission, SIP changes, virtual audio drivers, paid APIs, or third-party runtime dependencies.
- Pixel-identical copies of another product or use of proprietary screenshots, fonts, videos, source, or assets.
- Real Messages, Notes, Mail, or Notification Center integration. These are original lyric visualizations styled as native interfaces.

## Anti-goals

The work fails if it:

- leaves visible placeholder controls or labels an estimated/interpolated lyric as true word synchronization;
- changes the IOProc to allocate, lock, hop actors, or log;
- continues full-rate visual work while all visual windows are hidden;
- breaks existing saved settings, classic theme identifiers, transport, permission fallbacks, or release packaging;
- sends lyric text or track data to a new network service without an explicit user action or opt-in;
- claims visual fidelity, physical notch/multi-display behavior, VoiceOver, delivered FPS, CPU, or live MapKit acceptance from unit/image tests;
- adds independent renderer architectures for every style instead of shared primitives and surfaces.

## Approaches considered

### A. Visual/control gap closure first — chosen

Extend the existing native modules and Apple Music pipeline. Build the player, settings/display model, native styles, backgrounds, shaders, and controls in buildable vertical slices.

**Why:** closes the largest set of gaps without waiting on external playback-source and policy decisions.

**Cost:** substantial settings migration, Metal work, and a large manual visual/hardware acceptance matrix.

### B. Playback integration first — deferred

Abstract playback sources and add Spotify/system audio before changing the product surface.

**Tradeoff:** would reshape the core and require supported Spotify/Now Playing routes before most users saw visual improvements. It does not match the selected order.

### C. Combined program — deferred

Design integrations and visual/control work as one program.

**Tradeoff:** broadest coverage, but too many unrelated product and policy decisions would gate the first implementation slice.

## Constraints

- macOS 15+, Apple Silicon, Swift 6 strict concurrency, Xcode 16.4+.
- Keep local module boundaries: Core owns value models; MusicBridge owns Music scripting; Audio owns analysis; Lyrics owns lyric/enrichment acquisition; Visuals owns rendering; App owns orchestration.
- The Core Audio IOProc remains unchanged in behavior: zero allocations, locks, actor hops, or logging. Spectrum extraction runs on the existing analysis timer, not the IOProc.
- Use SwiftUI, AppKit, Metal, CoreText, NaturalLanguage, MapKit, and system fonts already available on macOS.
- Preserve graceful fallbacks for denied permissions, missing lyrics/artwork, Metal failure, reduced motion, empty displays, and network failure.
- New code must be original and Apache-2.0 compatible.
- No private APIs or hardcoded Mac model identifiers for notch geometry.

## Product decisions

These are implementation calls proposed by this design, not decisions inherited from the older specification.

### Player and startup

- **Open Lyromorph** opens a real player window instead of a window containing the menu-bar view. Existing onboarding and advanced settings remain reachable from it.
- The saved visualizer theme does not change during migration. The new player is the default app-control surface; the dedicated visualizer keeps the user's selected theme.
- The player has three local modes: **Card**, **Immersive**, and **Lyrics**. Lyrics enters the selected lyric presentation in the same window and returns to the previous player mode when toggled off.
- Card mode contains centered rounded artwork, title/artist, active-line caption when available, Favorite, Previous, Play/Pause, Next, Options, a Lyrics pill, and a bottom Settings/view bar.
- Immersive mode fills the player viewport with artwork, applies a legibility scrim, adds bounded breathing unless motion is reduced, and floats the compact transport bar.
- **Favorite** reads and writes Music.app's scriptable `favorited` track property through MusicBridge. The button is disabled while a write or refresh is pending and when no track exists. Failures use the existing transport-error path. There is no optimistic success claim.
- **Options** consolidates the existing theme, display, clock, edge-glow, motion, and backdrop actions. It adds no speculative social or playlist behavior.
- **Settings** opens a translucent side panel containing visual controls and a link to the existing advanced Settings scene.
- **Test Lyrics** runs an isolated, original synthetic fixture with explicit `Preview — not Now Playing` labeling. It uses no provider/network calls, does not mutate cached lyrics or real playback, and never invokes transport actions. Reduced motion applies. This is a supported user feature, not a Release-only mock of live state.

### Screensaver and visibility wording

- The existing app-managed idle overlay remains the only lock-like behavior.
- The requested **Lock screen player** setting is exposed with explanatory text: `Lyromorph screensaver only; not the macOS login window.` When enabled, idle activation uses each display's assigned style; it does not force Ambient Lock Screen. When disabled, idle activation shows only the clock when `showsClock` is enabled, with no artwork, lyrics, shader, or edge player; if the clock is also disabled, no idle overlay appears.
- **Non-lockscreen Visibility** applies to dedicated visualizer windows, not the menu bar or control/player window. Disabling it hides and prevents dedicated overlays while unlocked and remembers whether they were active for restoration later in the same app run. Re-enabling restores only that in-session state.
- **Ambient Lock Screen** is a lyric presentation name for the app-managed screensaver and dedicated display. It is never described as a secure system Lock Screen.

### Updates and license

- **Check for Updates…** runs only on demand. It queries `https://api.github.com/repos/Atrey-Vashishth/Lyromorph/releases/latest` with a short timeout, compares the tag with the bundle version, reports errors honestly, and offers to open the releases page.
- There are no background checks, credentials, analytics, automatic downloads, or automatic installation.
- **License…** displays the Apache-2.0 text bundled with the app. The bundled copy is checked against the repository's root `LICENSE` so the two cannot silently diverge.

### Contextual metadata

- Native Design and Messages + Map share an optional contextual location parser.
- NaturalLanguage entity tagging runs locally and selects at most one place candidate per lyric line.
- MapKit search is disabled by default. Enabling **Contextual location cards** permits a bounded MKLocalSearch query for the detected place name; the full lyric line and track metadata are not sent.
- Location requests are generation-cancelled, rate-limited, and cached with a small LRU. Existing local landmark cards continue to work without this option.
- Other supported expressive entities may produce a small inline SF Symbol, never an unverified location pin or preview card.

### Notch behavior

- Edge rendering consumes `NSScreen.safeAreaInsets` and window/screen backing geometry through a value-type `DisplaySafeArea` model.
- Where public AppKit geometry identifies the unsafe top region, the edge path breaks or contours around that region rather than drawing beneath it.
- Public API does not guarantee a complete camera-housing outline on every display/os version. When full notch width is unavailable, the renderer lowers or interrupts the affected top segment to remain in the safe region. It does not guess a Mac model or use private API.
- Pixel-level notch contour acceptance requires a physical notched Mac. A safe-area fallback alone is not claimed as exact contour parity.

### Performance acceptance language

- Configured refresh rates are not reported as delivered FPS.
- Profiling records the test Mac, displays, style, window visibility, duration, and whether ProMotion is active.
- CPU is reported as the Lyromorph process `%CPU` value in macOS one-core units, alongside RSS. The requested `<10%` target uses that same definition so results cannot be confused with total-system percentage.
- These are measurement and optimization goals, not hard release gates. There is no new numeric latency gate in this project. Hardware that cannot run the full matrix leaves those results `UNVERIFIED`; unavailable measurements do not block delivery, and implementation never claims an unmeasured target has passed.

## Architecture

### Core settings and frame models

Extend `AppSettings` additively with backward-compatible decoding:

- global `fontChoice`, `lyricTextScale`, `autoSyncColors`, and explicit lyric/highlight/secondary overrides;
- global `backgroundMode`, `keepAwakeDuringPlayback`, `screensaverPlayerEnabled`, `nonLockscreenVisibility`, and `contextualLocationCardsEnabled`;
- persistent enabled display IDs, independent `displayAssignments`, a shared `mirroredAssignment`, and the mirrored-mode flag;
- existing edge, theme, clock, screensaver, provider, Dock, and motion settings.

Existing `AppSettings.v1` data must decode with defaults matching current behavior. Legacy Single/Mirror/Split values migrate as follows:

- Single: main display enabled, independent assignment using the current global theme;
- Mirror: all currently visible displays enabled and mirrored;
- Split: built-in display assigned Minimal / Canvas, first external assigned the current global theme, independent assignments.

New value types:

- `LyricFontChoice`: SF Pro, SF Rounded, New York, Helvetica Neue, Avenir Next, Futura, Didot. SF Pro/Rounded/New York use system designs; the others resolve installed system fonts with a system-font fallback. No fonts are bundled.
- `TypographySettings`: font choice plus clamped scale `0.75...1.5`, default `1.0`.
- `BackgroundMode`: pureBlack, ambientMesh, fullBleedArtwork, fluidArtworkMask.
- `DisplayAssignment`: stable display UUID, enabled state, theme, and background. Typography and palette remain global in this project.
- `DisplaySafeArea`: edge insets, optional top exclusion, backing scale, and portrait flag.
- `ColorPalette`: add a distinct highlight role with a decoding fallback derived from accent. Existing primary/secondary/accent/deepBackground meanings remain valid.
- `AudioEnergySnapshot`: add exactly 32 normalized, log-spaced spectrum bands with a backward-compatible zero/default value.

`VisualizerFrameState` carries typography, effective background, safe-area geometry, and the resolved palette. `PresentationFrame` carries only the typography/layout values renderers need. Unknown future enum/raw values use the established settings fallback policy rather than crashing or silently rewriting saved data.

### Per-display orchestration

Replace `forcedTheme` with a `DisplayRenderContext` passed to each visualizer window. It contains stable screen identity, assignment, viewport/orientation, and safe area.

`DisplayOrchestrator` owns:

- discovery through `NSScreen` and `CGDisplayCreateUUIDFromDisplayID`;
- display labels that disambiguate identical names;
- enabled-screen reconciliation after connect/disconnect;
- mirrored versus independent assignment behavior;
- one window per enabled connected display;
- preserved assignments for temporarily disconnected displays;
- explicit cleanup when a display or window disappears.

Mirrored mode shares one theme/background assignment across enabled displays. Enabling mirroring adopts the current main display's assignment as the initial shared value. Independent assignments are retained separately while mirrored and restored when mirroring is disabled; edits made during mirroring do not overwrite them. Independent mode applies each display's assignment. Portrait composition is selected from viewport aspect ratio, not a device-name list. Frame timing and playback remain shared through `AppModel`; physical frame-lock across screens is not promised.

Selecting a display changes its window immediately while the app is running and Non-lockscreen Visibility is enabled. A new app launch never opens dedicated visualizers automatically: the user must choose Launch Dedicated Display or use its shortcut. Disabling Non-lockscreen Visibility hides active dedicated windows and remembers that in-session state; re-enabling restores only those windows, never windows from a previous launch.

The old lifecycle cases may remain temporarily for migration/tests, but display behavior must not continue to depend on first-built-in/first-external assumptions once the new model is active.

### Player and app control surface

Add a `PlayerView` at the App/Visuals seam with small components for artwork, transport, view modes, settings side panel, and preview state. `ControlWindowController` presents this view and reuses one window as it does today.

Extend `TransportActions` and MusicBridge with Favorite read/write and immediate authoritative refresh. The operation is generation-guarded so a late response cannot change a newer track's button state.

Consolidate edge and visual settings into one reusable settings panel. Existing advanced credential settings stay in `SettingsView`; the new panel does not duplicate Keychain/provider logic.

A single `DisplaySleepController` owns assertion lifecycle. Existing screensaver playback behavior remains. When `keepAwakeDuringPlayback` is enabled, Music playback holds an assertion regardless of whether the player, dedicated windows, or screensaver is visible; hiding windows alone does not release it. Pause, stop, disabling the setting, or app termination releases it. IOKit assertion creation is injectable for tests.

### Typography and palette

Create one typography resolver used by classic and newer lyric renderers. Every style consumes the selected font and scale through shared primitives; viewport fitting still clamps final sizes to prevent offscreen text.

Auto Sync uses the extracted artwork palette and existing 1.2-second interpolation. Manual mode maps Lyric Text, Highlight, and Secondary Text overrides to the effective palette. Reset Colors clears overrides and restores Auto Sync. Edge-specific custom gradients remain supported; dynamic album-art mode consumes the effective global palette.

The HSV control uses a native color wheel with hue/saturation selection, a brightness slider, preset swatches, and equivalent RGB/hex plus slider controls for keyboard and VoiceOver users. Conversion is clamped and tested in both directions. Reduced motion does not affect color editing.

### Shared background and Metal surface

Move background selection out of Minimal / Canvas into `VisualizerStageView` so every style uses the same layer contract:

1. selected background;
2. optional shader/scene layer;
3. lyric content with legibility treatment;
4. controls/clock;
5. edge glow.

Background behavior:

- **Pure Black:** opaque black with no ambient animation.
- **Ambient Mesh:** retain the procedural palette/audio fields, renamed honestly as an ambient mesh-style gradient rather than claiming a mesh-data implementation.
- **Full-Bleed Artwork:** aspect-fill artwork, bounded breathing/parallax, palette scrim, and vignette; static when motion is reduced or artwork is absent.
- **Fluid Artwork Mask:** centered artwork with a monochrome audio-reactive fluid aura and legibility scrim. Missing artwork uses a procedural placeholder without failing the style.

Introduce a reusable Metal surface/renderer owner for shader backgrounds and effects. It reuses device command queues, compiles pipelines once, bounds texture caches, pauses when inactive, and renders on demand when motion is disabled. Existing edge and ambient paths may be migrated only where this reduces duplication without changing their behavior.

The Audio analyzer derives 32 log-spaced normalized bands from its existing DFT magnitudes on the analysis timer. The fallback generator emits deterministic smooth bands marked `isFallbackAmbient`. No new audio source or IOProc work is added.

## Style catalogue

Existing raw identifiers remain decodable. New identifiers use the `style` prefix. Existing names remain available unless a row explicitly says the renderer is upgraded in place.

| Requested presentation | Implementation decision |
|---|---|
| Constellation Classic | Upgrade classic Constellation with a bounded four-point active-word sparkle, enlarged active word, dim/shrinking history, and per-phrase cleanup while preserving seeded layout. |
| Constellation Reticle | Add `styleReticle`: sequential luminous vectors, animated celestial crosshair, centered artwork, and the shared fluid mask. |
| Native Design | Add `styleNativeDesign` using enhanced incoming frosted/outgoing blue lyric bubbles and optional rich location cards. Keep classic Messages + Map as a separate legacy selection using the same improved primitives. |
| Native Design Notes | Add `styleNativeDesignNotes`: original rich-text note composition with bounded line history and active-word insertion/reveal. |
| Native Design Mail | Add `styleNativeDesignMail`: original message-thread rows, subject/track header, and active lyric body; no real email account integration. |
| Native Design Notifications | Add `styleNativeDesignNotifications`: bounded stacked banners with track/lyric summaries and reduced-motion-safe transitions. |
| Fisheye / Fisheye Visual | Upgrade both existing renderers with playback-driven spring depth, GPU directional/radial text blur, sharp active-word focus, secondary-color history/future, and contextual symbols in Visual. |
| Visual | Upgrade `styleVisual` to aurora contour terrain behind bold kinetic lyrics with a clear active-word highlight. |
| Codestyle | Add `styleCodestyle`: instanced voxel frequency terrain behind heavy kinetic type and code-inspired accents, not merely the existing Script typewriter. |
| Codestyle Visual | Add `styleCodestyleVisual`: monochrome ridgeline waves, bold kinetic lyrics, and restrained contextual glyphs/highlight. |
| Strip | Add `styleStrip`: horizontal ticker in landscape and vertical ticker in portrait with stable active-word focus. |
| Branches | Add `styleBranches`: deterministic bounded typographic branches rooted in the active line, with no unbounded retained history. |
| Halo | Add `styleHalo`: radial lyric ring with active-word focus, bounded words, and viewport-aware radius. |
| Ambient Lock Screen | Add `styleAmbientLockScreen`: drifting words over full-screen artwork for the app screensaver/dedicated display, with honest naming and reduced-motion behavior. |

### Native interface primitives

Messages, Notes, Mail, and Notifications share native-styled containers, line history, typography, and timing rules. They do not instantiate other apps' private views. Map cards retain the existing mount bound and use real MapKit only when available; placeholders remain readable.

### Fisheye text rendering

Use a bounded CoreText word-texture cache and Metal sampling for directional/radial blur. Cache at most 64 word/style textures and use at most 12 samples per blurred word. The active word has a sharp pass. Spring/reveal values are pure functions of playback position so seeks do not replay stale animation queues. Accessibility exposes the real active line outside the texture renderer.

### Audio shader presentations

- **Aurora:** fragment-rendered atmospheric gradient and perspective contour height field driven by spectrum/energy.
- **Voxel:** up to 4,096 instanced bars with fixed spectrum-to-grid mapping and bounded perspective projection.
- **Ridgeline:** fixed-budget parallel procedural ridges on black; no per-frame unbounded mesh allocation.

All three have static reduced-motion frames, Metal-failure fallbacks, capped work independent of lyric length, and shared kinetic lyric/accessibility primitives. Visual defaults to Aurora, Codestyle to Voxel, and Codestyle Visual to Ridgeline; this mapping is a design call because the source specification did not assign them individually.

## Edge glow

Extend `EdgeGlowConfig` with clamped flow speed and safe-area behavior. Keep existing Dynamic/Gradient choices, thickness, intensity, audio response, presets, and reset.

The shader consumes pixel-correct viewport, corner, safe-area/top-exclusion, speed, color, and audio uniforms. Width, brightness, and phase remain audio-reactive. Reduced motion freezes ambient flow and removes onset pulses without removing the user's static edge color.

The settings panel exposes speed and the HSV wheel/presets. Tests cover uniform layout and geometric fallback logic; a physical notched display is required for final contour acceptance.

## Menu-bar controller

The menu contains:

- Open Lyromorph;
- all current and new styles through the shared catalog;
- Keep Screen Awake, Lock screen player with honest screensaver help, and Non-lockscreen Visibility;
- the seven-font picker and text-size slider with Reset;
- connected-screen checkboxes plus Mirror Content and per-screen style/background controls;
- Auto Sync, Lyric Text, Highlight, Secondary Text, and Reset Colors;
- Check for Updates…, License…, Settings…, Permission Setup…, Report a Bug, and Quit.

Long style/display lists use native submenus rather than making the root menu unbounded. Every action updates the same persisted settings and active display contexts; no menu-only shadow state is allowed.

## Accessibility, privacy, and lifecycle

- All new controls have labels, values, focus order, and minimum hit targets. Visual-only text has an accessible lyric-line equivalent.
- Reduced motion removes parallax, drift, spring travel, blur pulses, fluid motion, and beat impacts while retaining the active lyric and static scene.
- Empty, instrumental, unavailable, malformed, and fast-seek states retain the common empty/timing policies.
- Hiding all visual windows stops visual frame work and audio capture as today. Opening a control/player window does not accidentally create duplicate frame loops or display assertions.
- Update checks occur only on demand. Contextual MapKit search is opt-in. Their exact request behavior is added to `PRIVACY.md`.
- Test Lyrics uses original synthetic text and no user library data.
- No credentials, private lyrics collections, personal library data, or identifying logs enter tests or documentation.

## Testing

Write failing tests before each behavior change and run focused package tests before the full suite.

### Core and migration

- Decode every existing settings fixture with unchanged legacy values and correct new defaults.
- Round-trip all new raw identifiers and settings, including unknown-value fallback.
- Verify legacy Single/Mirror/Split migration, stable display identity, reconnects, disconnected-assignment retention, mirrored-assignment adoption/restoration, immediate in-app selection, no automatic launch restoration, and in-session visibility restoration.
- Test typography clamping, palette highlight fallback, HSV/RGB conversion, safe-area geometry, and 32-band normalization.

### Player, menu, and integrations

- Route every player/menu action to the same settings/model state.
- Verify Favorite success/failure, pending state, track-change races, and no-track behavior with mocked Music scripting.
- Prove Test Lyrics never calls transport, providers, cache, or production playback state.
- Verify wake assertion acquisition/release with injected fakes.
- Verify update comparison/error behavior with mocked URL responses and no live network.
- Verify bundled and root license text match.

### Rendering

- Extend route/catalog tests for every new style and ensure legacy identifiers remain distinct.
- Render every new/upgraded style at landscape and portrait sizes, normal/reduced motion, empty/instrumental, long-line, fast-word, missing-artwork, and seek fixtures.
- Check bounded words, banners, textures, branches, bars, map cards, and shader inputs.
- Verify spectrum mapping, blur/spring purity across seeks, safe-area fallback, and static reduced-motion frames.
- Keep `ImageRenderer` assertions limited to image production and layout invariants, never visual acceptance.

### Verification and acceptance

Run all package/app tests and `Scripts/verify-release.sh` after integration slices. Add repeatable profiling for representative classic, native, fisheye, and all three shader styles at single- and available multi-display configurations.

Record manual results or `UNVERIFIED` for:

- every style's visual quality, legibility, and transitions;
- VoiceOver and keyboard traversal;
- physical portrait, mirrored, independent, reconnect, and notched displays;
- live Favorite and Music permission behavior;
- live MapKit cards and update-check presentation;
- delivered FPS, process CPU/RSS, energy, and end-to-end latency;
- fresh-clone packaging, Developer ID notarization, and Gatekeeper acceptance.

## Delivery slices

1. **Domain foundation:** additive settings/migration, typography, palette roles, display contexts, spectrum model, and focused tests.
2. **Player and controls:** real player, Favorite, Lyrics/Immersive modes, settings panel, Test Lyrics, wake/visibility controls, update/license actions, and menu consolidation.
3. **Displays, backgrounds, and edge:** persistent screen assignments, mirroring/independence, portrait/safe-area handling, universal backgrounds, speed/HSV controls, and notch fallback.
4. **Native styles and layouts:** Reticle, Native Design variants, Strip, Branches, Halo, Ambient Lock Screen, Constellation improvements, and contextual metadata.
5. **Metal presentations:** shared surface, spectrum analyzer output, fisheye text blur/springs, Aurora Visual, Voxel Codestyle, and Ridgeline Codestyle Visual.
6. **Acceptance:** full test/release verification, profiling, documentation/privacy updates, and explicit manual-evidence matrix.

Each slice must build, keep existing behavior available, and avoid exposing unfinished placeholder styles as complete. A slice may add internal primitives before enabling its user-facing style.

## Documentation

Update README controls/style inventory, SUPPORT visibility/update/troubleshooting guidance, PRIVACY network behavior, RELEASE acceptance steps, and the audit with implementation status only after evidence exists. Do not edit historical approved designs to imply they included this scope.

## Left to the builder

- Exact control spacing, spring curves, animation durations, color presets, and procedural geometry within the stated bounds.
- Whether an individual native style uses SwiftUI, Canvas, or an existing shared Metal primitive, provided accessibility and reduced-motion behavior remain consistent.
- Concrete shader math and performance optimizations guided by measurements.
- Small focused helpers for display identity, typography, color conversion, and texture caching.
- Commit and PR boundaries, which still require separate user approval.

## Approval notes

The selected approach is visual/control first. The main design calls to review are: Lyrics switches the player into the selected lyric presentation; Options owns existing display controls; updates are manual GitHub release checks; contextual location search is opt-in; true secure Lock Screen integration is excluded; unknown notch geometry uses a safe-area fallback; dedicated displays require explicit launch after restart; mirroring adopts the main display's assignment while preserving independent assignments; Keep Screen Awake applies whenever Music is playing; and performance targets are measurement goals with `<10% CPU` reported as process CPU in one-core units, not hard release gates. Approval covers this scope and these calls before implementation planning begins.
