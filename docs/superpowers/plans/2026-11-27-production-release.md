# Lyromorph Production Release Implementation Plan

> **Superseded licensing note (2026-11-28):** Lyromorph is now licensed under Apache-2.0. Source-available requirements below record the original plan and no longer apply. See `decision.md` ADR-008 and `LICENSE`.

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [x]`) syntax for tracking.

**Goal:** Turn Lyromorph into a reproducibly packaged, documented, source-available macOS release with signing/notarization hooks and release-gated tests.

**Architecture:** Keep the approved native module boundaries. Harden only build, packaging, documentation, and verification surfaces; do not change playback/visual behavior unless a release check exposes a defect.

**Tech Stack:** Swift 6, SwiftPM, XcodeGen, AppKit, shell, codesign, notarytool, hdiutil, GitHub Actions, Markdown.

**Spec:** `decision.md`, `architecture.md`, and the source-available licensing requirement: copyright holder Atrey Vashishth; replication and commercial use require prior written permission.

## Global Constraints

- macOS 15.0+, Apple Silicon, Swift 6 strict concurrency and real-time audio rules.
- No git init, commit, push, GitHub remote creation, or publication without separate explicit confirmation.
- No secrets in repository files. Signing and notarization credentials come only from environment variables or a named notarytool keychain profile.
- License is source-available, not OSI open source. Copyright holder is **Atrey Vashishth**.
- Default local packaging must work without paid credentials. Public notarization remains opt-in via `NOTARIZE=1`.

## Review Focus

- Gatekeeper and signing: Release packaging uses `Release`, hardened runtime, entitlements, and optional notarization; `codesign --verify` must pass.
- Clean-user launch: document exact permissions and first-run path; a fresh user can reach the control window and dedicated display.
- Source-available terms: personal non-commercial use is allowed, while replication, redistribution, public deployment, sublicensing, and commercial use require written permission.
- Privacy: document LRCLIB metadata, optional LLM lyrics, MapKit public landmarks, Keychain secrets, and local cache behavior accurately.
- Recovery: include rollback, cache reset, black-window, permission-denial, and update/reinstall instructions.

---

### Task 1: Release Configuration and Icon

**Files:** `project.yml`, `App/Info.plist`, `App/Resources/AppIcon.png`, `Scripts/generate-icon.swift`

- [x] Generate a deterministic 1024×1024 dark OLED/luminous-edge app icon using native AppKit drawing; verify PNG dimensions and non-empty alpha/content.
- [x] Set version `1.0.0`, build `1`, app category `public.app-category.music`, icon keys, and `ENABLE_HARDENED_RUNTIME = YES` in XcodeGen.
- [x] Copy the icon and metadata into the packaged app; run `plutil -lint App/Info.plist`.

### Task 2: Reproducible Signing, DMG, and Notarization

**Files:** `Scripts/package-app.sh`, `Scripts/verify-release.sh`

- [x] Build `Release` by default and package `build/Lyromorph.app` plus `build/Lyromorph.dmg`.
- [x] Support `SIGN_IDENTITY`, `NOTARIZE`, and `NOTARYTOOL_PROFILE`; default local ad-hoc signing remains usable, while `NOTARIZE=1` requires a Developer ID and profile.
- [x] Sign with hardened runtime, copy visual resources, verify codesign/plist/bundle contents, and staple only after successful notarization.
- [x] Run local packaging and verify `codesign --verify --deep --strict --verbose=2` and resource presence. Do not run `spctl` on the ad-hoc build.

### Task 3: Source-Available Legal and Community Files

**Files:** `LICENSE`, `NOTICE`, `AUTHORS.md`, `CONTRIBUTING.md`, `CODE_OF_CONDUCT.md`, `SECURITY.md`, `PRIVACY.md`

- [x] Write custom source-available terms granting personal non-commercial study/modification but requiring prior written permission for replication, redistribution, public deployment, sublicensing, and commercial use.
- [x] Include copyright `2026 Atrey Vashishth`, commercial-contact route via the project repository, contribution licensing, responsible disclosure, third-party notices, and accurate privacy behavior.
- [x] Verify no OSI license label or contradictory permission appears.

### Task 4: User, Support, and Release Documentation

**Files:** `README.md`, `CHANGELOG.md`, `SUPPORT.md`, `RELEASE.md`

- [x] Document requirements, quickstart, permissions, controls, architecture, tests, and source-available summary.
- [x] Add troubleshooting for black windows, permissions, missing lyrics, ambient audio fallback, cache reset, and rollback.
- [x] Add `1.0.0` changelog and repeatable signing/notarization/fresh-user acceptance instructions.

### Task 5: CI and Community Workflow

**Files:** `.github/workflows/ci.yml`, `.github/ISSUE_TEMPLATE/bug_report.md`, `.github/ISSUE_TEMPLATE/feature_request.md`, `.github/pull_request_template.md`

- [x] Run all package tests, root tests, Release build, packaging, plist validation, and codesign verification on a macOS runner.
- [x] Add focused bug/feature and PR checklists covering tests, privacy, licensing, and real-time audio constraints.

### Task 6: Final Verification and Audit

**Files:** `architecture.md`, `decision.md`, this plan, release ledger

- [x] Run `Scripts/verify-release.sh` and record exact test/package results.
- [x] Audit source/license consistency, docs claims, signing output, and remaining credential-gated steps.
- [x] Perform fresh read-only release review; fix Critical/Important findings with regression checks.
