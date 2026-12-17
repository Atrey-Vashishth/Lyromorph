# Pre-publication Remediation Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Resolve every actionable blocker, warning, nit, and code-addressable unverified item from the final security/publication audit without weakening legacy migration or real-time audio constraints.

**Architecture:** Preserve the existing local SwiftPM module boundaries. Make upstream playback state authoritative, keep cached high-priority lyrics during enrichment-only upgrades, isolate tests from host state, and use existing Apple APIs for permissions, network privacy, audio bounds, and packaging.

**Tech Stack:** Swift 6.1.2, SwiftPM, XCTest, AppKit, ScriptingBridge, Core Audio, URLSession, zsh, GitHub Actions.

**Spec:** The seven-area pre-publication audit in the user request and its BLOCKER/WARNING/NIT findings. Public `main` is `f499772`; local source baseline is `ba8d57d` plus that README-only delta.

## Global Constraints

- macOS 15.0+, Apple Silicon, Swift 6 strict concurrency, and zero allocations, locks, actor hops, or logging in the Core Audio IOProc.
- Keep dependencies local; no paid API requirement, Accessibility permission, SIP change, virtual driver, or Music.app plug-in.
- Preserve legacy `com.lumina.music` settings/onboarding, `Lumina/Cache`, and `com.lumina.music.secrets` migration behavior.
- No source-available restrictions: the project remains Apache-2.0.
- No commit, rebase, push, release, or publication without separate explicit approval at that step.
- Do not claim physical hardware, live-provider, XcodeGen, or real notarization coverage without direct evidence.

## Review Focus

- Cached Apple TTML plus successful LLM enrichment must never downgrade lyrics; pin with `testEnrichmentUpgradePreservesHigherPriorityCachedLyrics` in Task 1.
- Forged distributed notifications must not control metadata or create request storms; pin with `testCoordinatorUsesScriptedTrackInsteadOfForgedMetadata` in Task 2.
- Tests must not read real legacy defaults or share migration markers; pin with isolated roots/suites in Task 3.
- Unequal planar audio buffers and zero-channel interleaved input must not overrun or divide by zero; pin with `testAudioFrameCountsRejectInvalidMetadata` in Task 5.
- Fresh clones must document and verify the real build path; run `Scripts/verify-release.sh` in Task 6.

---

### Task 1: Preserve High-Priority Lyrics During Enrichment Upgrades

**Files:**
- Modify: `Packages/LyromorphLyrics/Sources/LyromorphLyrics/TrackPipeline.swift:96-116`
- Test: `Packages/LyromorphLyrics/Tests/LyromorphLyricsTests/TrackPipelineTests.swift`

**Interfaces:**
- Consumes: `needsLyricsUpgrade(_:)`, `needsEnrichmentUpgrade(_:)`, `LyricsCoordinator`, `EnrichmentProvider`.
- Produces: cached lyrics remain unchanged when only enrichment needs upgrading; the lower-priority lyrics provider is not called.

- [ ] Add `testEnrichmentUpgradePreservesHigherPriorityCachedLyrics`: seed Apple TTML lyrics with local enrichment, return LRCLIB lyrics from a counting stub, return `providerID == "llm"` from a stub enrichment provider, and assert cached lyrics remain Apple TTML, enrichment becomes LLM, and LRCLIB calls are zero.
- [ ] Run `swift test --package-path Packages/LyromorphLyrics --filter TrackPipelineTests/testEnrichmentUpgradePreservesHigherPriorityCachedLyrics`; expect cached provider `fixture` instead of `apple-ttml`.
- [ ] In `start(for:)`, reuse `cached.lyrics` when no lyric upgrade is required; fetch only when no cache exists or lyrics need upgrading. Keep cancellation and failed-provider behavior intact.
- [ ] Run the focused test and full `swift test --package-path Packages/LyromorphLyrics`; expect PASS.

### Task 2: Make Music Notifications Untrusted Hints

**Files:**
- Modify: `Packages/LyromorphMusicBridge/Sources/LyromorphMusicBridge/MusicPlaybackCoordinator.swift`
- Test: `Packages/LyromorphMusicBridge/Tests/LyromorphMusicBridgeTests/PlaybackSyncEngineTests.swift`

**Interfaces:**
- Consumes: `MusicNotificationObserver.events`, `PlaybackSyncEngine.refresh()`.
- Produces: notification metadata never directly reanchors playback; refreshes coalesce behind a 150 ms quiet window.

- [ ] Add `testCoordinatorUsesScriptedTrackInsteadOfForgedMetadata` using an isolated `DistributedNotificationCenter`, two forged track IDs, and a scripted authoritative track. Record snapshots for 350 ms, assert no forged track ID appears, and assert one refresh occurs.
- [ ] Run `swift test --package-path Packages/LyromorphMusicBridge --filter PlaybackNotificationTests/testCoordinatorUsesScriptedTrackInsteadOfForgedMetadata`; expect forged metadata to win before the fix.
- [ ] Replace direct event reanchoring with a cancellable delayed `engine.refresh()`. Cancel pending work in `stop()`. Keep notification parsing for wake-up filtering only.
- [ ] Run the focused test and full `swift test --package-path Packages/LyromorphMusicBridge`; expect PASS.

### Task 3: Isolate Legacy State and Clear Cache Remnants

**Files:**
- Modify: `App/AppModel.swift:68-93,100-115,202-209`
- Modify: `Packages/LyromorphLyrics/Sources/LyromorphLyrics/TrackCacheStore.swift`
- Modify: `Packages/LyromorphLyrics/Tests/LyromorphLyricsTests/TrackCacheStoreTests.swift`
- Modify: `Tests/LyromorphAppTests/AppSettingsTests.swift`
- Modify: `Tests/LyromorphAppTests/DisplayOrchestratorTests.swift`
- Modify: `Tests/LyromorphAppTests/PipelineObserverTests.swift`

**Interfaces:**
- Consumes: existing injected `defaults`, `cacheDirectory`, `legacyDirectory`.
- Produces: `AppModel.init(defaults:legacyDefaults:musicCoordinator:cacheDirectory:)` with default legacy suite `com.lumina.music`; isolated test suites everywhere; cache `clear()` removes `.json` and `.tmp`.

- [ ] Add tests for current-settings precedence, legacy onboarding, isolated cache markers, `.tmp` removal on initialization, and `.tmp` removal on `clear()`. Add `testStartupSkipsScriptingRefreshUntilAutomationAllowed`: initial refresh count is zero, then one after explicit grant.
- [ ] Run the new tests; expect compile failures for the new initializer or incorrect current behavior.
- [ ] Add `legacyDefaults` injection, use it for settings/onboarding, pass isolated suites in every app test, and use per-test `root/Lyromorph/Cache` plus `root/Lumina/Cache`. Gate initial scripting refresh on `.granted`; refresh after explicit permission succeeds.
- [ ] Remove generated `.tmp` files during store initialization and `clear()` without deleting unrelated files.
- [ ] Run `swift test --package-path Packages/LyromorphLyrics` and `swift test`; expect PASS.

### Task 4: Surface Playback Transport Failures

**Files:**
- Modify: `Packages/LyromorphMusicBridge/Sources/LyromorphMusicBridge/PlaybackSyncEngine.swift:147-165`
- Modify: `App/AppModel.swift:181-199`
- Test: `Packages/LyromorphMusicBridge/Tests/LyromorphMusicBridgeTests/PlaybackSyncEngineTests.swift`

**Interfaces:**
- Consumes: throwing `MusicScripting` transport methods.
- Produces: `playPause()`, `nextTrack()`, `previousTrack()` as `async throws`; `AppModel.connectionTestStatus` receives sanitized transport failure text.

- [ ] Add `testTransportErrorsPropagate` for all three transport operations using a throwing scripting stub.
- [ ] Run `swift test --package-path Packages/LyromorphMusicBridge --filter PlaybackSyncEngineTests/testTransportErrorsPropagate`; expect no thrown error before the fix.
- [ ] Change the three engine methods to `async throws` and remove empty catches. Replace AppModel `try?` transport calls with `do/catch` that updates `connectionTestStatus` without logging credentials or library data.
- [ ] Run package and root tests; expect PASS.

### Task 5: Harden Preview, Audio, and Provider Cache Boundaries

**Files:**
- Modify: `Packages/LyromorphVisuals/Sources/LyromorphVisuals/PreviewFixtures.swift`
- Delete: `Packages/LyromorphVisuals/Tests/LyromorphVisualsTests/PreviewFixtureTests.swift`
- Modify: `Packages/LyromorphAudio/Sources/LyromorphAudio/MusicProcessTap.swift:115-133`
- Test: `Packages/LyromorphAudio/Tests/LyromorphAudioTests/AudioAnalyzerTests.swift`
- Modify: `Packages/LyromorphLyrics/Sources/LyromorphLyrics/LRCLIBProvider.swift`
- Modify: `Packages/LyromorphLyrics/Sources/LyromorphLyrics/AppleTTMLProvider.swift`

**Interfaces:**
- Consumes: SwiftUI previews, Core Audio `AudioBufferList`, URLSession configurations.
- Produces: preview fixtures only under `#if DEBUG`; bounded audio frame-count helpers; ephemeral default provider sessions with no persistent shared URL cache.

- [ ] Add `testAudioFrameCountsRejectInvalidMetadata`: zero interleaved channels returns zero, and planar frames use the smaller left/right byte count. Run it and watch the current zero-channel/minimum-length behavior fail.
- [ ] Add pure internal frame-count helpers and use them in the IOProc. Keep the callback allocation-free, lock-free, and actor-free.
- [ ] Wrap preview fixtures in `#if DEBUG` and delete the vacuous `PreviewFixtureTests`; retain existing real timeline/theme tests.
- [ ] Default LRCLIB and Apple TTML sessions to `URLSession(configuration: .ephemeral)`. Keep explicit session injection for tests and timeouts unchanged.
- [ ] Run audio, visuals, and lyrics package tests; expect PASS.

### Task 6: Documentation, CI, and Release Hygiene

**Files:**
- Modify: `README.md`
- Modify: `.github/workflows/ci.yml`
- Modify: `.gitignore`
- Modify: `Packages/LyromorphLyrics/Sources/LyromorphLyrics/LRCParser.swift:102`
- Modify: `Scripts/package-app.sh:61`

**Interfaces:**
- Consumes: actual test results and Apple packaging tools.
- Produces: reproducible build instructions, honest AI/testing disclosure, immutable CI action, and non-deprecated DMG creation.

- [ ] Replace the clone placeholder with `https://github.com/Atrey-Vashishth/Lyromorph`, document Xcode 16.4+/Swift 6.1.2, restore `Existing Lumina…`, and disclose AI generation plus actual automated and unverified human testing coverage.
- [ ] Pin `actions/checkout` to reviewed commit `11d5960a326750d5838078e36cf38b85af677262`; assert Swift 6.1.2 and Xcode 16.4 in CI.
- [ ] Add `.idea/` and `.vscode/` to `.gitignore`; remove the LRC trailing space.
- [ ] Check `diskutil image create from --help`, replace deprecated `hdiutil create -volname -format` with the supported equivalent, and preserve DMG contents/checksum verification.
- [ ] Run `zsh -n Scripts/*.sh`, `plutil -lint App/Info.plist App/Lyromorph.entitlements`, and the full `Scripts/verify-release.sh`; expect all tests and packaging checks to pass.
- [ ] Run a fresh local clone verification and a fresh read-only review. Ask separately before any commit, pull/rebase, or push.
