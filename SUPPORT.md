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
3. Check **Settings → Displays** for Single/Mirror/Split mode and display selection.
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

The picker preserves the four classic themes and adds 31 original native SwiftUI interpretations in six sections: **Word Layouts**, **Stretch & Impact**, **Camera & Lens**, **Layers & Depth**, **Paper & Print**, and **Interfaces & Scenes**. They use procedural drawing and system assets, not copied VoxelVerse code, previews, or assets.

Reduced motion keeps the active lyric and currently revealed words while removing camera travel, shaking, folding, spinning, scattering, and beat impacts. Empty lyrics and instrumental tracks use the native empty state instead of a presentation frame.

The current full test run reports **160 deterministic tests passed** and five opt-in tests skipped. The presentation matrix checks non-nil `ImageRenderer` output for every new style with motion enabled and disabled, plus empty and instrumental fixtures. It does not establish visual quality, VoiceOver behavior, physical-display behavior, or live MapKit rendering; those paths remain **UNVERIFIED** pending manual acceptance.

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

Optional idle profiling samples the newest running Lyromorph PID six times at five-second intervals:

```bash
Scripts/profile-idle.sh
```

The script prints only PID, RSS, CPU percentage, and elapsed time. It does not kill the app or collect personal data. A non-zero exit means Lyromorph is not running.

## Roll Back

Install the previous known-good DMG and quit the newer app before replacing it. Your cache and preferences may remain. If a new release breaks playback, clear the track cache before reporting the issue.

## Report a Bug

Use the repository’s bug-report template or email **atrey.work@gmail.com** directly. Include macOS version, Lyromorph version, theme/display mode, permission states, reproduction steps, and redacted logs only. Never include tokens or personal music-library contents.
