import XCTest
import SwiftUI
@testable import LyromorphVisuals
import LyromorphCore

final class PresentationMatrixTests: XCTestCase {
    @MainActor
    func testEveryStyleRendersNormalAndReducedMotionFrames() throws {
        for style in PresentationCatalog.newThemes {
            for viewport in [ViewportSize(width: 640, height: 360), ViewportSize(width: 360, height: 640)] {
                for fixture in [
                    VisualizerFrameState.presentationFixture(position: 0.5, viewport: viewport),
                    .presentationFixture(position: 0.5, allowsAmbientMotion: false, viewport: viewport)
                ] {
                    let renderer = ImageRenderer(
                        content: LyricPresentationView(style: style, state: fixture)
                            .frame(width: viewport.width, height: viewport.height)
                    )
                    XCTAssertNotNil(renderer.cgImage, "\(style.rawValue) \(Int(viewport.width))x\(Int(viewport.height))")
                }
            }
        }
        XCTAssertEqual(PresentationCatalog.availableSections.flatMap(\.themes).count, 46)
    }

    @MainActor
    func testEveryStyleRendersEmptyAndInstrumentalFrames() throws {
        for style in PresentationCatalog.newThemes {
            var empty = VisualizerFrameState.presentationFixture(position: 0.5)
            empty.lyrics?.lines = []
            let emptyRenderer = ImageRenderer(
                content: LyricPresentationView(style: style, state: empty).frame(width: 640, height: 360)
            )
            XCTAssertNotNil(emptyRenderer.cgImage, "\(style.rawValue) empty")

            var instrumental = VisualizerFrameState.presentationFixture(position: 0.5)
            instrumental.lyrics?.quality = .instrumental
            let instrumentalRenderer = ImageRenderer(
                content: LyricPresentationView(style: style, state: instrumental).frame(width: 640, height: 360)
            )
            XCTAssertNotNil(instrumentalRenderer.cgImage, "\(style.rawValue) instrumental")
        }
    }

    func testConstellationStyleAndClassicThemeHaveDistinctFamilies() {
        XCTAssertEqual(VisualizerThemeKind.styleConstellation.family, .cameraAndLens)
        XCTAssertNil(VisualizerThemeKind.constellation.family)
    }

    func testPureRoutesCoverEveryPresentationStyle() throws {
        for style in PresentationCatalog.newThemes {
            let route = try XCTUnwrap(PresentationRoute(style: style), style.rawValue)
            XCTAssertEqual(route.style, style, style.rawValue)
            XCTAssertEqual(route.family, style.family, style.rawValue)
        }
        for style in PresentationCatalog.classicThemes {
            XCTAssertNil(PresentationRoute(style: style), style.rawValue)
        }
    }

    func testLongLineKeepsNewestWordsAndFullAccessibleText() throws {
        let words = (0..<30).map { index in
            TimedWord(text: "word\(index)", start: Double(index), end: Double(index + 1))
        }
        let frame = try XCTUnwrap(PresentationFrame(
            state: .presentationFixture(position: 29.5, words: words)
        ))

        XCTAssertEqual(frame.words.count, 24)
        XCTAssertEqual(frame.words.map(\.originalIndex), Array(6..<30))
        XCTAssertEqual(frame.words.first?.text, "word6")
        XCTAssertEqual(frame.words.last?.text, "word29")
        XCTAssertEqual(frame.words.last?.revealProgress ?? 0, 0.5, accuracy: 0.001)
        XCTAssertEqual(frame.lineText, (0..<30).map { "word\($0)" }.joined(separator: " "))
    }

    func testShipRevealIsPureAcrossBackwardSeeksAndTrackChanges() throws {
        let beforeSeek = WordLayoutEngine.shipReveal(progress: 0.8, allowsMotion: true)
        let afterSeek = WordLayoutEngine.shipReveal(progress: 0.25, allowsMotion: true)
        let freshAtSeek = WordLayoutEngine.shipReveal(progress: 0.25, allowsMotion: true)

        XCTAssertNotEqual(beforeSeek, afterSeek)
        XCTAssertEqual(afterSeek, freshAtSeek)
        XCTAssertEqual(afterSeek.opacity, 0.4375, accuracy: 0.001)
        XCTAssertEqual(afterSeek.offset, 13.5, accuracy: 0.001)
        XCTAssertEqual(WordLayoutEngine.shipReveal(progress: 0.25, allowsMotion: false).opacity, 1)
        XCTAssertEqual(WordLayoutEngine.shipReveal(progress: 0.25, allowsMotion: false).offset, 0)

        let newTrack = try XCTUnwrap(PresentationFrame(state: .presentationFixture(
            position: 0.5,
            words: [TimedWord(text: "new", start: 0, end: 2)],
            trackID: "new-track"
        )))
        XCTAssertEqual(newTrack.trackID, "new-track")
        XCTAssertEqual(newTrack.lineText, "new")
        XCTAssertEqual(
            WordLayoutEngine.shipReveal(progress: newTrack.words[0].revealProgress, allowsMotion: true),
            afterSeek
        )
    }

    func testFontFittingUsesHeightAndTransformedScaleOnShortWideViewports() {
        let viewport = ViewportSize(width: 640, height: 40)
        let glideSize = PresentationPrimitives.fontSize(
            viewport: viewport,
            characterCount: 10,
            widthFactor: 1.6,
            maximum: 64
        )
        let warpSize = PresentationPrimitives.fontSize(
            viewport: viewport,
            characterCount: 10,
            widthFactor: 1.5,
            maximum: 56,
            verticalScale: 1.6
        )

        XCTAssertEqual(glideSize, 32.8, accuracy: 0.001)
        XCTAssertEqual(warpSize, 20.5, accuracy: 0.001)

        let veryShortWarp = PresentationPrimitives.fontSize(
            viewport: ViewportSize(width: 640, height: 20),
            characterCount: 10,
            widthFactor: 1.5,
            maximum: 56,
            verticalScale: 1.6
        )
        XCTAssertEqual(veryShortWarp, 10.25, accuracy: 0.001)
        XCTAssertLessThan(veryShortWarp, 18)
    }

    func testFontFittingPreservesWidthFitOnTallNarrowViewports() {
        let size = PresentationPrimitives.fontSize(
            viewport: ViewportSize(width: 80, height: 640),
            characterCount: 10,
            widthFactor: 1.6,
            maximum: 64,
            verticalScale: 1.6
        )

        XCTAssertEqual(size, 12.8, accuracy: 0.001)
    }

    func testNonFiniteInputsProduceStablePureOutputs() {
        XCTAssertEqual(PresentationPrimitives.progress(position: .nan, start: 0, end: 1), 0)
        XCTAssertEqual(PresentationPrimitives.progress(position: .infinity, start: 0, end: 1), 0)
        XCTAssertEqual(WordLayoutEngine.slantVisibleCharacters("abc", progress: .nan), "")
        XCTAssertEqual(WordLayoutEngine.shipReveal(progress: .nan, allowsMotion: true).opacity, 0.25)
        XCTAssertEqual(WordLayoutEngine.shipReveal(progress: .nan, allowsMotion: true).offset, 18)
        XCTAssertEqual(CameraLensEngine.lensPhase(position: .nan, allowsMotion: true), 0)
        XCTAssertEqual(CameraLensEngine.fisheyeOffset(
            normalizedX: .nan,
            normalizedY: .infinity,
            viewport: ViewportSize(width: 640, height: 360)
        ), .zero)
        XCTAssertEqual(CameraLensEngine.lyricOrbitOffset(
            position: .infinity,
            seed: "track:0:0",
            allowsMotion: true,
            viewport: ViewportSize(width: 640, height: 360)
        ), .zero)
        XCTAssertEqual(PresentationPrimitives.fontSize(
            viewport: ViewportSize(width: 640, height: 360),
            characterCount: 10,
            widthFactor: .nan,
            maximum: 64
        ), 1)
    }

    @MainActor
    func testMaximumTypographyScaleFitsTallNarrowLongLinesAndPreservesAccessibleText() throws {
        let words = (0..<26).map { index in
            TimedWord(text: "syllable\(index)", start: Double(index), end: Double(index + 1))
        }
        let maxTypography = TypographySettings(font: .didot, textScale: 1.5)
        var state = VisualizerFrameState.presentationFixture(
            position: 25.5,
            words: words,
            viewport: ViewportSize(width: 280, height: 720)
        )
        state.typography = maxTypography

        let frame = try XCTUnwrap(PresentationFrame(state: state))
        XCTAssertEqual(frame.typography, maxTypography)
        XCTAssertEqual(frame.lineText, (0..<26).map { "syllable\($0)" }.joined(separator: " "))

        let fitted = PresentationPrimitives.fontSize(
            viewport: frame.viewport,
            characterCount: frame.lineText.count,
            widthFactor: 1.6,
            maximum: 64,
            typography: frame.typography
        )
        XCTAssertTrue(fitted.isFinite && fitted > 0)
        XCTAssertLessThanOrEqual(fitted, frame.viewport.width * 1.6 / Double(frame.lineText.count) + 0.001)

        for style in PresentationCatalog.newThemes {
            let renderer = ImageRenderer(
                content: LyricPresentationView(style: style, state: state).frame(width: 280, height: 720)
            )
            XCTAssertNotNil(renderer.cgImage, "\(style.rawValue) max scale narrow")
        }
    }

    @MainActor
    func testAllFortySixThemesRenderFastWordMissingArtworkAndSeekFixtures() throws {
        let allThemes = PresentationCatalog.availableSections.flatMap(\.themes)
        XCTAssertEqual(allThemes.count, 46)

        let fastWords = (0..<12).map { index in
            TimedWord(text: "w\(index)", start: Double(index) * 0.08, end: Double(index + 1) * 0.08)
        }
        var fastState = VisualizerFrameState.presentationFixture(position: 0.55, words: fastWords)
        fastState.playback = PlaybackSnapshot(
            track: TrackMetadata(persistentID: "fast", title: "Fast", artist: "Artist", album: "Album", duration: 10, artworkData: nil),
            state: .playing,
            position: 0.55,
            duration: 10,
            sampledAt: 0.55
        )
        var seekBackState = fastState
        seekBackState.playback.position = 0.12
        seekBackState.playback.sampledAt = 0.12

        for theme in allThemes {
            for (label, fixture) in [("fastMissingArt", fastState), ("seekBack", seekBackState)] {
                let renderer = ImageRenderer(
                    content: VisualizerStageView(state: fixture, theme: theme, isActive: true)
                        .frame(width: 640, height: 360)
                )
                XCTAssertNotNil(renderer.cgImage, "\(theme.rawValue) \(label)")
            }
        }
    }
}
