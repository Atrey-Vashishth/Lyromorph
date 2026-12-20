# Privacy Policy

Lyromorph is designed to run locally. It has no analytics, advertising SDK, account system, telemetry upload, or user-tracking service.

## Apple Music and Audio

- `DistributedNotificationCenter` and `ScriptingBridge` read Apple Music playback state, metadata, position, and artwork.
- AppleEvents transport commands are sent only when you use playback controls or enable a feature that needs them.
- The Core Audio process tap analyzes Music.app audio in memory to drive visuals. Lyromorph does not record, save, export, or upload PCM audio.
- Denying System Audio Recording permission enables a synthetic ambient glow instead.

## Lyrics and Track Metadata

By default, Lyromorph sends track title, artist, album, and rounded duration to **LRCLIB** (`https://lrclib.net`) to fetch lyrics. LRCLIB’s own terms and privacy policy apply. Lyrics, enrichment cues, and artwork-derived colors are cached locally at:

```text
~/Library/Application Support/Lyromorph/Cache/
```

Cached entries contain lyrics and enrichment data, not PCM audio or credentials. Use **Advanced → Clear Track Cache** to remove them.

## Optional Apple TTML

Personal `media-user-token` values are optional and stored only in macOS Keychain. When enabled, Lyromorph sends that token and track identifiers to the configured Apple endpoint to request TTML lyrics. Expired-token handling falls back to LRCLIB.

## Optional LLM Enrichment

LLM enrichment is disabled by default. If you enable it, Lyromorph sends track title, artist, and indexed lyric lines to your configured OpenAI-compatible or local Ollama endpoint. The base URL and optional API key are stored in Keychain. Successful enrichment is cached locally. Offline, invalid, or unconfigured requests fall back to local rules.

Do not enable this provider for lyrics or metadata you do not want sent to that endpoint.

## MapKit

Landmark cards use public landmark names and coordinates, not your device location. Optional **Contextual location cards** search is disabled by default; when enabled, Lyromorph sends only the single detected place name (never full lyric lines or track metadata) to MapKit `MKLocalSearch`. MapKit and Apple may process requests for imagery and place lookup under Apple’s own terms.

## Keychain and Settings

- Keychain stores optional `media-user-token`, LLM API key, and LLM base URL.
- UserDefaults stores visual, display, shortcut, provider-enable, and motion preferences, never credentials.
- Credentials are never written to source, logs, `AppSettings`, or cache JSON.

## Manual Update Checks

**Check for Updates…** runs only on demand when you explicitly invoke it; Lyromorph performs no background update checks, automatic downloads, or automatic installation. When invoked, Lyromorph sends an unauthenticated HTTPS `GET` request with no credentials or analytics payload to `https://api.github.com/repos/Atrey-Vashishth/Lyromorph/releases/latest` to compare the latest release tag against the installed version. GitHub receives standard HTTP request metadata, including your IP address and User-Agent, under GitHub’s own privacy policy.

## Network and Data Sharing

No personal music library is uploaded. Network requests are limited to LRCLIB, optional Apple TTML, optional user-configured LLM endpoints, MapKit imagery and optional place lookup, and on-demand GitHub release checks. Third-party services have independent privacy practices.
