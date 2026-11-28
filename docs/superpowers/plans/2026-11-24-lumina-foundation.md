# Lumina Foundation and Companion Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [x]`) syntax for tracking.

**Goal:** Build and verify the complete native Lumina Apple Music companion specified by the accepted ADRs.

**Architecture:** A generated non-sandboxed macOS app consumes five local SwiftPM modules. Core owns stable Sendable contracts; platform services feed immutable frame states to independent SwiftUI/Metal themes.

**Tech Stack:** Swift 6, SwiftUI, ScriptingBridge, DistributedNotificationCenter, Core Audio, Accelerate, Metal, MapKit, NaturalLanguage, CryptoKit, Security, XCTest, XcodeGen.

**Spec:** `decision.md` and `architecture.md`

## Global Constraints

- macOS 15.0+, Apple Silicon, strict Swift 6 concurrency.
- No Music.app launch during passive discovery; no Accessibility/SIP/virtual-driver requirement.
- Real-time IOProc performs no allocation, locks, actor hops, or logging.
- Default providers are zero-key; hybrid network providers are opt-in and credentials live only in Keychain.
- Do not run git mutations; this directory is not a git repository.
- Hidden windows suspend capture/DSP and Metal drawing.

## Review Focus

- Malformed/stale Music notifications: preserve a valid stopped state and never force-launch Music; bridge tests cover missing fields and track reset.
- Invalid timing or overlapping LRC tags: parser produces monotonic bounded words or rejects malformed input; lyrics tests cover malformed tags.
- Audio overruns and silent permission denial: ring drops oldest data and fallback stays smooth; audio tests cover wraparound and fallback snapshots.
- Rapid track skipping: cancellation prevents stale lyrics and at most two Map views remain mounted; pipeline tests cover stale-task suppression.
- Unsafe LLM endpoints/output: validate URL, JSON schema, indices, coordinates, then fall back locally; hybrid tests cover invalid responses.

---

### Task 1: Contracts and Generated Scaffold

**Files:** `project.yml`, `App/`, `Packages/*/Package.swift`, `Packages/LuminaCore/Sources/**`, `Packages/LuminaCore/Tests/**`

- [x] Write failing Codable round-trip and timing/clamping invariant tests; run `swift test` in `Packages/LuminaCore`.
- [x] Implement exact contracts from `architecture.md`, settings defaults, and package manifests; rerun tests.
- [x] Add app target stubs, Info.plist usage descriptions, Apple Events entitlement, and module dependency wiring.
- [x] Run `xcodegen generate` when installed and `swift build` for every package.

### Task 2: Playback Bridge

**Files:** `Packages/LuminaMusicBridge/Sources/**`, `Packages/LuminaMusicBridge/Tests/**`

- [x] Write failing mock-clock tests for playing interpolation, pause freeze, 80 ms drift boundaries, track reset, and transport re-anchoring.
- [x] Implement notification parsing, serial ScriptingBridge actor, artwork LRU, permission mapping, and sync engine.
- [x] Run `swift test`; verify no synchronous ScriptingBridge call occurs on the main actor.

### Task 3: Audio Capture and Analysis

**Files:** `Packages/LuminaAudio/Sources/**`, `Packages/LuminaAudio/Tests/**`

- [x] Write failing ring wrap/concurrency, synthetic 80 Hz/1 kHz/6 kHz FFT-band, smoothing, onset, and ambient-fallback tests.
- [x] Implement SPSC atomics, vDSP analyzer, process discovery/tap lifecycle, and visibility-driven fallback.
- [x] Run `swift test`; audit IOProc against real-time rules.

### Task 4: Lyrics, Cache, and Hybrid Providers

**Files:** `Packages/LuminaLyrics/Sources/**`, `Packages/LuminaLyrics/Tests/**`

- [x] Write failing parser/interpolation/cache/LRU/provider-chain/cancellation/enrichment tests.
- [x] Implement atomic SHA-256 cache, LRCLIB, enhanced/standard/plain LRC, local rules, pipeline, and deterministic landmarks.
- [x] Add failing Keychain/TTML/LLM validation and fallback tests; implement opt-in providers and secure stores.
- [x] Run `swift test`; verify optional provider failures never prevent local output.

### Task 5: Color, Metal, and Visual Themes

**Files:** `Packages/LuminaVisuals/Sources/**`, `Packages/LuminaVisuals/Tests/**`

- [x] Write failing palette, palette-lerp, constellation deterministic/non-overlap, theme-active-word, and Map-budget tests.
- [x] Implement shared stage, clock, Metal edge glow/settings HUD, all four themes, ambient canvas, and preview fixtures.
- [x] Run `swift test` and `swift build`; inspect shader ABI and paused-when-hidden behavior.

### Task 6: App Integration and Lifecycle

**Files:** `App/**`, `project.yml`, entitlements and Info.plist inputs

- [x] Implement menu bar host, Carbon shortcut, display orchestration, screensaver assertions/deadzone, onboarding, and persisted settings including Advanced / Hybrid Providers.
- [x] Wire cancellation and visibility so one throttled MainActor frame state drives views.
- [x] Run all package tests, regenerate with XcodeGen, and build the app with `xcodebuild` when the local toolchain supports it.

### Task 7: Final Audit

**Files:** `decision.md`, `architecture.md`, this plan

- [x] Compare concrete filenames, protocols, constants, uniforms, cache schema, provider order, and lifecycle against both docs; correct drift.
- [x] Record exact verification results and any environment-blocked checks without claiming them as passed.
