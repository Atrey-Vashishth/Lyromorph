# Support and Recovery

## Start Here

Use the packaged app, not the raw SwiftPM binary:

```text
build/Lyromorph.app
```

Quit any older Lyromorph instance before opening a new build. Music must be running and have a current track for full metadata and lyrics.

## The display does not open

1. Quit Lyromorph and reopen `build/Lyromorph.app`.
2. Complete Permission Setup and choose **Launch Dedicated Display**.
3. Check **Settings → Displays** (or the menu-bar **Displays** submenu) for per-display enablement, **Mirror Content**, per-display style/background assignments, and **Non-lockscreen Visibility**.
4. If an external monitor was disconnected, reconnect it and try again. Display changes are rebuilt automatically.

## “Play something in Apple Music” appears while music is playing

Check that Music.app has a current track and that **Apple Music Automation** is allowed in System Settings → Privacy & Security → Automation. Lyromorph must be running while the track changes or starts.

## Stuck on “Waiting for lyrics…”

- Confirm the track has lyrics on LRCLIB.
- Check network access to `https://lrclib.net`.
- Skip forward and back to restart the pipeline.
- Use **Advanced → Clear Track Cache** if cached data is stale, then replay the track.
- Apple TTML is optional; disable it if its personal token expired.

## No audio-reactive glow

System Audio Recording permission may be denied or Music.app may not be outputting audio. Lyromorph intentionally falls back to a smooth ambient breathing glow. Enable the permission in System Settings if you want live FFT reactivity.

## Black or blank visualizer

- Check the current theme and select Minimal / Canvas.
- Disable Edge Glow temporarily to isolate rendering issues.
- Pause ambient motion only if desired; reduced-motion mode otherwise keeps lyric timing.
- Restart Lyromorph after changing GPU/display configuration.

## Presentation styles and reduced motion

The picker preserves the four classic themes and provides **42 newer native SwiftUI/Metal styles** (**46 total**) across six sections: **Word Layouts**, **Stretch & Impact**, **Camera & Lens**, **Layers & Depth**, **Paper & Print**, and **Interfaces & Scenes**. This includes **Reticle**, **Strip**, **Branches**, **Halo**, **Native Design** (plus **Notes**, **Mail**, **Notifications**), **Ambient Lock Screen**, **Codestyle** (Voxel spectrum Metal terrain), **Codestyle Visual** (Ridgeline waves Metal shader), **Visual** (Aurora terrain Metal shader), and upgraded **Fisheye** / **Fisheye Visual** (pure playback-driven springs and bounded 64-entry CoreText/Metal blur layer). All styles use universal backgrounds (**Pure Black**, **Ambient Mesh**, **Full-Bleed Artwork**, **Fluid Artwork Mask**) and safe-area-aware edge glow with adjustable flow speed.

Optional **Contextual location cards** (**Settings → Advanced**) is disabled by default; when enabled, it runs local NaturalLanguage entity tagging and sends only a detected place name to MapKit `MKLocalSearch`.

Reduced motion keeps the active lyric and currently revealed words while removing camera travel, shaking, folding, spinning, scattering, blur pulses, and beat impacts, and pauses continuous Metal rendering. Empty lyrics and instrumental tracks use the native empty state instead of a presentation frame.

## Player, Screensaver, and Updates

- **Player window:** **Open Lyromorph** opens the native player with **Card**, **Immersive**, and **Lyrics** views, Apple Music **Favorite**, a **Quick Switcher (`⌘K`)** for fuzzy switching between **Scene Profiles** and all 46 styles, drag-and-drop or picker import for local `.lrc`/`.ttml` lyrics (preserved as `user-imported` so remote providers never overwrite them), per-track **Lyric Sync** offset (`±2.0 s` in `50 ms` steps, saved per track in the cache), optional offline romanized subtitles, a reusable **Visual Settings** panel (typography, HSV color overrides, edge glow), and **Test Lyrics** (an isolated synthetic fixture labeled `Preview — not Now Playing` that never mutates live playback, caches, or providers).
- **Power, audio tuning, ticker, and diagnostics:** **Settings → General** provides **Battery-aware frame pacing** (30 FPS on battery or Low Power Mode; 60 FPS on AC), **Audio sensitivity** (`0.5×–2.5×`) and **Noise gate** (`0.00–0.25`) tuning (ambient fallback visuals remain untouched), custom **Scene Profiles**, an optional **Menu-Bar Lyric Ticker**, and a live **Diagnostics HUD** overlay (FPS, audio source, power mode, lyrics provider, and lyric timing offset).
- **Screensaver scope:** **Lock screen player** controls Lyromorph’s app-managed idle screensaver only — it never renders over or replaces the macOS login window. When disabled, idle activation shows only the clock (if enabled) or nothing at all.
- **Keep Screen Awake:** when enabled, holds a macOS display-sleep assertion whenever Music is playing (even if windows are hidden) and releases it on pause, stop, toggle-off, or quit.
- **Manual Updates & License:** **Check for Updates…** queries GitHub’s latest release endpoint only when you click it (no background checks or auto-install). **License…** displays the bundled Apache-2.0 license text.

The presentation matrix checks non-nil `ImageRenderer` output for every new style with motion enabled and disabled, plus empty, instrumental, max-scale narrow-viewport, fast-word, missing-artwork, and backward-seek fixtures. `MetalOffscreenRenderTests` also renders real GPU pixels for all 7 Metal shaders on Apple Silicon. Physical multi-display setups, VoiceOver audio review, live Apple Music Favorite scripting, live Apple TTML/LLM providers, active-playback FPS/energy profiling, and Developer ID notarization still require manual/credentialed acceptance and remain **UNVERIFIED** where host prerequisites are absent.

## Reset cached lyrics and enrichment

- **Lyrics/cache:** use **Advanced → Clear Track Cache**.
- **Manual cache reset:** quit Lyromorph, remove `~/Library/Application Support/Lyromorph/Cache/`, then reopen. Keep `~/Library/Application Support/Lyromorph/.legacy-cache-migration-resolved`; it prevents the legacy cache from being copied back.
- **Legacy cache:** Lyromorph preserves `~/Library/Application Support/Lumina/Cache/` for rollback. If you no longer want that copy, quit Lyromorph and move the legacy folder to an archive location or to Trash yourself.
- **Credentials:** remove optional entries through the Keychain or Advanced credential controls. Do not store credentials in UserDefaults. Review `PRIVACY.md` before deleting anything.

## Upgrading from Lumina

Missing settings and onboarding state in `com.lyromorph.music` fall back to `com.lumina.music` without deleting the old suite. Keychain reads prefer `com.lyromorph.music.secrets`, fall back to `com.lumina.music.secrets`, and clear both services when credentials are removed. The legacy lyrics cache is copied once; later cache resets do not restore it.

## Opt-In Integration Checks

Run deterministic tests with `swift test` and the full gate with `Scripts/verify-release.sh`.

Optional real-device checks use the same environment variable to avoid accidental service or permission prompts:

```bash
LYROMORPH_INTERACTIVE=1 swift test --filter InteractiveAccessibilityTests
LYROMORPH_INTERACTIVE=1 swift test --filter InteractiveAcceptanceTests
```

Keyboard traversal is skipped when the host cannot activate a key window. Music playback is skipped when Automation permission is missing, Music is not running, or Music has no current track; a stopped player with a current track is valid. Mirrored-display checks are skipped on single-screen hosts. LRCLIB and ambient-audio checks return explicit results when available. Skips are not passes. VoiceOver and physical-display behavior still require manual acceptance.

Optional live profiling samples the newest running Lyromorph PID (idle or style-specific CSV with hardware/display header and `%CPU` in macOS one-core units):

```bash
Scripts/profile-idle.sh
Scripts/profile-styles.sh [samples] [interval_seconds] [label]
```

Both scripts print only process metrics (no personal data) and do not kill the app. `profile-styles.sh` exits with code `2` when Lyromorph is not running.

## Roll Back

Install the previous known-good DMG and quit the newer app before replacing it. Your cache and preferences may remain. If a new release breaks playback, clear the track cache before reporting the issue.

## Report a Bug

Use the repository’s bug-report template or email **atrey.work@gmail.com** directly. Include macOS version, Lyromorph version, theme/display mode, permission states, reproduction steps, and redacted logs only. Never include tokens or personal music-library contents.
