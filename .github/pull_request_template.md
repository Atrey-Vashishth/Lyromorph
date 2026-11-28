## Behavior

Describe the change and why it belongs in Lyromorph.

## Verification

- [ ] Added a failing regression test before the fix and watched it fail.
- [ ] Ran affected package tests.
- [ ] Ran `Scripts/verify-release.sh` or documented any unrun step.
- [ ] Listed unverified hardware paths (Music.app, permissions, displays, MapKit, GPU/idle power).

## Safety and Architecture

- [ ] Preserved module boundaries and strict Swift 6 concurrency.
- [ ] IOProc performs zero allocations, locks, actor hops, and logging.
- [ ] Preserved permission fallbacks, reduced motion, and hidden-window suspension.
- [ ] Included no credentials or personal music-library data.
- [ ] Updated ADRs/docs for changed behavior, privacy, or packaging.

## Licensing

- [ ] Confirm this contribution is submitted under `LICENSE` and `CONTRIBUTING.md`.
- [ ] Declared any third-party code, new network behavior, or new data collection.

## Remaining risks
