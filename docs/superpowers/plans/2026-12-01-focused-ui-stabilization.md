# Focused UI Stabilization Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Restore a reliable control window and deliver compact, accessible playback controls without redesigning Lyromorph’s visual themes.

**Architecture:** Use a small `ControlWindowController` for deterministic `NSWindow` presentation, keep `MenuBarExtra` and `Settings` scenes, and reuse `TransportActions` for every playback operation. Add labels and hit-area changes inside existing SwiftUI components without adding dependencies.

**Tech Stack:** Swift 6.1.2, SwiftUI, AppKit, XCTest, SwiftPM.

**Spec:** `docs/superpowers/specs/2026-12-01-focused-ui-stabilization-design.md`

## Global Constraints

- macOS 15+, Apple Silicon, strict Swift 6 concurrency, and local module boundaries.
- No Accessibility permission, new dependency, Music.app plug-in, virtual audio driver, SIP change, or paid API.
- Preserve all four themes, reduced motion, legacy migration, transport behavior, and standard keyboard focus.
- No commits, pushes, merges, or releases without separate approval.

## Review Focus

- First launch creates one standard control window; repeated presentation does not duplicate it.
- Scrubbing emits a seek only after editing ends, not on every playback tick or drag update.
- All playback and edge-glow controls have meaningful VoiceOver names and values.
- Reduced motion, hidden-window behavior, and legacy migration remain unchanged.

---

### Task 1: Deterministic Control Window

**Files:**
- Create: `App/ControlWindowController.swift`
- Create: `Tests/LyromorphAppTests/ControlWindowTests.swift`
- Modify: `App/AppModel.swift`
- Modify: `App/LyromorphApp.swift`

**Interfaces:**
- Consumes: existing `AppModel` and `MenuBarContentView`.
- Produces: `ControlWindowController.show()` as an idempotent `@MainActor` presentation method and `AppModel.controlWindow` as its owner.

- [ ] Write `testControlWindowPresentsOnceAndReopensAfterClose`: call `show()` twice and assert one visible standard window, close it, call `show()` again, and assert a usable visible window. Check minimum size and no duplicate.
- [ ] Run `swift test --filter ControlWindowTests`; expect failure because no controller exists.
- [ ] Implement `ControlWindowController` with `NSWindow` + `NSHostingController`, standard titled/closable/resizable style, and `makeKeyAndOrderFront` plus app activation. Clear window state on close.
- [ ] Add lazy `AppModel.controlWindow` ownership, call `show()` once in `start()`, and remove the implicit `WindowGroup` while retaining `MenuBarExtra` and `Settings`.
- [ ] Run the focused test and `swift test`; expect PASS.

### Task 2: Playback and Accessibility Uplift

**Files:**
- Modify: `App/MenuBarContentView.swift`
- Modify: `Packages/LyromorphVisuals/Sources/LyromorphVisuals/TransportActions.swift`
- Modify: `Packages/LyromorphVisuals/Sources/LyromorphVisuals/MinimalCanvasThemeView.swift:235-240`
- Modify: `Packages/LyromorphVisuals/Sources/LyromorphVisuals/EdgeGlowSettingsPopover.swift`
- Test: `Packages/LyromorphVisuals/Tests/LyromorphVisualsTests/VisualPipelineTests.swift`

**Interfaces:**
- Consumes: `TransportActions`, `PlaybackSnapshot`, `EdgeGlowConfig`.
- Produces: `formatPlaybackTime(_:) -> String` and `PlaybackScrubbing.update(_:)` / `finish()`, shared by menu and Minimal/Canvas; menu scrubbing seeks only on edit completion.

- [ ] Add tests for `formatPlaybackTime`: zero, sub-minute, minute overflow, negative input, and non-finite input. Add `testScrubbingSeeksOnlyAfterEditingEnds`: `update` stores a position, `finish` returns it once, and a second `finish` returns nil. Run visuals tests and expect failure because the helpers are absent.
- [ ] Implement the shared formatter and `PlaybackScrubbing`, then use them in `MenuBarContentView` and `MinimalCanvasThemeView`.
- [ ] Add Now Playing, Display, and Support sections; elapsed/total labels; edit-complete scrubbing; and Previous/Play or Pause/Next buttons with minimum 44×44 pt targets. Reuse `model.transportActions()`.
- [ ] Increase the shared transport button style to 44×44 pt. Name the edge-glow toggle, sliders, animation picker, and individual color pickers with accessibility labels and values.
- [ ] Run visuals and root tests; expect PASS.

### Task 3: Visual and Release Verification

**Files:**
- No planned production edits beyond Tasks 1–2.

**Interfaces:**
- Consumes: the implemented control window and accessible controls.

- [ ] Run `Scripts/verify-release.sh`; expect all tests, Release build, signing, resources, and DMG checks to pass.
- [ ] Launch `build/Lyromorph.app`, verify a standard control window appears, and capture only that window if the host permits. Inspect playback hierarchy and 44 pt targets.
- [ ] Check VoiceOver labels and keyboard-only navigation if available without enabling new Accessibility permission; otherwise mark them `UNVERIFIED`.
- [ ] Request a fresh read-only review of the complete diff. Fix Critical/Important findings with regression tests before asking for integration approval.
