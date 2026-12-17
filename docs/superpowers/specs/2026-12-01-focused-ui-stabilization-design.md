# Focused UI Stabilization Design

**Status:** Proposed  
**Date:** 2026-12-01  
**Direction:** Option A — focused stabilization

## Intent

Repair Lyromorph’s launch and accessibility defects, then make the existing control surface useful for everyday playback without turning it into a larger studio application.

## Goals

- Guarantee that a standard control window appears on launch and can be reopened without duplication.
- Add previous, play/pause, next, elapsed-time, duration, and scrubbing controls to `MenuBarContentView`.
- Give edge-glow toggles, sliders, animation picker, and color pickers explicit VoiceOver names and values.
- Increase transport hit areas from 36 pt to at least 44 pt while preserving the current visual hierarchy.
- Keep all four visual themes, OLED styling, native SwiftUI controls, and reduced-motion behavior.
- Add regression coverage for launch presentation and existing behavior before changing it.

## Non-Goals and Anti-Goals

- No expanded “Lyromorph Studio,” theme gallery, new design token system, external fonts, or new dependencies.
- No Accessibility permission, Music.app plug-in, virtual audio driver, SIP change, or paid API.
- No redesign of Constellation, Kinetic Typography, Messages + Map, or Minimal / Canvas themes.
- No speculative visual polish that hides keyboard focus or weakens existing permission fallbacks.

## Constraints

- macOS 15+, Apple Silicon, strict Swift 6 concurrency, and existing local module boundaries.
- Do not request Accessibility permission. VoiceOver verification is manual and must be labeled unverified if not performed.
- Preserve current settings, legacy migration, transport behavior, and standard SwiftUI focus behavior.
- Keep the menu-bar workflow and existing dedicated visualizer windows separate from the standard control window.

## Approaches Considered

### A — Focused stabilization (selected)

Use the current native layout. Add a deterministic control-window presentation path, a compact playback row with progress and 44 pt transport buttons, and explicit accessibility labels. This delivers the selected mockup’s value with limited code and regression risk.

### B — Expanded control center

Rebuild the control window around large artwork and a visible theme gallery. This offers richer visuals but adds layout, state, and testing complexity without being necessary for the selected goal.

### C — Bugfix only

Repair launch and accessibility defects without playback or hierarchy improvements. This is smaller but does not deliver the requested uplift.

## Implementation Direction

1. **Launch presentation**
   - Replace the unreliable implicit `WindowGroup` presentation with a small `ControlWindowController` using `NSWindow` and `NSHostingController`.
   - Use a standard titled, closable, resizable window with sensible minimum dimensions.
   - Show it once from `AppModel.start()`, center on first presentation, and make subsequent presentation idempotent.
   - Keep `MenuBarExtra` and `Settings` scenes. Do not create a second `WindowGroup` for the same content.

2. **Playback controls**
   - In `MenuBarContentView`, keep current track title/artist and add elapsed/total time plus a slider backed by `transport.seek`.
   - Add Previous, Play/Pause, and Next text buttons with minimum 44×44 pt hit areas. Text labels remain visible and double as accessibility names.
   - Reuse `TransportActions`; do not add another transport path or alter playback state directly in the view.

3. **Accessibility and hierarchy**
   - Give the edge-glow enable toggle an explicit label, sliders names and values, the animation picker a name, and color pickers individual names.
   - Group existing controls under Now Playing, Display, and Support headings without changing their meaning.
   - Preserve visible keyboard focus, existing reduced-motion handling, and native pressed states.

4. **Verification**
   - Add `ControlWindowTests` proving first presentation creates an onscreen standard window and repeated presentation does not duplicate it.
   - Run all existing tests and `Scripts/verify-release.sh`.
   - Manually inspect launch, scrubbing, 44 pt targets, and VoiceOver labels if the host permits. Mark unperformed checks unverified.

## Expected File Scope

- Create `App/ControlWindowController.swift` and `Tests/LyromorphAppTests/ControlWindowTests.swift`.
- Modify `App/LyromorphApp.swift`, `App/AppModel.swift`, `App/MenuBarContentView.swift`, `Packages/LyromorphVisuals/Sources/LyromorphVisuals/MinimalCanvasThemeView.swift`, and `Packages/LyromorphVisuals/Sources/LyromorphVisuals/EdgeGlowSettingsPopover.swift`.

## Remaining Builder Choices

- Use an internal presentation helper only if it makes idempotent testing cleaner without changing the public behavior.
- Choose exact section spacing within the existing 4/8 pt rhythm; no new color or typography system.
