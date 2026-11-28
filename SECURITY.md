# Security Policy

## Supported Versions

Security fixes are provided for the latest released minor version of Lyromorph. Older releases may receive fixes at the maintainer’s discretion.

## Report Privately

Use the project repository’s **Security → Report a vulnerability** / private security advisory channel when available. If that channel is unavailable, contact Atrey Vashishth through the project repository’s listed contact channels instead of opening a public issue.

Include:

- affected version and macOS version;
- reproduction steps and expected/actual impact;
- whether Apple Events, System Audio Recording, Keychain, or network providers are involved; and
- only redacted logs. Never include tokens, passwords, private lyrics collections, or personal music-library data.

Please allow reasonable time for investigation and a fix before public disclosure.

## Security Boundaries

- Credentials belong only in macOS Keychain, never in source, UserDefaults, logs, or cache JSON.
- LLM enrichment is opt-in. HTTPS is required except loopback HTTP for local Ollama.
- Apple Events and System Audio Recording permissions must be requested only through documented user actions.
- No SIP modification, Accessibility permission, virtual audio driver, or Music.app injection is permitted.
- Real-time audio code must not allocate, lock, call actors, or log in the IOProc.

## Supply Chain

Dependencies are local SwiftPM modules and Apple frameworks. Review changes to build, signing, entitlements, notarization, and packaging scripts as security-sensitive changes.
