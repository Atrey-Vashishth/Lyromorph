# VoxelVerse Mac Music Companion — Research Brief

Research began: 2026-12-08
Research completed: 2026-12-09
Target: VoxelWall's **VoxelVerse** music app and **VoxelVerse Browser Music** extension, not the unrelated voxel games or Minecraft server.

## Executive summary

VoxelVerse is a proprietary, paid desktop lyrics app for Apple silicon Macs and Windows. On Mac, it follows Apple Music, Spotify, or browser playback. Its optional browser extension sends narrow media metadata and timing over an authenticated loopback connection to the Mac app; it does not send audio or upload playback to the publisher's cloud. The Mac app performs online lyric lookups and caches lyrics locally. [Chrome listing](https://chromewebstore.google.com/detail/voxelverse-browser-music/fkonafdoeaogndphlppdbgaobmikggka), [browser privacy policy](https://voxelverse-browser-privacy.voxelwall.workers.dev), [app privacy policy](https://voxelwall.app/verse/privacy).

The strongest lesson for Lyromorph is the **narrow browser-to-native contract**: explicit per-site authorization, separate pairing per app edition, minimal metadata, no cookies or full URLs, local-only playback delivery, and clear session invalidation. This is a design to evaluate only if browser playback becomes a real user requirement; it is not a recommendation to add scope now.

VoxelVerse's other differentiators are Spotify support, Windows support, imported timed lyrics, many lyric styles, two-display style independence, and optional VoxelWall/wallpaper color coordination. Lyromorph already covers the core Apple Music synchronized-lyrics path with a different strength: optional local audio-reactive visuals. [Official product page and bundled FAQ](https://voxelwall.app/verse), [product bundle](https://voxelwall.app/verse/assets/Verse-Cs4k9pAz.js).

## Evidence limits

This review used official product, legal, store, and privacy sources. It did **not** run the app, inspect its binaries, intercept traffic, purchase a license, or verify App Store metadata. Internal implementation details not present in those sources remain unknown.

Two research-agent attempts timed out. The report was completed directly with a bounded primary-source pass. No secondary review supplies factual claims here.

## Identity, distribution, and licensing

- **Publisher:** VoxelWall. The official site describes VoxelVerse as animated desktop lyrics for Windows and Mac. [Official site](https://voxelwall.app/verse)
- **Mac requirements:** Apple silicon with macOS 15 or later. Running VoxelVerse alongside VoxelWall on the same Mac requires macOS 26 or later. Windows support is also documented. [Product FAQ bundle](https://voxelwall.app/verse/assets/Verse-Cs4k9pAz.js), [terms](https://voxelwall.app/verse/terms)
- **Website-edition price:** USD **$9.98 once**, not a subscription. A verified VoxelWall-owner option is USD **$4.99**. Bundle pricing is separate. [Product page](https://voxelwall.app/verse), [terms](https://voxelwall.app/verse/terms)
- **License:** personal, limited, non-exclusive, non-transferable; redistribution and sharing license credentials are prohibited. One license covers up to two registered devices across Windows and Mac. This is not an open-source license. [EULA](https://voxelwall.app/verse/eula)
- **Updated-edition activation:** the app contacts a licensing service with purchase email, license key, random device identifier, device name, and device public key. Authorization can remain usable offline for up to 30 days after renewal. Older issued VV1 keys retain their original offline path. [EULA](https://voxelwall.app/verse/eula), [app privacy policy](https://voxelwall.app/verse/privacy)
- **Two app editions:** the extension distinguishes a website edition and a Mac App Store edition, with separate pairing and separate loopback ports. The researched sources did not establish the App Store listing, price, or current native-app version. [Chrome listing](https://chromewebstore.google.com/detail/voxelverse-browser-music/fkonafdoeaogndphlppdbgaobmikggka)
- **Extension version:** 0.5.0, updated November 5, 2026, free, with 217 users shown by the listing at research time. [Chrome listing](https://chromewebstore.google.com/detail/voxelverse-browser-music/fkonafdoeaogndphlppdbgaobmikggka)
- **Source availability:** the official pages reviewed provide proprietary license terms and no public source-repository link. No source availability is claimed beyond the public website JavaScript used to document the product.

## Product behavior

### Playback sources

- **Apple Music on Mac:** uses macOS Automation to read title, artist, duration, playback position, play/pause state, and artwork. [App privacy policy](https://voxelwall.app/verse/privacy)
- **Spotify on Mac:** also uses Automation; artwork may be fetched over HTTPS. [App privacy policy](https://voxelwall.app/verse/privacy)
- **Browser on Mac:** Chrome or Edge pairs with the separate app. YouTube and YouTube Music work by default; additional sites are enabled individually. Pause, seek, and playback-rate changes are followed. [Chrome listing](https://chromewebstore.google.com/detail/voxelverse-browser-music/fkonafdoeaogndphlppdbgaobmikggka)
- **Windows:** follows supported system media sessions when the player shares metadata and timing. [Product FAQ bundle](https://voxelwall.app/verse/assets/Verse-Cs4k9pAz.js)

### Lyrics and presentation

- Online lyric matching uses title, artist, duration, or relevant recording identifiers. Word-level timing is used when available; line-level lyrics receive estimated word timing. Availability is not guaranteed. [Product FAQ bundle](https://voxelwall.app/verse/assets/Verse-Cs4k9pAz.js), [terms](https://voxelwall.app/verse/terms)
- Users can import their own timed lyric files. Imported files remain local. [Product page](https://voxelwall.app/verse), [app privacy policy](https://voxelwall.app/verse/privacy)
- The website advertises 31 animated lyric-style previews, custom lyric/highlight/supporting colors, fonts, display controls, and album-glow brightness, width, motion, and texture. This is website product copy, not independent verification of every native style. [Official site](https://voxelwall.app/verse), [product bundle](https://voxelwall.app/verse/assets/Verse-Cs4k9pAz.js)
- Two displays can follow the same song with a different lyric style on each. [Product bundle](https://voxelwall.app/verse/assets/Verse-Cs4k9pAz.js)
- Optional coordination can match VoxelWall colors or analyze local wallpaper thumbnails without Screen Recording permission. [App privacy policy](https://voxelwall.app/verse/privacy)
- The current app does not provide automatic speech transcription, video editing, or subtitle-video export. [Product FAQ bundle](https://voxelwall.app/verse/assets/Verse-Cs4k9pAz.js)

## Lyric presentation taxonomy

The official website groups the **31 preview styles** into six presentation families. These are official descriptions of styles advertised for the **next Mac update**, not proof that every style is available in the current native build. [Official style catalogue](https://voxelwall.app/verse/assets/index-BUhoO1eY.js)

### Word Layouts — moving stacks, grids, and clusters

- **Ship:** words arrive one by one in a continuous flow.
- **Visual:** illustrated icons move gently alongside the lyrics.
- **Scatter:** words form clusters at playful angles.
- **Reel:** lyrics roll through a column that grows with each word.
- **Mosaic:** curved words shift across a moving grid.
- **Slant:** tilted words appear letter by letter.

### Stretch & Impact — type that stretches, bounces, and hits the beat

- **Elastic:** key words stretch past their edges, then settle.
- **Stomp:** letters pop into sharply tilted clusters.
- **Warp:** oversized words bend and spread across the frame.
- **Recoil:** big words slide into place between sharp cuts.
- **Flex:** stacked lines stretch to emphasize the active lyric.

### Camera & Lens — changing angles and focus

- **Fisheye:** words curve around a rotating wide-angle lens.
- **Fisheye Visual:** lyric icons curve through the lens with the words.
- **Glide:** the camera moves between lyric close-ups.
- **Iris:** a hand-drawn orbit circles a cinematic text reveal.
- **Follow Focus:** the camera tracks each word as it comes into focus.
- **Constellation:** starlit lyrics drift along orbital paths.

### Layers & Depth — layered type that turns and recedes

- **Echo:** repeating outlines recede behind each word.
- **Prism:** color layers give text a sculpted edge.
- **Hinge:** walls of words fold and turn in perspective.
- **Torque:** layers of type shift between two scenes.
- **Rush:** stacked words rush past in perspective.

### Paper & Print — animated printed pages and paper textures

- **Broadside:** text moves across angled paper tickets.
- **Typeset:** pages flip quickly, picking out one word at a time.
- **Clippings:** the active lyric is marked on a newsprint clipping.
- **Silver Type:** optical lettering moves over a monochrome backdrop.
- **Highlighter:** a moving highlighter follows lyrics across a book page.

### Interfaces & Scenes — lyrics presented as windows, messages, and scenes

- **Portal:** lyric capsules move through folding windows.
- **Storyboard:** words type themselves into moving speech bubbles.
- **Script:** lyrics type out like code, with icons beside the words.
- **Cutscene:** quick cuts move lyrics through maps, photos, and messages.

The presentation model therefore varies across at least four independent dimensions: **text layout**, **word/letter entrance behavior**, **camera and depth treatment**, and **scene metaphor**. Color, font, album glow, playback timing, and per-display style selection sit alongside those dimensions rather than defining a single visual theme. [Official style catalogue](https://voxelwall.app/verse/assets/index-BUhoO1eY.js), [product page](https://voxelwall.app/verse).

## Browser-to-Mac architecture and data flow

The official browser privacy policy gives the clearest verified contract:

```text
Authorized browser tab
  └─ read media metadata + playback timing
       ├─ title, artist when available, duration
       ├─ position, playback rate, play/pause state
       ├─ content type, browser/source, tab session ID
       └─ narrow YouTube music-credit metadata processed in-tab
            ↓ pairing token over loopback HTTP; no website cookies
    Website edition:  http://127.0.0.1:43821
    App Store edition: http://127.0.0.1:43822
            ↓
    VoxelVerse Mac app
      ├─ lyric lookup over HTTPS
      ├─ local lyric cache and pairing state
      └─ timed desktop animation
```

Sources: [browser privacy policy](https://voxelverse-browser-privacy.voxelwall.workers.dev), [app privacy policy](https://voxelwall.app/verse/privacy).

Important boundaries:

- The extension does not record microphone audio, capture the screen, transcribe speech, read comments or the full page body, or use the browser history API. [Browser privacy policy](https://voxelverse-browser-privacy.voxelwall.workers.dev)
- Full page URLs, cookies, account credentials, typed text, and browsing-history logs are not included in the playback payload. Raw YouTube descriptions and structured music documents are processed in the tab rather than sent to the app. [Browser privacy policy](https://voxelverse-browser-privacy.voxelwall.workers.dev)
- Pairing tokens and enabled preferences are separate per edition and stored locally without Chrome cloud sync. Recent playback state uses browser session storage so the service worker can resume. Samples older than five seconds are excluded from active-session selection; the policy correctly notes this is not a physical-deletion guarantee. [Browser privacy policy](https://voxelverse-browser-privacy.voxelwall.workers.dev)
- Switching editions clears the previous active playback delivery before connecting the selected edition. [Chrome listing](https://chromewebstore.google.com/detail/voxelverse-browser-music/fkonafdoeaogndphlppdbgaobmikggka)
- The Mac app queries NetEase Music (`music.163.com`), AMLL (`api.amll.dev`), LRCLIB (`lrclib.net`), and sometimes Apple/iTunes catalog metadata. These requests go directly to providers and include relevant song metadata plus ordinary connection information. [App privacy policy](https://voxelwall.app/verse/privacy)
- The local lyric cache has no automatic age-based expiry. Disabling playback does not erase cached lyrics; users can clear the cache separately. [App privacy policy](https://voxelwall.app/verse/privacy)

**Not documented:** the pairing-code entropy and issuance flow, loopback origin/CSRF defenses, request schema and versioning, exact reconnection behavior, native-server implementation, and threat model for other local processes or malicious web pages. The token is verified as an authentication mechanism, but the reviewed sources do not prove a complete loopback security design.

## Comparison with Lyromorph

| Area | VoxelVerse | Lyromorph today | Assessment |
|---|---|---|---|
| Core source | Apple Music, Spotify, browser playback | Apple Music through native playback integration | Spotify/browser support is differentiation, not an automatic requirement. |
| Platforms | Windows and Apple silicon Mac | Apple silicon Mac only | Cross-platform would be a separate product decision. |
| Lyrics | NetEase, AMLL, LRCLIB, catalog verification, imported timed files | LRCLIB plus optional Apple TTML and LLM enrichment, local cache | Import is a fallback idea only; current user need does not justify it. |
| Timing | Player position; word timing or estimated word timing from line lyrics | Authoritative playback with explicit lyric quality | Do not hide estimated timing behind a word-synced quality label. |
| Visuals | Large style library and color/font controls | Four classic themes plus 31 original native styles in six families | Lyromorph now has comparable presentation breadth without copied code or assets; manual visual acceptance remains separate. |
| Displays | Two displays with independent styles | Single, mirrored, and split display orchestration | Independent per-display profiles may be compared later if users ask. |
| Audio | No audio recording or transcription | Optional local Music process-tap FFT with ambient fallback | Lyromorph's audio-reactive path is a distinct strength. |
| Browser bridge | Paired loopback metadata/timing channel | None | Best reusable architecture lesson, contingent on actual browser-source demand. |
| Privacy | No playback cloud; lyric providers and licensing service are separate | No analytics; LRCLIB metadata and optional provider credentials | Both document network boundaries; VoxelVerse additionally documents browser/session retention in detail. |
| Business/license | Paid proprietary license, server activation on updated editions | Apache-2.0, no activation service | Activation and licensing mechanics are not applicable to Lyromorph. |

## Lyromorph implementation update — 2026-12-15

Lyromorph now preserves its four classic themes and implements all 31 styles as original native SwiftUI interpretations. The picker exposes six families matching the taxonomy above: **Word Layouts** (6), **Stretch & Impact** (5), **Camera & Lens** (6), **Layers & Depth** (5), **Paper & Print** (5), and **Interfaces & Scenes** (4). Implementations use procedural drawing and system assets; no VoxelVerse code, previews, or copied assets are included.

Reduced motion retains the active lyric and currently revealed words while removing camera travel, shaking, folding, spinning, scattering, and beat impacts. Empty lyrics and instrumental tracks use the native empty state.

The measured full test run reported **163 deterministic tests passed with zero failures** and five opt-in tests skipped. Package totals were 16 Core, 15 MusicBridge, 10 Audio, 39 Lyrics, 54 Visuals, and 29 root tests with five skips. The nine presentation-matrix tests passed, covering pure routes, active-word bounds, seeks, viewport fitting, normal and reduced-motion `ImageRenderer` frames, empty/instrumental fixtures, final 35-entry picker availability, and distinct classic/new Constellation identities. These renderer checks are not manual visual, VoiceOver, physical-display, or live MapKit verification; those acceptance paths remain **UNVERIFIED**.

## Recommendations for Lyromorph

1. **Keep unrelated feature scope unchanged.** The completed presentation library does not establish demand for Spotify, browser playback, timed-file import, or other additional scope.
2. **If browser playback is later required, start with a narrow contract.** Prefer per-site opt-in, local-only delivery, minimal fields, separate session IDs, explicit freshness rules, and immediate invalidation when the source changes. Define origin/CSRF defenses, pairing entropy, rotation, schema versioning, and malicious-page tests before implementation.
3. **Preserve timing-quality honesty.** If line-level estimation is ever introduced, label it distinctly rather than presenting it as true word synchronization.
4. **Keep network and retention documentation explicit.** VoxelVerse's field-by-field browser policy is a useful documentation benchmark. Lyromorph should continue stating exactly which providers receive metadata, what stays local, and how cache deletion works.
5. **Do not copy the licensing or activation model.** It conflicts with Lyromorph's Apache-2.0 distribution and adds a server dependency without user value here.
6. **Treat Spotify and timed-file import as demand-gated candidates.** They are meaningful product differences but should not displace VoiceOver, physical-display, notarization, and idle-power acceptance.

## Highest-value follow-up evidence

- The official Mac App Store listing and its native-app version/privacy labels.
- A lawful, authorized local pairing walkthrough covering token generation, origin checks, reconnects, and source-switch invalidation.
- Native-app energy use while lyrics are hidden and while two displays animate.
- Independent confirmation of line-level timing presentation and per-display behavior.

## Primary sources

1. [VoxelVerse Browser Music — Chrome Web Store](https://chromewebstore.google.com/detail/voxelverse-browser-music/fkonafdoeaogndphlppdbgaobmikggka)
2. [VoxelVerse Browser Music — Privacy Policy](https://voxelverse-browser-privacy.voxelwall.workers.dev)
3. [VoxelVerse — Official product page](https://voxelwall.app/verse)
4. [Official product copy and FAQ bundle](https://voxelwall.app/verse/assets/Verse-Cs4k9pAz.js)
5. [VoxelVerse Privacy Policy](https://voxelwall.app/verse/privacy)
6. [VoxelVerse EULA](https://voxelwall.app/verse/eula)
7. [VoxelVerse Terms](https://voxelwall.app/verse/terms)
8. [Bundled legal text used to verify the rendered policies](https://voxelwall.app/verse/assets/VerseLegal-DwKDQNpt.js)
