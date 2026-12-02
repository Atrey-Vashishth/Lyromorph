# Lyromorph

Lyromorph is a native macOS companion for **Apple Music**. It turns Music.app playback into a quiet desk display with synchronized lyrics, reactive edge glow, constellation and kinetic typography, Messages-style MapKit cards, and an OLED minimal player.

## Provenance and Verification

Lyromorph was generated with AI coding tools under human maintainer direction. Architecture, licensing, and release decisions were reviewed iteratively by the maintainer and independent AI code/security reviewers. This is not a claim of comprehensive human code review.

Automated verification covers **103 XCTest tests**, fresh-clone Release packaging, and GitHub CI on Swift 6.1.2/Xcode 16.4. Human interactive testing of Music.app permissions, physical multi-display layouts, MapKit rendering, live Apple TTML/LLM providers, and Developer ID notarization has not been documented. Treat those paths as unverified.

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
