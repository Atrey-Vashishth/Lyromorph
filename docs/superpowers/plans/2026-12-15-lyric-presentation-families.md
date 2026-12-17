# Lyric Presentation Families Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Add all 31 requested lyric presentation styles as original native Lyromorph interpretations while preserving the existing app architecture and four classic themes.

**Architecture:** Extend `VisualizerThemeKind` with 31 raw style cases and route them through one `LyricPresentationView`. Six family renderers share an immutable `PresentationFrame`, deterministic layout helpers, bounded animation primitives, and common accessibility/empty states. No video, WebView, downloaded assets, or new runtime dependency is allowed.

**Tech Stack:** Swift 6, SwiftUI, Canvas, AppKit, XCTest, SwiftPM, macOS 15.

**Spec:** `docs/superpowers/specs/2026-12-15-lyric-presentation-families-design.md`

## Global Constraints

- Target macOS 15+, Apple silicon, and strict Swift 6 concurrency.
- Keep dependencies local and module boundaries intact.
- The Core Audio IOProc must perform zero allocations, zero locks, zero actor hops, and zero logging; do not modify it.
- Do not add paid APIs, Accessibility permission, SIP changes, virtual audio drivers, Music.app plug-ins, WebView, or third-party runtime dependencies.
- Preserve the four classic themes, legacy settings migration, permission fallbacks, reduced motion, hidden-window suspension, and display modes.
- Use original code, system fonts, SF Symbols, existing artwork/enrichment, and procedural textures only. Do not copy VoxelVerse assets or branding.
- New raw theme identifiers use the `style` prefix, including `styleConstellation`.
- Do not expose unimplemented placeholder styles in a picker.
- Do not commit or push without separate user approval.

## Review Focus

- Empty, fast, long, zero-duration, and non-finite lyric inputs must not crash or produce invalid progress. Tests: Tasks 2, 3, and 9.
- Seeking and rapid track changes must recompute the current frame without replaying stale entrances or scenes. Tests: Tasks 2 and 8.
- Reduced motion, hidden windows, zero-size viewports, and extreme aspect ratios must retain readable text and bounded work. Tests: Tasks 5, 6, and 9.
- Missing artwork, landmarks, or enrichment must fall back to lyric scenes without a network request. Test: Task 8.
- Duplicate identifiers and legacy saved settings must preserve the selected classic theme and distinguish classic `constellation` from `styleConstellation`. Tests: Task 1 and Task 9 integration.

---

### Task 1: Theme Catalog and Persisted Identifiers

**Files:**
- Modify: `Packages/LyromorphCore/Sources/LyromorphCore/AppSettings.swift`
- Create: `Packages/LyromorphCore/Sources/LyromorphCore/PresentationCatalog.swift`
- Test: `Packages/LyromorphCore/Tests/LyromorphCoreTests/PresentationCatalogTests.swift`

**Interfaces:**
- Produces: `LyricPresentationFamily`, `PresentationThemeSection`, `PresentationCatalog.classicThemes`, `.newThemes`, `.allSections`, `.availableSections`, and `VisualizerThemeKind.family`.

- [ ] **Step 1: Write failing catalog tests**

Create `PresentationCatalogTests.swift` with these assertions:

```swift
func testCatalogHasFourClassicAndThirtyOneNewStyles() {
    XCTAssertEqual(VisualizerThemeKind.allCases.count, 35)
    XCTAssertEqual(Set(VisualizerThemeKind.allCases.map(\.rawValue)).count, 35)
    XCTAssertEqual(PresentationCatalog.classicThemes.count, 4)
    XCTAssertEqual(PresentationCatalog.newThemes.count, 31)
    XCTAssertEqual(PresentationCatalog.newThemes.map(\.family).filter { $0 == .wordLayouts }.count, 6)
    XCTAssertEqual(PresentationCatalog.newThemes.map(\.family).filter { $0 == .stretchAndImpact }.count, 5)
    XCTAssertEqual(PresentationCatalog.newThemes.map(\.family).filter { $0 == .cameraAndLens }.count, 6)
    XCTAssertEqual(PresentationCatalog.newThemes.map(\.family).filter { $0 == .layersAndDepth }.count, 5)
    XCTAssertEqual(PresentationCatalog.newThemes.map(\.family).filter { $0 == .paperAndPrint }.count, 5)
    XCTAssertEqual(PresentationCatalog.newThemes.map(\.family).filter { $0 == .interfacesAndScenes }.count, 4)
    XCTAssertNotEqual(VisualizerThemeKind.constellation, .styleConstellation)
}

func testAvailableSectionsInitiallyExposeOnlyClassicThemes() {
    XCTAssertEqual(PresentationCatalog.availableSections.flatMap(\.themes), PresentationCatalog.classicThemes)
}
```

- [ ] **Step 2: Run tests and watch them fail**

Run: `swift test --package-path Packages/LyromorphCore --filter PresentationCatalogTests`
Expected: FAIL because the 31 style cases and catalog do not exist.

- [ ] **Step 3: Implement catalog types and identifiers**

Add the 31 cases from the spec with `style`-prefixed raw values. Define:

```swift
public enum LyricPresentationFamily: String, Codable, CaseIterable, Hashable, Sendable {
    case wordLayouts, stretchAndImpact, cameraAndLens, layersAndDepth, paperAndPrint, interfacesAndScenes
    public var displayName: String { get }
}

public struct PresentationThemeSection: Equatable, Sendable {
    public let id: String
    public let title: String
    public let themes: [VisualizerThemeKind]
}

public enum PresentationCatalog {
    public static let classicThemes: [VisualizerThemeKind]
    public static let newThemes: [VisualizerThemeKind]
    public static let allSections: [PresentationThemeSection]
    public static var availableSections: [PresentationThemeSection] { get }
}
```

Add `VisualizerThemeKind.family: LyricPresentationFamily?`, returning `nil` for classic themes. `allSections` contains Classic plus all six families; `availableSections` initially returns only Classic.

- [ ] **Step 4: Run core tests**

Run: `swift test --package-path Packages/LyromorphCore`
Expected: all tests PASS, including existing settings migration tests. Leave changes uncommitted.

---

### Task 2: Shared Presentation Frame and First End-to-End Style

**Files:**
- Create: `Packages/LyromorphVisuals/Sources/LyromorphVisuals/Presentation/PresentationFrame.swift`
- Create: `Packages/LyromorphVisuals/Sources/LyromorphVisuals/Presentation/PresentationPrimitives.swift`
- Create: `Packages/LyromorphVisuals/Sources/LyromorphVisuals/Presentation/LyricPresentationView.swift`
- Create: `Packages/LyromorphVisuals/Sources/LyromorphVisuals/Presentation/WordLayouts/WordLayoutsFamilyView.swift`
- Create: `Packages/LyromorphVisuals/Sources/LyromorphVisuals/Presentation/WordLayouts/ShipView.swift`
- Modify: `Packages/LyromorphVisuals/Sources/LyromorphVisuals/VisualizerStageView.swift`
- Modify: `Packages/LyromorphCore/Sources/LyromorphCore/PresentationCatalog.swift`
- Modify: `App/MenuBarContentView.swift`, `App/SettingsView.swift`, `Packages/LyromorphVisuals/Sources/LyromorphVisuals/MinimalCanvasThemeView.swift`
- Test: `Packages/LyromorphVisuals/Tests/LyromorphVisualsTests/PresentationFrameTests.swift`
- Test helper: `Packages/LyromorphVisuals/Tests/LyromorphVisualsTests/PresentationTestFixtures.swift`

**Interfaces:**
- Consumes: Task 1 catalog and style identifiers.
- Produces: `PresentationWord`, `PresentationFrame`, `PresentationPrimitives.progress`, `LyricPresentationView(style:state:)`, and `VisualizerFrameState.presentationFixture(position:allowsAmbientMotion:)` in `PresentationTestFixtures.swift`.

- [ ] **Step 1: Write failing frame and Ship-selection tests**

Use a line containing `one` from 0–1 and `two` from 1–2. At position 0.5, assert:

```swift
let frame = try XCTUnwrap(PresentationFrame(state: .presentationFixture(position: 0.5)))
XCTAssertEqual(frame.trackID, "fixture-track")
XCTAssertEqual(frame.lineIndex, 0)
XCTAssertEqual(frame.lineText, "one two")
XCTAssertEqual(frame.words.map(\.text), ["one"])
XCTAssertEqual(frame.words[0].revealProgress, 0.5, accuracy: 0.001)
XCTAssertEqual(frame.quality, .wordSynced)
XCTAssertEqual(PresentationPrimitives.progress(position: 1, start: 1, end: 1), 1)
XCTAssertEqual(PresentationPrimitives.progress(position: 0, start: 1, end: 1), 0)
XCTAssertTrue(PresentationCatalog.availableSections.flatMap(\.themes).contains(.styleShip))
```

Also test a different track ID changes `frame.trackID`, and empty/instrumental lyrics return `nil`.

- [ ] **Step 2: Run tests and watch them fail**

Run: `swift test --package-path Packages/LyromorphVisuals --filter PresentationFrameTests`
Expected: FAIL because the frame types and Ship style do not exist.

- [ ] **Step 3: Implement shared frame, primitives, and Ship**

Define:

```swift
public struct PresentationWord: Equatable, Sendable {
    public let text: String
    public let start: TimeInterval
    public let end: TimeInterval
    public let revealProgress: Double
}

public struct PresentationFrame: Equatable, Sendable {
    public let trackID: String
    public let lyrics: TimedTrackLyrics
    public let lineIndex: Int
    public let words: [PresentationWord]
    public let playbackPosition: TimeInterval
    public let enrichment: TrackEnrichment?
    public let artworkData: Data?
    public let palette: ColorPalette
    public let viewport: ViewportSize
    public let audio: AudioEnergySnapshot
    public let allowsAmbientMotion: Bool
    public var lineText: String { get }
    public var quality: SyncQuality { get }
    public init?(state: VisualizerFrameState)
}

public enum PresentationPrimitives {
    public static func progress(position: TimeInterval, start: TimeInterval, end: TimeInterval) -> Double
    public static func stableUnit(seed: String) -> Double // deterministic 0...1
}
```

`PresentationFrame` includes only words with positive reveal progress. Progress is clamped to 0...1 and zero-duration words resolve exactly as the tests specify. `ShipView` renders a continuous flow of the revealed words, exposes one combined line accessibility label, and uses a static frame under reduced motion. `LyricPresentationView` uses `VisualEmptyState` when frame creation fails.

Route all new cases from `VisualizerStageView` to `LyricPresentationView`; only `styleShip` is available to users after this task. Expose Classic plus a Word Layouts section containing only Ship in all three picker surfaces.

- [ ] **Step 4: Run focused and classic-theme tests**

Run: `swift test --package-path Packages/LyromorphVisuals && swift test --filter 'ControlWindowTests|AppSettingsTests'`
Expected: PASS. Ship is selectable; the other 30 new styles remain unavailable. Leave changes uncommitted.

---

### Task 3: Complete Word Layouts

**Files:**
- Create: `Presentation/WordLayouts/WordLayoutEngine.swift`, `VisualView.swift`, `ScatterView.swift`, `ReelView.swift`, `MosaicView.swift`, `SlantView.swift` under `Packages/LyromorphVisuals/Sources/LyromorphVisuals/`
- Modify: `Presentation/WordLayouts/WordLayoutsFamilyView.swift` and `Packages/LyromorphCore/Sources/LyromorphCore/PresentationCatalog.swift`
- Test: `Packages/LyromorphVisuals/Tests/LyromorphVisualsTests/WordLayoutEngineTests.swift`

**Interfaces:**
- Consumes: Task 2 frame, primitives, and family routing.
- Produces: deterministic reel, scatter, mosaic, and slant layout helpers plus all six Word Layouts styles.

- [ ] **Step 1: Write failing layout tests**

```swift
func testLayoutHelpersStayDeterministicAndBounded() {
    XCTAssertEqual(WordLayoutEngine.slantVisibleCharacters("abcd", progress: 0.5), "ab")
    XCTAssertEqual(WordLayoutEngine.reelWords(count: 30, maximum: 12), Array(18..<30))
    let offsets = WordLayoutEngine.scatterOffsets(count: 24, seed: "track-line")
    XCTAssertEqual(offsets.count, 24)
    XCTAssertEqual(offsets, WordLayoutEngine.scatterOffsets(count: 24, seed: "track-line"))
    XCTAssertTrue(offsets.allSatisfy { abs($0.x) <= 80 && abs($0.y) <= 60 })
    XCTAssertEqual(WordLayoutEngine.mosaicColumns(viewportWidth: 600, wordCount: 4), 2)
    XCTAssertEqual(WordLayoutEngine.mosaicColumns(viewportWidth: 0, wordCount: 4), 1)
}
```

- [ ] **Step 2: Run tests and watch them fail**

Run: `swift test --package-path Packages/LyromorphVisuals --filter WordLayoutEngineTests`
Expected: FAIL because the pure layout helpers do not exist.

- [ ] **Step 3: Implement the remaining five styles**

Implement Visual with SF Symbols, Scatter with the deterministic offsets above, Reel with a 12-word cap, Mosaic with bounded grid placement, and Slant with character-progress reveal. Route all six in `WordLayoutsFamilyView`, keep line accessibility combined, and remove rotations/cluster motion under reduced motion. Make the full six-style Word Layouts section available.

- [ ] **Step 4: Run package tests**

Run: `swift test --package-path Packages/LyromorphVisuals`
Expected: PASS. All six Word Layouts styles render; no placeholders appear elsewhere. Leave changes uncommitted.

---

### Task 4: Stretch and Impact Family

**Files:**
- Create: `Presentation/StretchAndImpact/StretchImpactEngine.swift`, `StretchImpactFamilyView.swift`, and one view each for Elastic, Stomp, Warp, Recoil, and Flex under `Packages/LyromorphVisuals/Sources/LyromorphVisuals/`
- Modify: `Packages/LyromorphCore/Sources/LyromorphCore/PresentationCatalog.swift`
- Test: `Packages/LyromorphVisuals/Tests/LyromorphVisualsTests/StretchImpactEngineTests.swift`

**Interfaces:**
- Consumes: `PresentationFrame`, `PresentationPrimitives`, and family routing.
- Produces: `StretchImpactEngine.elasticScale`, `.stompAngle`, `.warpScale`, `.recoilOffset`, and `.flexLineIndices`.

- [ ] **Step 1: Write failing transform tests**

```swift
XCTAssertEqual(StretchImpactEngine.elasticScale(progress: 0), 1)
XCTAssertEqual(StretchImpactEngine.elasticScale(progress: 0.45), 1.35, accuracy: 0.001)
XCTAssertEqual(StretchImpactEngine.elasticScale(progress: 1), 1)
XCTAssertEqual(StretchImpactEngine.stompAngle(progress: 0.5), -24)
XCTAssertEqual(StretchImpactEngine.warpScale(progress: 1), 2)
XCTAssertEqual(StretchImpactEngine.recoilOffset(progress: 0, width: 400), 400)
XCTAssertEqual(StretchImpactEngine.recoilOffset(progress: 1, width: 400), 0)
XCTAssertEqual(StretchImpactEngine.flexLineIndices(active: 5, lineCount: 8), [4, 5, 6])
XCTAssertEqual(StretchImpactEngine.flexLineIndices(active: 0, lineCount: 1), [0])
```

- [ ] **Step 2: Run tests and watch them fail**

Run: `swift test --package-path Packages/LyromorphVisuals --filter StretchImpactEngineTests`
Expected: FAIL because the transform helpers do not exist.

- [ ] **Step 3: Implement all five impact styles**

Implement the specified scale, angle, warp, recoil, and flex behavior with bounded word/line groups. Elastic peaks at 1.35, Stomp caps tilt at 24°, Warp caps scale at 2, and Flex keeps at most the active and two neighboring lines. Static reduced-motion frames preserve the active text without impact transforms. Expose the family section.

- [ ] **Step 4: Run package tests**

Run: `swift test --package-path Packages/LyromorphVisuals`
Expected: PASS. Leave changes uncommitted.

---

### Task 5: Camera and Lens Family

**Files:**
- Create: `Presentation/CameraAndLens/CameraLensEngine.swift`, `CameraLensFamilyView.swift`, and views for Fisheye, Fisheye Visual, Glide, Iris, Follow Focus, and Constellation under `Packages/LyromorphVisuals/Sources/LyromorphVisuals/`
- Modify: `Packages/LyromorphCore/Sources/LyromorphCore/PresentationCatalog.swift`
- Test: `Packages/LyromorphVisuals/Tests/LyromorphVisualsTests/CameraLensEngineTests.swift`

**Interfaces:**
- Consumes: frame timing, viewport, palette, and family routing.
- Produces: bounded projection, focus, and orbit helpers for all six camera/lens styles.

- [ ] **Step 1: Write failing projection tests**

```swift
let offset = CameraLensEngine.fisheyeOffset(normalizedX: 1, normalizedY: 1, viewport: ViewportSize(width: 800, height: 400))
XCTAssertLessThanOrEqual(hypot(offset.x, offset.y), 0.65 * 400)
XCTAssertEqual(CameraLensEngine.focusScale(progress: 0), 0.8)
XCTAssertEqual(CameraLensEngine.focusScale(progress: 1), 1)
XCTAssertEqual(CameraLensEngine.orbitPoint(angle: 0, radius: 100, viewport: ViewportSize(width: 0, height: 0)).x, 100)
XCTAssertEqual(CameraLensEngine.orbitPoint(angle: .pi, radius: 100, viewport: ViewportSize(width: 0, height: 0)).x, -100)
XCTAssertLessThanOrEqual(CameraLensEngine.starCount(viewport: ViewportSize(width: 8_000, height: 4_000)), 64)
```

- [ ] **Step 2: Run tests and watch them fail**

Run: `swift test --package-path Packages/LyromorphVisuals --filter CameraLensEngineTests`
Expected: FAIL because projection helpers do not exist.

- [ ] **Step 3: Implement all six camera/lens styles**

Use bounded Canvas/SwiftUI projections. Fisheye and Fisheye Visual cap displacement at 65% of the minimum viewport dimension; Glide and Follow Focus derive travel from playback progress; Iris uses a procedural orbit; Constellation uses at most 64 stars and bounded orbital paths. Zero-size viewports and reduced motion must leave finite, stable text. Expose the family section.

- [ ] **Step 4: Run package tests**

Run: `swift test --package-path Packages/LyromorphVisuals`
Expected: PASS. Leave changes uncommitted.

---

### Task 6: Layers and Depth Family

**Files:**
- Create: `Presentation/LayersAndDepth/LayeredTextEngine.swift`, `LayeredTextFamilyView.swift`, and views for Echo, Prism, Hinge, Torque, and Rush under `Packages/LyromorphVisuals/Sources/LyromorphVisuals/`
- Modify: `Packages/LyromorphCore/Sources/LyromorphCore/PresentationCatalog.swift`
- Test: `Packages/LyromorphVisuals/Tests/LyromorphVisualsTests/LayeredTextEngineTests.swift`

**Interfaces:**
- Consumes: frame timing and family routing.
- Produces: bounded echo/prism layers, hinge angles, two-scene torque progress, and four-entry rush history.

- [ ] **Step 1: Write failing layer tests**

```swift
XCTAssertEqual(LayeredTextEngine.echoLayers(wordCount: 100), 6)
XCTAssertEqual(LayeredTextEngine.prismLayers(wordCount: 100), 3)
XCTAssertEqual(LayeredTextEngine.hingeAngle(progress: -1), -65)
XCTAssertEqual(LayeredTextEngine.hingeAngle(progress: 2), 65)
XCTAssertEqual(LayeredTextEngine.torqueSceneIndex(progress: 0.49), 0)
XCTAssertEqual(LayeredTextEngine.torqueSceneIndex(progress: 0.5), 1)
XCTAssertEqual(LayeredTextEngine.rushHistory(active: 10), [7, 8, 9, 10])
XCTAssertEqual(LayeredTextEngine.rushHistory(active: 1), [0, 1])
```

- [ ] **Step 2: Run tests and watch them fail**

Run: `swift test --package-path Packages/LyromorphVisuals --filter LayeredTextEngineTests`
Expected: FAIL because layer helpers do not exist.

- [ ] **Step 3: Implement all five depth styles**

Echo retains at most six outlines, Prism three color layers, Hinge clamps perspective to ±65°, Torque switches between exactly two scenes, and Rush retains at most the active plus three previous lines. Reduced motion collapses decorative layers without hiding the active lyric. Expose the family section.

- [ ] **Step 4: Run package tests**

Run: `swift test --package-path Packages/LyromorphVisuals`
Expected: PASS. Leave changes uncommitted.

---

### Task 7: Paper and Print Family

**Files:**
- Create: `Presentation/PaperAndPrint/PaperPrintEngine.swift`, `PaperPrintFamilyView.swift`, and views for Broadside, Typeset, Clippings, Silver Type, and Highlighter under `Packages/LyromorphVisuals/Sources/LyromorphVisuals/`
- Modify: `Packages/LyromorphCore/Sources/LyromorphCore/PresentationCatalog.swift`
- Test: `Packages/LyromorphVisuals/Tests/LyromorphVisualsTests/PaperPrintEngineTests.swift`

**Interfaces:**
- Consumes: frame timing, deterministic seeds, viewport, and palette.
- Produces: procedural paper grain, page/clipping layout, and highlight helpers for five print styles.

- [ ] **Step 1: Write failing print-layout tests**

```swift
XCTAssertEqual(PaperPrintEngine.typesetPage(progress: -0.1, pageCount: 4), 0)
XCTAssertEqual(PaperPrintEngine.typesetPage(progress: 0.5, pageCount: 4), 2)
XCTAssertEqual(PaperPrintEngine.typesetPage(progress: 1.1, pageCount: 4), 3)
XCTAssertEqual(PaperPrintEngine.highlightWidth(progress: 0.5, textWidth: 300), 150)
XCTAssertEqual(PaperPrintEngine.paperSeed(trackID: "track", lineIndex: 2), PaperPrintEngine.paperSeed(trackID: "track", lineIndex: 2))
XCTAssertNotEqual(PaperPrintEngine.paperSeed(trackID: "track", lineIndex: 2), PaperPrintEngine.paperSeed(trackID: "other", lineIndex: 2))
```

- [ ] **Step 2: Run tests and watch them fail**

Run: `swift test --package-path Packages/LyromorphVisuals --filter PaperPrintEngineTests`
Expected: FAIL because print helpers do not exist.

- [ ] **Step 3: Implement all five print styles**

Use procedural grain and native page/ticket clipping. Typeset uses at most four page states per line, Clippings and Silver Type stay within viewport bounds, and Highlighter derives its width from text progress. No image downloads or texture assets. Reduced motion leaves a stable printed page. Expose the family section.

- [ ] **Step 4: Run package tests**

Run: `swift test --package-path Packages/LyromorphVisuals`
Expected: PASS. Leave changes uncommitted.

---

### Task 8: Interfaces, Scenes, and Shared Landmark Cards

**Files:**
- Create: `Packages/LyromorphVisuals/Sources/LyromorphVisuals/Presentation/InterfacesAndScenes/SceneEngine.swift`
- Create: `SceneFamilyView.swift`, `PortalView.swift`, `StoryboardView.swift`, `ScriptView.swift`, and `CutsceneView.swift` in that directory
- Create: `Packages/LyromorphVisuals/Sources/LyromorphVisuals/LandmarkSceneCard.swift`
- Modify: `Packages/LyromorphVisuals/Sources/LyromorphVisuals/MessagesMapThemeView.swift`
- Modify: `Packages/LyromorphCore/Sources/LyromorphCore/PresentationCatalog.swift`
- Test: `Packages/LyromorphVisuals/Tests/LyromorphVisualsTests/SceneEngineTests.swift`

**Interfaces:**
- Consumes: frame artwork/enrichment, existing map budget, and family routing.
- Produces: `SceneEngine.CutsceneScene`, portal progress, text-prefix helpers, and shared `LandmarkSceneCard`.

- [ ] **Step 1: Write failing scene tests**

```swift
XCTAssertEqual(SceneEngine.portalProgress(position: 0.5, start: 0, end: 1), 0.5)
XCTAssertEqual(SceneEngine.textPrefix("a😀bc", characterCount: 2), "a😀")
XCTAssertEqual(SceneEngine.scriptLineIndices(active: 12), Array(5...12))
XCTAssertEqual(SceneEngine.cutsceneScene(position: 0, hasArtwork: false, hasLandmark: false), .lyrics)
XCTAssertEqual(SceneEngine.cutsceneScene(position: 0, hasArtwork: true, hasLandmark: true), .artwork)
XCTAssertEqual(SceneEngine.cutsceneScene(position: 2, hasArtwork: true, hasLandmark: true), .map)
XCTAssertEqual(SceneEngine.cutsceneScene(position: 4, hasArtwork: true, hasLandmark: true), .messages)
```

Test that a new track position of zero restarts at artwork/lyrics, seek inputs use the supplied position directly, and missing artwork/landmarks skip those scenes without a network request.

- [ ] **Step 2: Run tests and watch them fail**

Run: `swift test --package-path Packages/LyromorphVisuals --filter SceneEngineTests`
Expected: FAIL because scene helpers and `LandmarkSceneCard` do not exist.

- [ ] **Step 3: Extract landmark card and implement four scene styles**

Move the existing private `LandmarkMapCard` implementation into internal `LandmarkSceneCard` without changing its behavior. `MessagesMapThemeView` must use it and retain the two-map budget.

Portal uses bounded folding capsules; Storyboard and Script use Unicode-safe text prefixes with at most eight visible lines. Cutscene uses two-second scene slots and cycles lyrics → available artwork → available map → messages directly from the current playback position. Keep scene selection stateless so a new track position restarts correctly. Missing resources select `.lyrics`. Expose the family section.

- [ ] **Step 4: Run visuals and map regression tests**

Run: `swift test --package-path Packages/LyromorphVisuals`
Expected: PASS, including existing MapMountBudget tests. Leave changes uncommitted.

---

### Task 9: Full Presentation Matrix and Acceptance

**Files:**
- Test: `Packages/LyromorphVisuals/Tests/LyromorphVisualsTests/PresentationMatrixTests.swift`
- Modify: `README.md`, `SUPPORT.md`, `RELEASE.md`, and `docs/research/2026-12-08-voxelverse.md`

**Interfaces:**
- Consumes: all 31 styles and the completed picker catalog.

- [ ] **Step 1: Write failing full-matrix tests**

```swift
@MainActor
func testEveryStyleRendersNormalAndReducedMotionFrames() throws {
    for style in PresentationCatalog.newThemes {
        for fixture in [VisualizerFrameState.presentationFixture(position: 0.5), .presentationFixture(position: 0.5, allowsAmbientMotion: false)] {
            let renderer = ImageRenderer(content: LyricPresentationView(style: style, state: fixture).frame(width: 640, height: 360))
            XCTAssertNotNil(renderer.cgImage, style.rawValue)
        }
    }
    XCTAssertEqual(PresentationCatalog.availableSections.flatMap(\.themes).count, 35)
}
```

Also render empty and instrumental fixtures for every style and assert non-nil images. Keep Task 2's nil-frame tests and add an assertion that `styleConstellation.family == .cameraAndLens` while `constellation.family == nil`.

- [ ] **Step 2: Run matrix and watch any incomplete style fail**

Run: `swift test --package-path Packages/LyromorphVisuals --filter PresentationMatrixTests`
Expected: FAIL for any missing route, renderer, empty-state, or picker entry. Do not weaken assertions to hide unsupported styles.

- [ ] **Step 3: Complete demonstrated gaps and update documentation**

Fix only failures shown by the matrix. Document all six families, original native interpretation, reduced-motion behavior, and remaining manual acceptance. Update the verified test count from actual output rather than estimating it.

- [ ] **Step 4: Run full verification**

Run: `Scripts/verify-release.sh` three consecutive times, then `zsh -n Scripts/*.sh`.
Expected: every run PASS with no failures. Record test counts and any unperformed visual/hardware checks as `UNVERIFIED`. Leave all changes uncommitted pending approval.
