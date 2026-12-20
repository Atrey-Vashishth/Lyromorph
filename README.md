# Lyromorph

Lyromorph is a native macOS companion for **Apple Music**. It turns Music.app playback into a quiet desk display with synchronized lyrics, reactive edge glow, constellation and kinetic typography, Messages-style MapKit cards, and an OLED minimal player.

## Provenance and Verification

Lyromorph was generated with AI coding tools under human maintainer direction. Architecture, licensing, and release decisions were reviewed iteratively by the maintainer and independent AI code/security reviewers. This is not a claim of comprehensive human code review.

Automated verification executes **276 tests** (**259 XCTest** + **17 Swift Testing**; **268 deterministic passed**, **8 opt-in skipped**, **0 failures**): Core 28/28 XCTest + 9/9 Swift Testing, MusicBridge 15/15, Audio 11/11, Lyrics 44/44 XCTest + 5/5 Swift Testing, Visuals 86/86 XCTest + 3/3 Swift Testing (including real Apple M4 GPU offscreen pixel tests for all 7 Metal shaders), App 75 executed (67 passed, 8 opt-in skipped). Clean-copy packaging, Release build, hardened-runtime ad-hoc codesign, plist/LICENSE/icon/bundle checks, mocked notarization command flow, and DMG CRC32 verification all passed. In a live `LYROMORPH_INTERACTIVE=1` run on macOS 27.4 / Apple M4 (10 cores, 16 GB RAM, 2560 × 1664 Retina notched display), **5/8 passed**: ambient audio fallback, real hardware notch safe-area geometry (`top=37.5 pt`, `notchWidth=208 pt`), live LRCLIB lookup, live MapKit `MKLocalSearch` (`Kyoto`), and live GitHub releases endpoint handling; **3/8 skipped** for missing host prerequisites (single display, Apple Music Automation not granted, headless test host unable to activate a key window). Live `build/Lyromorph.app` idle launch profiling recorded `0.0–11.9%` one-core `%CPU`, ~`87–115 MB` RSS, clean AppleEvent exit, and zero crash logs. Repository CI uses Swift 6.1.2/Xcode 16.4. Remaining items without host prerequisites — second physical display, live Apple Music Favorite scripting, VoiceOver audio audit, interactive keyboard activation, live Apple TTML/LLM providers, active-playback multi-style FPS/energy profiling, and real Developer ID notarization / clean-account Gatekeeper acceptance — remain **UNVERIFIED**.

## Requirements

- macOS **15.0 or later**
- Apple Silicon Mac
- **Xcode 16.4 or later**, including Swift 6.1.2 and the macOS 15 SDK
- Music.app
- Optional: Apple Music Automation and System Audio Recording permissions

Lyromorph does not replace Music.app, install a plug-in, require SIP changes, or require a virtual audio driver.

## Build and Open

```bash
git clone https://github.com/Atrey-Vashishth/Lyromorph
cd Lyromorph
Scripts/package-app.sh
open build/Lyromorph.app
```

The packaging script builds the Release app, signs it with hardened runtime, and creates:

- `build/Lyromorph.app`
- `build/Lyromorph.dmg`

Local ad-hoc signing is supported for development. It is **not** notarized or suitable for public Gatekeeper distribution. See `RELEASE.md` for Developer ID signing and notarization.

## First Run

1. Open `build/Lyromorph.app`.
2. Complete **Permission Setup**:
   - **Apple Music Automation** is recommended for playback state and transport.
   - **System Audio Recording** is optional. Denial enables ambient breathing visuals.
3. Start playback in Music.app.
4. Choose **Launch Dedicated Display**.

Lyromorph also appears in the menu bar. Enable **Settings → General → Show Lyromorph in the Dock** if desired. Existing Lyromorph settings, onboarding state, cached lyrics, and Keychain credentials are preserved through legacy migration; see `SUPPORT.md`.

## Controls

- Player window (**Open Lyromorph**): native **Card**, **Immersive**, and **Lyrics** modes with artwork, title/artist, active-line caption (with optional offline romanized subtitle), Apple Music **Favorite**, playback transport and scrubber, **Options**, **Lyrics** pill, **Quick Switcher (`⌘K`)** for fuzzy search across scenes and themes, drag-and-drop or picker import for local `.lrc` / `.ttml` lyrics, per-track **Lyric Sync** offset (`±2.0 s` in `50 ms` steps), translucent **Visual Settings** panel (7 fonts, text scale/reset, HSV color wheel, Auto Sync / manual color overrides / Reset Colors, edge glow controls), and isolated synthetic **Test Lyrics** preview (`Preview — not Now Playing`).
- Menu bar: optional live **Menu-Bar Lyric Ticker**, Open Lyromorph, **Quick Switcher…**, **Scene Profiles** (4 built-in presets + custom saved scenes), **Lyric Sync** (offset adjustment + `.lrc`/`.ttml` import), **Romanized Subtitles**, **Diagnostics HUD**, style picker (46 total styles), **Displays** submenu (per-screen checkboxes, **Mirror Content**, per-display style/background, **Non-lockscreen Visibility**), dedicated display, screensaver, **Keep Screen Awake**, **Lock screen player** (Lyromorph screensaver only; not the macOS login window), font and text-size submenus, color controls, on-demand **Check for Updates…**, bundled **License…**, Settings, Permission Setup, Report a Bug, and Quit.
- Power & audio controls (**Settings → General**): battery-aware frame pacing (30 FPS on battery or Low Power Mode; 60 FPS on AC), **Audio Reactivity** sliders for sensitivity (`0.5×–2.5×`) and noise gate (`0.00–0.25`) without altering ambient fallback visuals, custom **Scene Profiles** management, and live **Diagnostics HUD** overlay (FPS, audio source, power mode, lyrics provider, and timing offset).
- Default global shortcut: **⌥⌘Space** to toggle dedicated display.
- Screensaver: activates after the configured idle interval while Music is playing (or clock-only while paused if enabled). Disabling **Lock screen player** shows only the clock when enabled, or no idle overlay when the clock is also off. Lyromorph’s screensaver is an app-managed overlay, not the authenticated macOS login window.
- Any key or mouse movement beyond 12 points dismisses screensaver mode.

## Lyric Presentation Families

The picker keeps the four classic themes (including upgraded Constellation with bounded four-point active-word sparkle and decaying word history) separate from **42 newer styles** across six families (**46 total styles**):

- **Word Layouts:** nine styles — Ship, Visual (Aurora terrain Metal shader), Scatter, Reel, Mosaic, Slant, Strip (aspect-ratio horizontal/vertical ticker), Branches (deterministic bounded tree), and Halo (radial ring with reduced-motion fallback).
- **Stretch & Impact:** five stretch, bounce, and beat-impact treatments.
- **Camera & Lens:** seven styles — Fisheye & Fisheye Visual (playback-driven pure spring depth/scale + GPU blur via bounded 64-entry CoreText/Metal texture cache), Glide, Iris, Follow Focus, Constellation, and Reticle (luminous vectors, crosshair, centered artwork).
- **Layers & Depth:** seven styles — Echo, Prism, Hinge, Torque, Rush, Codestyle (instanced Voxel spectrum Metal terrain capped at 4,096 instances), and Codestyle Visual (monochrome Ridgeline waves Metal shader).
- **Paper & Print:** five procedural page, ticket, and print treatments.
- **Interfaces & Scenes:** nine styles — Portal, Storyboard, Script, Cutscene, Native Design (frosted/accent bubbles + optional opt-in contextual location cards), Notes, Mail, Notifications, and Ambient Lock Screen.

Universal backgrounds (**Pure Black**, **Ambient Mesh**, **Full-Bleed Artwork**, and **Fluid Artwork Mask**) apply uniformly behind every style via `SharedMetalContext`. Audio analysis extracts 32 log-spaced smoothed spectrum bands (20 Hz–12 kHz) on the existing analysis timer while keeping the Core Audio IOProc untouched. All additions are original native SwiftUI and Metal interpretations built from procedural drawing and system assets. Reduced motion freezes ambient shader motion, removes parallax/spring/blur pulses, and preserves the active lyric and currently revealed words. Empty lyrics and instrumental tracks retain the native empty state.

The `ImageRenderer` matrix covers every newer style in landscape (640 × 360) and portrait (360 × 640), motion enabled and disabled, empty/instrumental, max-scale narrow viewport, and all 46 themes on fast-word, missing-artwork, and backward-seek fixtures. It verifies image production and layout invariants, not manual visual quality or hardware behavior.

For repeatable live process profiling (CPU in one-core `%CPU` units, RSS in KiB, threads, and hardware/display header), launch Lyromorph and run:

```bash
Scripts/profile-styles.sh [samples] [interval_seconds] [label]
```

## Privacy and Network Use

Lyromorph has no analytics or tracking. LRCLIB receives basic track metadata for lyric lookup. Optional Apple TTML and LLM providers are disabled by default and use Keychain for credentials. See `PRIVACY.md` for exact behavior and cache location.

## Development

The project uses local SwiftPM modules:

- `LyromorphCore`
- `LyromorphMusicBridge`
- `LyromorphAudio`
- `LyromorphLyrics`
- `LyromorphVisuals`

Run every check:

```bash
Scripts/verify-release.sh
```

Optional real-device acceptance checks:

```bash
LYROMORPH_INTERACTIVE=1 swift test --filter InteractiveAccessibilityTests
LYROMORPH_INTERACTIVE=1 swift test --filter InteractiveAcceptanceTests
```

Music automation and multi-monitor checks are skipped with an explicit reason when the host cannot perform them. They are never treated as passes.

Verify the generated Xcode project with `xcodegen` on `PATH` or at `.tools/bin/xcodegen`:

```bash
Scripts/verify-xcode-project.sh
DEVELOPMENT_TEAM=YOUR_TEAM_ID Scripts/verify-xcode-project.sh
```

The first command builds with code signing disabled. The second uses your local Apple developer team. Keep team IDs in the environment or Xcode's ignored local project state, never in shared `project.yml`. Generated projects and local tools stay under ignored `.tools/`.

The real-time audio IOProc must not allocate, lock, call actors, or log. Preserve permission fallbacks, reduced-motion behavior, and module boundaries.

## Support and Releases

- `SUPPORT.md` — troubleshooting and recovery.
- `RELEASE.md` — signing, notarization, acceptance checks, and rollback.
- `CHANGELOG.md` — release history.
- `SECURITY.md` — private vulnerability reporting.
- Bug reports: **atrey.work@gmail.com** or the repository’s bug-report template.

## License

Copyright © 2026 **Atrey Vashishth**.

Lyromorph is open source under the **Apache License, Version 2.0** (`Apache-2.0`). Use, reproduction, modification, redistribution, and commercial use are permitted under the license conditions, including preservation of copyright and license notices. See `LICENSE`, `NOTICE`, and `CONTRIBUTING.md`.
