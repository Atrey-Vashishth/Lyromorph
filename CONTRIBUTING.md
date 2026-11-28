# Contributing to Lyromorph

## Ground Rules

- Read `decision.md` and `architecture.md` before editing.
- Target macOS 15.0+, Apple Silicon, and strict Swift 6 concurrency.
- Keep dependencies local and module boundaries intact.
- The Core Audio IOProc must perform **zero allocations, zero locks, and zero actor hops**.
- Do not add paid API requirements, Accessibility permission, SIP changes, virtual audio drivers, or Music.app plug-ins.
- Preserve graceful fallbacks for denied permissions, missing lyrics, unavailable audio, and reduced motion.

## Tests

Write a failing test before each behavior change, watch it fail, then implement the smallest fix. Run:

```bash
Scripts/verify-release.sh
```

For focused work, run the affected package tests first. Test public behavior at module seams, not private implementation details. Include malformed inputs, cancellation, permission denial, and cache/error paths where relevant.

## Pull Requests

Explain:

- the behavior change and why it belongs in Lyromorph;
- the tests run and any unverified hardware paths;
- privacy, permission, accessibility, and energy-use effects;
- documentation updates and licensing implications; and
- any remaining risks or deferred work.

Do not include credentials, private lyrics collections, personal music libraries, tokens, or identifying logs in issues, tests, or pull requests.

## Contribution License

By submitting a contribution, you represent that you have the right to submit it. Unless you explicitly state otherwise, any contribution intentionally submitted for inclusion in Lyromorph is licensed under the **Apache License, Version 2.0**, without additional terms or conditions.

You retain ownership of your contribution. No separate copyright assignment or additional commercialization grant is required.

## Community

Follow `CODE_OF_CONDUCT.md`. Report security issues privately as described in `SECURITY.md`.
