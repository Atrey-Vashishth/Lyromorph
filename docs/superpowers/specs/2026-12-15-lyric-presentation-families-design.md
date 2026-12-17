# Native Lyric Presentation Families Design

Date: 2026-12-15
Status: Approved

## Intent

Implement all 31 lyric presentation styles studied from VoxelVerse as **original native Lyromorph interpretations**. Preserve Lyromorph's Apple Music integration, four existing themes, local modules, accessibility behavior, and real-time performance.

This is a presentation project only. It does not add Spotify, browser playback, lyric import, licensing, activation, custom font downloads, or a VoxelVerse compatibility mode.

## Why

The current four themes cover ambient constellation, kinetic type, message/map cards, and a minimal player. The requested work adds six clearly defined presentation families with 31 selectable variants while keeping one lyric and playback pipeline.

## Goals

- Provide all 31 styles with the behavior summarized in the style catalogue below.
- Use original SwiftUI, Canvas, and Metal-compatible native rendering.
- Share lyric timing, layout, palette, empty-state, and accessibility infrastructure.
- Keep every existing theme and saved setting working.
- Present the 31 new styles in six family groups, separate from the four classic themes.
- Preserve reduced motion, hidden-window suspension, display modes, and permission fallbacks.
- Verify deterministic behavior at module seams and document manual visual acceptance.

## Non-goals

- Pixel-identical or frame-identical VoxelVerse replicas.
- Copying VoxelVerse source, videos, images, fonts, icons, branding, or other proprietary assets.
- WebView rendering, pre-rendered lyric videos, or a JavaScript runtime.
- New lyric providers, lyric editing, transcription, video export, or browser support.
- Independent per-display style settings, a new color/font system, or changes to transport behavior.
- Removing or renaming the existing four themes.

## Anti-goals

The work fails if it:

- turns one family renderer into an unbounded collection of special cases;
- causes stale lyrics after seeks or rapid track changes;
- continues high-frequency animation while hidden or motion is paused;
- labels estimated line-level timing as true word synchronization;
- breaks current settings, legacy migration, VoiceOver labels, reduced motion, or Release packaging;
- adds network, paid API, permission, or third-party runtime requirements.

## Constraints

- macOS 15+, Apple silicon, strict Swift 6 concurrency.
- Local LyromorphCore/LyromorphVisuals boundaries remain intact.
- Core Audio IOProc remains unchanged: zero allocations, locks, actor hops, or logging.
- Use system fonts, SF Symbols, existing artwork/enrichment, and procedural textures only.
- No Accessibility permission, Music plug-in, virtual audio driver, SIP change, or third-party runtime dependency.
- New product code must be original and suitable for Apache-2.0. Research references describe behavior only.

## Approaches considered

### A. Native family engine — chosen

Build six family renderers with shared presentation primitives and 31 style definitions. Parameterize common behavior; add a focused style component only when its behavior cannot be expressed cleanly by configuration.

**Why:** preserves native timing, accessibility, testability, and package boundaries without embedding proprietary assets.

**Cost:** the largest implementation effort and requires visual review per style.

### B. Pre-rendered videos — rejected

Video loops cannot represent live lyrics, seeking, custom palettes, or accessible text without duplicating the real renderer. They also enlarge the app and still require a native fallback.

### C. WebView renderer — rejected

A browser runtime would weaken the native architecture, complicate accessibility and hidden-window suspension, and create avoidable code-licensing and performance risks.

## Product decisions

- The default remains the user's currently selected theme. New styles never replace it during migration.
- New raw identifiers use the `style` prefix. For example, `styleShip` and `styleConstellation` cannot collide with the existing `constellation` theme.
- The picker has a **Classic** section for the existing four themes and six new family sections.
- `MenuBarContentView`, `SettingsView`, and the minimal-player theme control consume one shared catalog rather than maintaining separate lists.
- Existing display modes keep their current behavior. This project does not add independent style settings per display.
- Animation driven by lyric events uses playback position, so seeking recomposes the correct frame immediately. Ambient drift may use a view clock only while visible and motion is allowed.
- Empty tracks, missing lyrics, instrumental tracks, and unavailable enrichment use the existing graceful empty-state path.
- No downloaded assets are required. Paper grain, stars, outlines, folds, glows, and similar textures are procedural.

## Architecture

### Catalog and settings

Add to `LyromorphCore`:

- `LyricPresentationFamily`: `wordLayouts`, `stretchAndImpact`, `cameraAndLens`, `layersAndDepth`, `paperAndPrint`, `interfacesAndScenes`.
- Thirty-one new `VisualizerThemeKind` raw cases using the `style` prefix.
- `family` and `isClassicTheme` metadata on `VisualizerThemeKind`.
- `PresentationCatalog`: ordered classic and family sections used by every picker.

Persist the existing `selectedTheme` value in the same settings shape. Existing raw values decode unchanged. Unknown future values continue through the existing settings fallback policy rather than being silently rewritten.

### Presentation routing

Keep the existing four branches in `VisualizerStageView`. Route all new cases to one `LyricPresentationView` in `LyromorphVisuals`.

`LyricPresentationView` performs family routing only. It does not contain 31 independent implementations.

Suggested module layout:

```text
LyromorphVisuals/Sources/LyromorphVisuals/Presentation/
├── LyricPresentationView.swift        # family routing + common empty state
├── PresentationFrame.swift            # immutable timing/layout inputs
├── PresentationPrimitives.swift       # words, lines, progress, palette, hashing
├── WordLayouts/
├── StretchAndImpact/
├── CameraAndLens/
├── LayersAndDepth/
├── PaperAndPrint/
└── InterfacesAndScenes/
```

### Shared frame model

Derive an immutable `PresentationFrame` from `VisualizerFrameState`:

- track and line identity;
- active line and its full accessible text;
- visible word records with start/end/reveal progress;
- active word and line progress;
- lyric quality;
- palette, viewport, audio energy, and motion permission.

A record contains only what the renderers need. Do not mutate lyric timestamps or change provider output.

### Rendering rules

- **Lyric-event animation:** a pure function of playback position and style inputs. A seek must not replay a queue of old entrances.
- **Ambient animation:** bounded `TimelineView` or Canvas work, paused when `allowsAmbientMotion` is false or the window is inactive.
- **Reduced motion:** show a stable active line and currently revealed words. Remove camera travel, shaking, folding, spinning, scattering, and beat impacts.
- **Accessibility:** expose one combined active-line label. Decorative layers are hidden from accessibility. Empty and error states remain readable.
- **Bounds:** cap live lines, words, map cards, outlines, and procedural particles per style. Avoid retaining prior lines unless the style explicitly needs a bounded history.
- **Invalidation:** reuse the existing identical-input suppression where applicable. Do not animate unchanged static frames.
- **Audio:** view-layer audio reactivity is optional per style and disabled under reduced motion. No audio code changes are permitted.

## Style catalogue

The builder may choose geometry, timing curves, and concrete composition as long as the described behavior remains recognizable and the shared rules hold.

| Family | Style | Required native interpretation |
|---|---|---|
| Word Layouts | Ship | Words arrive individually in a continuous flow. |
| Word Layouts | Visual | Illustrated SF Symbol accents move gently beside lyric words. |
| Word Layouts | Scatter | Words gather into bounded clusters at playful angles. |
| Word Layouts | Reel | Lyrics roll through a column that grows with each word. |
| Word Layouts | Mosaic | Curved words shift across a moving grid. |
| Word Layouts | Slant | Tilted words appear letter by letter. |
| Stretch & Impact | Elastic | Key words stretch past their edges, then settle. |
| Stretch & Impact | Stomp | Letters pop into sharply tilted clusters. |
| Stretch & Impact | Warp | Oversized words bend and spread across the frame. |
| Stretch & Impact | Recoil | Big words slide into place between sharp cuts. |
| Stretch & Impact | Flex | Stacked lines stretch to emphasize the active lyric. |
| Camera & Lens | Fisheye | Words curve around a rotating wide-angle lens. |
| Camera & Lens | Fisheye Visual | Lyric icons curve through the lens with the words. |
| Camera & Lens | Glide | The camera travels between lyric close-ups. |
| Camera & Lens | Iris | A hand-drawn orbit circles a cinematic text reveal. |
| Camera & Lens | Follow Focus | The camera tracks each word as it comes into focus. |
| Camera & Lens | Constellation | Starlit lyrics drift along bounded orbital paths. |
| Layers & Depth | Echo | Repeating outlines recede behind each word. |
| Layers & Depth | Prism | Color layers give text a sculpted edge. |
| Layers & Depth | Hinge | Walls of words fold and turn in perspective. |
| Layers & Depth | Torque | Layers of type shift between two scenes. |
| Layers & Depth | Rush | Stacked words rush past in perspective. |
| Paper & Print | Broadside | Text moves across angled procedural paper tickets. |
| Paper & Print | Typeset | Pages flip quickly, emphasizing one word at a time. |
| Paper & Print | Clippings | The active lyric is marked on a newsprint-style clipping. |
| Paper & Print | Silver Type | Optical lettering moves over a monochrome backdrop. |
| Paper & Print | Highlighter | A moving highlight follows lyrics across a book page. |
| Interfaces & Scenes | Portal | Lyric capsules move through folding windows. |
| Interfaces & Scenes | Storyboard | Words type into moving speech bubbles. |
| Interfaces & Scenes | Script | Lyrics type like code with SF Symbol accents. |
| Interfaces & Scenes | Cutscene | Quick cuts move lyrics through existing map, artwork, and message scenes. |

## Family implementation guidance

- **Word Layouts:** shared word-flow layout and deterministic cluster placement. Reel and Mosaic may use specialized layout algorithms.
- **Stretch & Impact:** shared progress-driven scale/offset transforms with bounded letter/word groups. Use no indefinite bouncing.
- **Camera & Lens:** shared projection/focus helpers and procedural orbit/fisheye effects. Avoid a full 3D engine unless a style cannot be represented by Canvas transforms.
- **Layers & Depth:** shared bounded outline/layer stack with perspective transforms. Do not retain unbounded historical words.
- **Paper & Print:** shared procedural paper background, page clipping, and highlight primitives. No downloaded textures.
- **Interfaces & Scenes:** shared capsules, speech bubbles, and bounded scene transitions. Cutscene reuses current artwork, enrichment landmarks, and message components; it adds no remote image source.

## Testing

Write failing tests before each behavior change.

### Core/catalog

- All 35 raw theme identifiers are unique and Codable.
- Exactly four classic themes and 31 new styles exist in the six expected families.
- Every picker section contains the expected ordered styles.
- Existing saved settings and legacy fixtures decode to the same theme.
- `styleConstellation` and classic `constellation` remain distinct.

### Presentation timing/layout

- Empty lyrics, instrumental tracks, long lines, fast words, and zero-duration words do not trap or crash.
- Reveal progress is clamped at word/line boundaries and seeks.
- Active-line accessibility text matches the real lyric line.
- Reduced motion removes nonessential transforms while retaining the correct text.
- Repeated identical frames produce no additional invalidation.
- Cluster, outline, orbit, particle, and history counts remain within each style's stated bound.
- Track changes cannot show the previous track's line or scene.

### Integration

- All picker surfaces select the same persisted style.
- Every new style routes to its family renderer and uses the common empty state.
- Existing four themes behave unchanged.
- Split/mirrored/single display tests continue to pass.
- Run focused package tests, then `Scripts/verify-release.sh` after each vertical slice.

### Manual acceptance

Use debug-only fixtures, never preview mocks in Release:

- every style with normal speech, fast vocals, long lines, and an instrumental gap;
- seek backward/forward and skip rapidly across tracks;
- reduced motion and VoiceOver;
- single and split displays where hardware is available;
- hidden-window CPU/RSS sampling using `Scripts/profile-idle.sh`.

Record unperformed hardware and visual checks as `UNVERIFIED`; never claim screenshot or VoiceOver coverage from unit tests.

## Delivery slices

1. **Foundation:** catalog, raw settings cases, shared frame/primitives, picker consolidation, and one end-to-end style with tests.
2. **Word Layouts and Stretch & Impact:** all 11 styles and focused tests.
3. **Camera & Lens and Layers & Depth:** all 11 styles and focused tests.
4. **Paper & Print and Interfaces & Scenes:** all nine styles and focused tests.
5. **Acceptance:** full picker matrix, reduced-motion audit, performance sampling, documentation, and Release verification.

Each slice must remain buildable and must not expose placeholder styles as completed.

## Documentation

Update README theme documentation and the research comparison when implementation lands. Note that the styles are original native interpretations, not VoxelVerse assets or compatibility output. No NOTICE change is expected because no third-party assets or runtime code are incorporated.

## Left to the builder

- Exact geometry, progress curves, font sizes, and bounded counts per style.
- Whether a family effect uses SwiftUI transforms, Canvas, or an existing Metal helper.
- Focused style-specific components where configuration would obscure behavior.
- Debug preview composition and manual screenshot organization.
- Commit and PR boundaries after separate user approval.
