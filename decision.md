# Lyromorph Architecture Decisions

**Status:** Accepted  
**Date:** 2026-11-24  
**Platform floor:** macOS 15.0, Apple Silicon, Swift 6

Lyromorph is a native companion to Apple Music for persistent desk display and idle screensaver use. These decisions are locked for v1.

## ADR-001 — Pure Native macOS: Swift 6, SwiftUI, Metal, MapKit

**Decision.** Use SwiftUI for app and theme composition, Metal for edge glow and ambient canvas rendering, and MapKit for satellite landmark cards. Do not embed `WKWebView`, React, Electron, or a JavaScript visualizer runtime.

**Rationale.** Native rendering minimizes memory and battery use during long-running displays. PCM analysis reaches Metal without a JS bridge or its latency. MapKit supplies realistic 3D satellite maps without an API key.

**Tradeoffs.** Platform-specific code is not portable. Swift 6 isolation and real-time audio rules require discipline. Metal shaders need manual tuning across display sizes and refresh rates.

## ADR-002 — Non-Sandboxed Companion App, Not a Plugin or `.saver`

**Decision.** Distribute a direct, non-sandboxed menu-bar app. Use borderless `.screenSaver`-level `NSWindow` instances for idle activation. Do not modify SIP, install a virtual audio driver, inject into Music.app, or build a `.saver` bundle.

**Rationale.** Music.app has no public plug-in API. Screensaver bundles are heavily sandboxed and cannot reliably use Core Audio process taps or AppleEvents. A companion app supports both features with public system APIs and ordinary user consent.

**Tradeoffs.** Direct distribution requires separate signing/notarization and update infrastructure. Non-sandboxed access increases security responsibility. Lyromorph therefore requests only Apple Events and System Audio Recording capabilities and stores optional credentials in Keychain.

## ADR-003 — Local Playback Bridge, Not the Apple Music API

**Decision.** Observe `DistributedNotificationCenter` for `com.apple.Music.playerInfo`, query/control Music.app through `ScriptingBridge`, and interpolate playback position from a monotonic clock at display refresh rate.

**Rationale.** Apple Music REST API and MusicKit do not expose live local player position, local lyrics timing, or motion artwork. Local notifications and AppleEvents do. Interpolation avoids polling AppleEvents at 60–120 Hz.

**Tradeoffs.** ScriptingBridge is asynchronous and automation permission may be denied. Notifications can be coalesced or stale. A two-second drift check, immediate re-anchoring on transport/track changes, and an 80 ms snap threshold bound visible error. Lyromorph must never launch Music.app merely to inspect state.

## ADR-004 — Core Audio Process Tap with Ambient Fallback

**Decision.** Tap only Music.app using `AudioHardwareCreateProcessTap`, a stereo `CATapDescription` with `.unmuted` mute behavior, and a private aggregate device. Copy PCM into a preallocated lock-free SPSC ring; perform Hann-windowed `vDSP` FFT on a background DSP timer.

**Rationale.** Process taps isolate Music.app without virtual drivers or system-wide mixing. The real-time callback remains allocation-free, lock-free, and actor-free. Analysis stays off the UI thread.

**Tradeoffs.** Process-object discovery and aggregate-device lifecycle are stateful. System Audio Recording permission can be denied and Music.app can restart. Re-attach on process changes; if capture is unavailable or silent, emit an explicitly marked synthetic breathing signal. Never block playback or repeatedly nag for permission.

## ADR-005 — Hybrid, Pluggable Lyrics and Semantic Enrichment

**Decision.** Define stable `LyricsProvider` and `EnrichmentProvider` protocols. The zero-key default is LRCLIB plus enhanced-LRC parsing or syllable-weighted interpolation, local `NaturalLanguage`/keyword enrichment, and atomic disk caching. Optional personal Apple TTML and OpenAI-compatible/Ollama enrichment providers may be enabled without changing renderers.

**Rationale.** Default use must work without paid APIs and remain offline after the first successful play. Protocol priority chains support higher-quality personal or generated data when available. Cache identity is deterministic and independent of provider choice.

**Tradeoffs.** LRCLIB coverage and timing vary; interpolation is an estimate, not true word alignment. Personal Apple tokens can expire and are never bundled. LLM output is schema-validated and cached at most once per track/version; failure falls back to local rules. Optional network enrichment is disabled by default and sends only user-selected track/lyric data.

## ADR-006 — XcodeGen App Target and Local SwiftPM Modules

**Decision.** Generate the app project from `project.yml`. Keep shared contracts, playback, audio, lyrics, and visuals in local packages under `Packages/`.

**Rationale.** XcodeGen makes entitlements, usage descriptions, Swift settings, and Metal compilation reproducible. SwiftPM modules enforce dependency direction and provide fast isolated tests.

**Tradeoffs.** Contributors need XcodeGen for project regeneration. Some app-only capabilities still require Xcode target configuration. Generated `.xcodeproj` output is disposable; `project.yml` and package sources are canonical. A root SwiftPM executable manifest provides an equivalent typecheck/build path when XcodeGen is unavailable. Package shader sources are copied as resources and compiled by `MTLDevice` at runtime, so package tests do not require Xcode’s separately downloaded Metal Toolchain.

## ADR-007 — Backdrop Fallback and Screensaver Activation Policy

**Decision.** Minimal/Canvas mode offers an animated blurred-artwork Metal backdrop and a pure-black OLED mode. Do not depend on private Apple motion artwork. Start idle screensaver mode only when Music.app is playing by default; an explicit setting permits clock-only ambient mode while paused.

**Rationale.** The two public-data backdrops cover aesthetic and low-distraction preferences without private APIs. Playback-gated activation avoids surprising a user who stopped music. Display-sleep prevention applies only while the screensaver is visible and music is playing.

**Tradeoffs.** Static artwork cannot reproduce Apple’s motion canvases. Idle detection is session-wide, not per display. Any input beyond a 12 pt mouse deadzone or a keypress dismisses the overlay; pause releases its display-sleep assertion.

## ADR-008 — Apache-2.0 Open-Source Licensing

**Decision.** License Lyromorph under Apache License 2.0 with Atrey Vashishth’s copyright and a project `NOTICE`. Contributions use the same license without a separate copyright assignment or commercialization grant.

**Rationale.** Apache-2.0 permits use, modification, redistribution, public deployment, sublicensing, and commercial use under consistent conditions and includes an explicit patent grant. It supports a genuine open-source project rather than the earlier source-available proposal.

**Tradeoffs.** The project does not retain exclusive commercial or redistribution rights. Contributors and users must preserve required copyright, license, NOTICE, and change-marking notices. Third-party frameworks, services, lyrics, artwork, and landmarks remain governed by their own terms.

## Goals

- Accurate, low-jitter Apple Music companion visuals at 60–120 Hz.
- Near-zero hidden/idle CPU use and no avoidable fan spin.
- Zero-key, offline-after-first-play lyrics and enrichment.
- Graceful degradation when permissions, networking, lyrics, or audio capture are unavailable.
- Optional Apple TTML and LLM enrichment through stable provider seams.

## Non-Goals

- Replacing Music.app or managing the user’s library.
- Spotify, YouTube Music, or other services in v1.
- Reproducing private Apple motion artwork.
- Guaranteed true word timings for line-only lyrics.
- Running as a system screensaver plug-in.

## Anti-Goals

- Requiring paid APIs, SIP changes, Accessibility permission, or virtual audio drivers.
- High idle CPU/GPU use, fan spin, or AppleEvent polling at frame rate.
- Lyric drift beyond the documented re-anchor policy.
- Persisting credentials in UserDefaults, source files, logs, or track cache JSON.
- Sending lyrics to an LLM unless the user explicitly enables and configures that provider.
