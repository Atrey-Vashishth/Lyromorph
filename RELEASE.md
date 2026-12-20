# Release Guide

## Local Verification

Run the full release gate before signing:

```bash
Scripts/verify-release.sh
```

This runs all package tests, root integration tests, Release build, DMG creation, a mocked notarization command-flow regression test, plist validation, codesign verification, icon/resource checks, hardened-runtime checks, and DMG checksum validation.

Verify the generated Xcode project separately with `xcodegen` on `PATH` or at `.tools/bin/xcodegen`:

```bash
Scripts/verify-xcode-project.sh
DEVELOPMENT_TEAM=YOUR_TEAM_ID Scripts/verify-xcode-project.sh
```

Without `DEVELOPMENT_TEAM`, the generated-project build disables code signing. Supply your team ID only through the environment or Xcode's ignored local project state; do not add it to `project.yml`.

## Acceptance Evidence

- **253 XCTest tests executed: 245 deterministic passed, 8 opt-in skipped, 0 failures** (`LyromorphCoreTests` 28/28, `LyromorphMusicBridgeTests` 15/15, `LyromorphAudioTests` 11/11, `LyromorphLyricsTests` 44/44, `LyromorphVisualsTests` 86/86, `LyromorphAppTests` 69 executed / 61 passed / 8 skipped).
- **Live opt-in run (`LYROMORPH_INTERACTIVE=1`) on macOS 27.4 / Apple M4 (10 cores, 16 GB RAM, 2560 × 1664 Retina notched display): 5/8 passed, 3/8 skipped, 0 failures.** Passed: ambient audio fallback, real hardware notch safe-area geometry (`top=37.5 pt`, `notchWidth=208 pt`), live LRCLIB lookup, live MapKit `MKLocalSearch` (`Kyoto`), and live GitHub releases endpoint handling. Skipped for missing host prerequisites: multi-display mirror (single display), Music playback state (Automation permission not granted), keyboard traversal (headless test host cannot activate key window).
- **Offscreen GPU & visual inspection:** All 7 Metal shaders (`EdgeGlow` notched + fallback, `AmbientCanvas`, `FluidAura`, `AuroraTerrain`, `VoxelSpectrum`, `RidgelineWaves`, `FisheyeBlur` sharp + 12-sample disc) rendered real pixels on Apple M4 GPU and were visually inspected; SwiftUI contact sheets rendered and inspected for landscape and portrait layouts (fixed `FluidAura` center pinch, `RidgelineWaves` band interpolation, `FisheyeBlur` golden-angle disc, `BranchesView` top label, `MailStyleView` singularization/header wrap, `NotesStyleView`/`NotificationsStyleView` header wrap).
- **Live launch & clean-copy packaging:** Clean-copy `Scripts/package-app.sh` passed codesign/`Info.plist`/DMG CRC32 checks; launching `build/Lyromorph.app` (`PID 48106`) measured `0.0–11.9%` one-core `%CPU`, `88,816–118,064 KiB` RSS (~`87–115 MB`), `8–13` threads, exited cleanly, and left zero crash reports.
- **Release gate:** Release build, hardened-runtime ad-hoc codesign, `Info.plist` lint, bundled `LICENSE.txt`/icon/Metal shader resources check, mocked notarization command-flow test, and DMG CRC32 verification all passed via `Scripts/verify-release.sh`.
- **UNVERIFIED (missing host prerequisites / credentials):** physical multi-display/portrait/reconnect testing, live Apple Music Favorite scripting & Automation prompt, VoiceOver audio audit, interactive keyboard window activation, live Apple TTML/LLM providers, active-playback delivered 60–120 FPS / energy / end-to-end latency profiling, real Developer ID notarization, and clean-account Gatekeeper acceptance.

The presentation matrix renders all 42 newer styles at 640 × 360 (landscape) and 360 × 640 (portrait) with ambient motion enabled and disabled, empty/instrumental fixtures, and max-scale narrow-viewport fixtures, plus all 46 themes on fast-word, missing-artwork, and backward-seek fixtures. It also verifies Metal shader compilation via `SharedMetalContext`, uniform struct strides (`AuroraTerrain` 80 B, `VoxelSpectrum` 208 B, `RidgelineWaves` 176 B, `FisheyeBlur` 48 B, `EdgeGlow` 128 B), bounded LRU caches, and distinct classic/new Constellation identities. Non-nil `ImageRenderer` output is not manual visual, VoiceOver, physical-display, or live MapKit acceptance.

Never report an environmental skip as a pass.

## Developer ID Signing

Set the identity to a valid **Developer ID Application** certificate. Use the exact identity string shown by `security find-identity -v`.

```bash
export SIGN_IDENTITY="Developer ID Application: YOUR NAME (TEAM_ID)"
Scripts/package-app.sh
```

Do not put private keys, passwords, Apple ID credentials, or notarization credentials in repository files.

## Notarization

Create a notarytool keychain profile once, following Apple’s current notarytool documentation. Then run:

```bash
export SIGN_IDENTITY="Developer ID Application: YOUR NAME (TEAM_ID)"
export NOTARYTOOL_PROFILE="your-notarytool-profile"
NOTARIZE=1 Scripts/package-app.sh
```

The script submits `build/Lyromorph.dmg`, waits for the result, staples and validates the ticket, assesses the DMG with `spctl -t open`, then mounts the stapled DMG read-only and assesses its `Lyromorph.app` with `spctl -t execute`. `Scripts/test-notarization-flow.sh` checks this command flow with mocked system tools and no credentials. A failed notarization must not be described as a successful release.

Alternative: use Xcode’s **Organizer → Distribute App → Developer ID** workflow, then staple and verify the exported DMG with the same checks.

### GitHub Actions Release Workflow

[`.github/workflows/release.yml`](.github/workflows/release.yml) automates tests, Developer ID signing (`--timestamp`), notarization, stapling, Gatekeeper verification, and SHA-256 checksum generation on `macos-15`.

Configure these six repository Actions secrets under **Settings → Secrets and variables → Actions**:

1. `DEVELOPER_ID_CERTIFICATE_P12_BASE64` — base64-encoded `.p12` export of your Developer ID Application certificate and private key
2. `DEVELOPER_ID_CERTIFICATE_PASSWORD` — password protecting the `.p12` file
3. `SIGN_IDENTITY` — exact identity string from `security find-identity -v -p codesigning`
4. `APPLE_ID` — Apple ID used for `notarytool`
5. `APPLE_APP_SPECIFIC_PASSWORD` — app-specific password for `notarytool`
6. `APPLE_TEAM_ID` — Apple Developer Team ID

- **Dry run:** trigger **Actions → Release → Run workflow** with `publish_release` unchecked (default `false`) to verify signing and notarization without creating a public release.
- **Publish:** push a version tag matching `v*` (e.g., `v1.0.0`), or run **Actions → Release → Run workflow** with `publish_release` checked, to upload `Lyromorph-<version>.dmg` and `Lyromorph-<version>.dmg.sha256` to a GitHub Release.

## Fresh-User Acceptance

On a clean macOS 15+ Apple Silicon user account:

1. Copy and open the notarized DMG.
2. Confirm Gatekeeper opens Lyromorph without bypass steps.
3. Complete Automation permission and verify current-track metadata/transport.
4. Deny System Audio Recording and verify ambient fallback; re-enable it and verify FFT reactivity.
5. Navigate every control with Tab and VoiceOver; verify labels, values, transport actions, sheets, and popovers.
6. Exercise all **46 themes**: four classic themes (including upgraded Constellation) plus **Word Layouts** (9), **Stretch & Impact** (5), **Camera & Lens** (7), **Layers & Depth** (7), **Paper & Print** (5), and **Interfaces & Scenes** (9). Cover all four universal backgrounds, fast vocals, long lines, missing artwork, empty/instrumental gaps, backward seeks, and normal/reduced motion.
7. Test per-display enablement, **Mirror Content** (adopting main display and preserving independent assignments), independent per-screen style/background assignments, **Non-lockscreen Visibility** in-session hide/restore, portrait orientation, monitor reconnect, and physical notched-display edge safe area.
8. Verify idle activation, paused clock-only mode, **Lock screen player** disabled behavior, 12-point dismissal, and **Keep Screen Awake** display-sleep assertion release on pause/stop/toggle-off/quit.
9. Run `Scripts/profile-styles.sh` during active playback across classic, native, Fisheye, Aurora, Voxel, and Ridgeline styles; record hardware, displays, ProMotion state, one-core `%CPU`, RSS, and thread counts.
10. Skip rapidly across tracks, toggle **Favorite**, test **Test Lyrics** isolation, check on-demand **Check for Updates…** / **License…**, and confirm no stale lyrics or retained MapKit cards.
11. Hide all windows and verify audio/Metal work stops and idle CPU remains low.
12. Quit and relaunch to confirm settings, display assignments, and cache restore correctly.

Record any unverified hardware-specific result in the release notes instead of claiming it passed.

## Rollback

- Keep the last known-good DMG and its release notes.
- Quit the newer build before replacing it with the previous one.
- Do not delete Keychain credentials during rollback.
- Clear `~/Library/Application Support/Lyromorph/Cache/` only if playback/cache behavior changed and the user accepts that reset.
- Re-run the fresh-user acceptance checks after rollback.

## Open Source and Distribution

Lyromorph is licensed under Apache-2.0. Use, reproduction, modification, redistribution, public deployment, sublicensing, and commercial use are permitted under the license conditions. Preserve the required copyright, license, NOTICE, and change-marking notices. Third-party services and content remain governed by their own terms. Open-source licensing does not replace code-signing, notarization, or platform distribution requirements.
