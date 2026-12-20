# Visual and Control Gap Closure Roadmap

**Spec:** `docs/superpowers/specs/2026-12-17-visual-control-gap-closure-design.md`

The approved project is split into five executable subsystem plans. Each produces working, testable software and leaves the app buildable. Detailed plans are written in dependency order so later plans use real interfaces rather than speculative duplicates.

| Order | Subsystem | Plan state | Deliverable |
|---|---|---|---|
| 1 | Player and control foundation | `2026-12-17-player-control-foundation.md` — ready for execution review | Real player, Favorite, preview, typography/colors, settings, wake/screensaver, updates/license |
| 2 | Displays, backgrounds, and edge | Write after Plan 1 integration | Persistent per-screen assignments, mirror/independent behavior, universal backgrounds, safe areas, notch fallback, speed/visibility controls |
| 3 | Native styles and layouts | Write after Plan 2 integration | Reticle, Native Design variants, Strip, Branches, Halo, Ambient Lock Screen, Constellation improvements, contextual location cards |
| 4 | Metal presentations | Write after Plans 1–2 integration; may use Plan 3 catalog conventions | 32-band spectrum, shared Metal surface, fisheye blur/springs, Aurora Visual, Voxel Codestyle, Ridgeline Codestyle Visual |
| 5 | Performance and acceptance | Write after Plans 1–4 integration | Repeatable metrics/profiling, full release verification, visual/hardware evidence matrix, documentation/audit status updates |

Plans 3 and 4 may execute concurrently after their dependencies are stable, but each must pass its own package tests before integration. No plan permits placeholder user-facing controls or unverified performance/visual claims. Commit boundaries require separate user approval.
