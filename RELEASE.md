# Release Guide

## Local Verification

Run the full release gate before signing:

```bash
Scripts/verify-release.sh
```

This runs all package tests, root integration tests, Release build, DMG creation, a mocked notarization command-flow regression test, plist validation, codesign verification, icon/resource checks, hardened-runtime checks, and DMG checksum validation.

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

## Fresh-User Acceptance

On a clean macOS 15+ Apple Silicon user account:

1. Copy and open the notarized DMG.
2. Confirm Gatekeeper opens Lyromorph without bypass steps.
3. Complete Automation permission and verify current-track metadata/transport.
4. Deny System Audio Recording and verify ambient fallback; re-enable it and verify FFT reactivity.
5. Exercise all four themes, fast vocals, long lines, and instrumental gaps.
6. Test single, mirrored, and split displays, including monitor reconnect.
7. Verify idle activation, paused clock-only mode, 12-point dismissal, and display-sleep assertion release.
8. Skip rapidly across tracks and confirm no stale lyrics or retained MapKit cards.
9. Hide all windows and verify audio/Metal work stops and idle CPU remains low.
10. Quit and relaunch to confirm settings and cache restore correctly.

Record any unverified hardware-specific result in the release notes instead of claiming it passed.

## Rollback

- Keep the last known-good DMG and its release notes.
- Quit the newer build before replacing it with the previous one.
- Do not delete Keychain credentials during rollback.
- Clear `~/Library/Application Support/Lyromorph/Cache/` only if playback/cache behavior changed and the user accepts that reset.
- Re-run the fresh-user acceptance checks after rollback.

## Open Source and Distribution

Lyromorph is licensed under Apache-2.0. Use, reproduction, modification, redistribution, public deployment, sublicensing, and commercial use are permitted under the license conditions. Preserve the required copyright, license, NOTICE, and change-marking notices. Third-party services and content remain governed by their own terms. Open-source licensing does not replace code-signing, notarization, or platform distribution requirements.
