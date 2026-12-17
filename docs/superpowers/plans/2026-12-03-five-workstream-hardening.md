# Five-Workstream Hardening Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Complete accessibility, real integration, performance, release, and reliability hardening without adding unrelated visual features or weakening Lyromorph’s native architecture.

**Architecture:** Keep local SwiftPM modules and existing transport, window, audio, and cache boundaries. Put opt-in real-device checks in a clearly marked `InteractiveAcceptanceTests` suite, keep deterministic stress tests fast, and use local tooling only for Xcode project verification.

**Tech Stack:** Swift 6.1.2, SwiftUI, AppKit, ScriptingBridge, Core Audio, XCTest, SwiftPM, zsh, GitHub Actions.

**Spec:** The five workstreams approved by the user: accessibility acceptance, real integration, long-run performance, release hardening, and reliability.

## Global Constraints

- macOS 15+, Apple Silicon, strict Swift 6 concurrency, and zero allocations, locks, actor hops, or logging in the Core Audio IOProc.
- No Accessibility permission, new paid API, Music.app plug-in, virtual audio driver, SIP change, or third-party runtime dependency.
- Preserve legacy migration, all four visual themes, permission fallbacks, reduced motion, and current local `main` history.
- Do not claim VoiceOver, physical displays, live providers, or real notarization without direct evidence. Mark unperformed checks `UNVERIFIED`.
- No commits or pushes without separate approval. Keep `project.yml` signing-team override and planning docs out of unrelated changes.

## Review Focus

- Keyboard and scrub-to-transport behavior must reach the real `MusicScripting.seek` boundary once, only after editing ends.
- Live Music/LRCLIB checks must degrade honestly when Music, network, or a second display is unavailable.
- Stress tests must prove bounded MapKit mounts, no control-window duplication, and no retain-cycle leaks.
- XcodeGen output must compile on Apple Silicon without a machine-specific team override.
- Final evidence must distinguish deterministic tests, opt-in integration checks, and manual-only acceptance.

---

### Task 1: Accessibility and Transport Acceptance

**Files:**
- Create: `Tests/LyromorphAppTests/TransportIntegrationTests.swift`
- Create: `Tests/LyromorphAppTests/InteractiveAccessibilityTests.swift`
- Modify: `Tests/LyromorphAppTests/TestMusicScripting.swift`
- Modify: `App/ControlWindowController.swift`
- Modify: `App/MenuBarContentView.swift`

**Interfaces:**
- Consumes: `PlaybackScrubbing`, `completeScrubbing`, `AppModel.transportActions()`, `ControlWindowController`.
- Produces: `PermissionScripting.lastSeek` and `seekCalls` for real transport-boundary assertions; opt-in keyboard tests via `LYROMORPH_INTERACTIVE=1`.

- [ ] Add `testScrubCompletionReachesMusicScripting`: update scrubbing, call `completeScrubbing` with `model.transportActions().seek`, and assert one seek at 42 seconds with no duplicate call.
- [ ] Add opt-in `testControlWindowKeyboardTraversal`: present the real control window, send `NSEvent.keyDown(with: .tab, ...)` through `NSApp.sendEvent`, and assert keyboard focus advances without requiring Accessibility permission.
- [ ] Run `swift test --filter TransportIntegrationTests` and watch it fail because seek recording is absent. Run the opt-in keyboard test manually with `LYROMORPH_INTERACTIVE=1 swift test --filter InteractiveAccessibilityTests`.
- [ ] Add seek recording and only the minimal focus/presentation fixes demonstrated by the tests.
- [ ] Re-run focused and root tests; expect PASS.

### Task 2: Real Music, Lyrics, Audio, and Display Acceptance

**Files:**
- Create: `Tests/LyromorphAppTests/InteractiveAcceptanceTests.swift`
- Modify: `README.md` and `SUPPORT.md` with exact opt-in commands and limitations.

**Interfaces:**
- Consumes: `MusicScriptingClient`, `LRCLIBProvider`, `AudioAnalysisEngine`, `DisplayOrchestrator`.
- Produces: explicit `LYROMORPH_INTERACTIVE=1` checks that skip only with a stated environmental reason.

- [ ] Add real `testMusicPlaybackState`: require granted automation and a running Music.app; otherwise skip with the exact reason.
- [ ] Add `testLRCLIBLiveLookup`: query a real track and validate response shape or a graceful no-result path; never require a particular provider’s catalog coverage.
- [ ] Add `testAudioFallbackProducesAmbientSignalWhenCaptureUnavailable`: wait for fallback and verify it is marked, bounded, and non-audio PCM is not persisted.
- [ ] Add `testMirroredDisplayWhenMultipleScreensAvailable`: skip on a single-screen host; when available, assert one dedicated borderless window per screen.
- [ ] Run `LYROMORPH_INTERACTIVE=1 swift test --filter InteractiveAcceptanceTests` and record each pass or environmental skip.

### Task 3: Performance and Lifecycle Stress

**Files:**
- Create: `Tests/LyromorphAppTests/UIStressTests.swift`
- Modify: `Packages/LyromorphVisuals/Tests/LyromorphVisualsTests/VisualPipelineTests.swift`
- Modify: `Packages/LyromorphLyrics/Tests/LyromorphLyricsTests/TrackPipelineTests.swift`
- Create: `Scripts/profile-idle.sh`

**Interfaces:**
- Consumes: `ControlWindowController`, `MapMountBudget`, `RenderInvalidation`, `TrackPipeline`, and `ps` process sampling.
- Produces: bounded repeated lifecycle checks and an opt-in idle CPU/RSS sampling script.

- [ ] Add `testControlWindowCreateCloseDoesNotLeakOrDuplicate`: 25 create/show/close cycles followed by weak-model/controller assertions and no duplicate delegates.
- [ ] Add `testMapMountBudgetStaysBoundedUnderStress`: 1,000 mounts must leave only the newest two IDs.
- [ ] Add `testRenderInvalidationSkipsRepeatedIdenticalInputs`: 10,000 identical inputs must produce one invalidation.
- [ ] Add `testRapidTrackChangesOnlyLatestLyricsComplete`: 20 starts with delayed providers must complete only the latest track.
- [ ] Add `profile-idle.sh` to sample the newest Lyromorph PID’s CPU, RSS, and elapsed time six times at five-second intervals without killing the app or collecting personal data.
- [ ] Run focused stress tests and `zsh -n Scripts/profile-idle.sh`; expect deterministic PASS and no leaked objects.

### Task 4: Xcode and Release Hardening

**Files:**
- Modify: `project.yml`
- Modify: `.gitignore`
- Create: `Scripts/verify-xcode-project.sh`
- Modify: `README.md` and `RELEASE.md`

**Interfaces:**
- Consumes: `project.yml`, `xcodegen`, `xcodebuild`, and local signing configuration.
- Produces: a generated Xcode project verified in an ignored temporary directory, with no machine-specific `DEVELOPMENT_TEAM` override.

- [ ] Remove the shared `DEVELOPMENT_TEAM` override and document local-only team configuration for contributors.
- [ ] Add `.tools/` to `.gitignore` and a script that requires `xcodegen`, generates the project into a temporary directory, and runs `xcodebuild -scheme Lyromorph -configuration Release -destination 'platform=macOS,arch=arm64' build`.
- [ ] Run `zsh -n Scripts/verify-xcode-project.sh` and `Scripts/verify-xcode-project.sh`; fix only demonstrated generated-project defects. If `xcodegen` is unavailable, use an isolated local tool installation and record the exact version or mark `UNVERIFIED`.
- [ ] Re-run `Scripts/verify-release.sh` and record any remaining credential-gated notarization work separately.

### Task 5: Reliability and Final Acceptance

**Files:**
- Modify: `README.md` with final verified test count and acceptance limits.
- Modify: `SUPPORT.md` with manual acceptance commands and optional profiling instructions.

**Interfaces:**
- Consumes: all preceding test and verification surfaces.

- [ ] Run the full `Scripts/verify-release.sh` five times consecutively and record every result.
- [ ] Run `LYROMORPH_INTERACTIVE=1 swift test --filter InteractiveAccessibilityTests` and `LYROMORPH_INTERACTIVE=1 swift test --filter InteractiveAcceptanceTests`, recording skips separately from failures.
- [ ] Run `zsh -n Scripts/*.sh`, `plutil -lint App/Info.plist App/Lyromorph.entitlements`, and a fresh-clone gate.
- [ ] Dispatch a fresh read-only review of the complete diff. Fix Critical/Important findings with RED→GREEN regressions before asking for integration approval.
