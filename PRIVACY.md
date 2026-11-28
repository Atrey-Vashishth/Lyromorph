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

Landmark cards use public landmark names and coordinates, not your device location. MapKit and Apple may process requests for satellite imagery under Apple’s own terms.

## Keychain and Settings

- Keychain stores optional `media-user-token`, LLM API key, and LLM base URL.
- UserDefaults stores visual, display, shortcut, provider-enable, and motion preferences, never credentials.
- Credentials are never written to source, logs, `AppSettings`, or cache JSON.

## Network and Data Sharing

No personal music library is uploaded. Network requests are limited to LRCLIB, optional Apple TTML, optional user-configured LLM endpoints, and MapKit imagery. Third-party services have independent privacy practices.
