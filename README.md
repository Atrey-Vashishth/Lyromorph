# Lyromorph

Lyromorph is a native macOS companion for **Apple Music**. It turns Music.app playback into a quiet desk display with synchronized lyrics, reactive edge glow, constellation and kinetic typography, Messages-style MapKit cards, and an OLED minimal player.

## Provenance and Verification

Lyromorph was generated with AI coding tools under human maintainer direction. Architecture, licensing, and release decisions were reviewed iteratively by the maintainer and independent AI code/security reviewers. This is not a claim of comprehensive human code review.

Automated verification executes **138 deterministic XCTest tests** with zero failures; five opt-in tests are discovered and skipped by default. Release packaging also runs in a fresh clone. Repository CI uses Swift 6.1.2/Xcode 16.4. The latest opt-in run passed live LRCLIB and ambient fallback checks. Keyboard activation, Music Automation permission, and a second display were unavailable, so those checks skipped rather than passed. Manual visual acceptance of the presentation styles, VoiceOver, physical multi-display layouts, live MapKit rendering, live Apple TTML/LLM providers, long-run profiling, and Developer ID notarization remain **UNVERIFIED**.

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

- Menu bar: theme picker, display mode, dedicated display, screensaver, and settings.
- Default global shortcut: **⌥⌘Space** to toggle dedicated display.
- Minimal player: previous, play/pause, next, progress scrubber, clock, backdrop, motion, and edge-glow controls.
- Screensaver: activates after the configured idle interval while Music is playing. Paused clock-only mode is optional.
- Any key or mouse movement beyond 12 points dismisses screensaver mode.

## Lyric Presentation Families

The picker keeps the four classic themes separate from 31 new styles in six families:

- **Word Layouts:** six moving stacks, grids, and clusters.
- **Stretch & Impact:** five stretch, bounce, and beat-impact treatments.
- **Camera & Lens:** six angle, focus, and orbit treatments.
- **Layers & Depth:** five outline, layered-type, and perspective treatments.
- **Paper & Print:** five procedural page, ticket, and print treatments.
- **Interfaces & Scenes:** four window, message, and scene treatments.

All additions are original native SwiftUI interpretations built from procedural drawing and system assets. No VoxelVerse code, previews, or copied assets are included. Reduced motion preserves the active lyric and currently revealed words while removing camera travel, shaking, folding, spinning, scattering, and beat impacts. Empty lyrics and instrumental tracks retain the native empty state.

The `ImageRenderer` matrix covers every new style with motion enabled and disabled, plus empty and instrumental fixtures. It verifies image production, not manual visual quality or hardware behavior.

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
