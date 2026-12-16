import XCTest
import AppKit
@testable import LyromorphVisuals
import LyromorphCore

final class SceneEngineTests: XCTestCase {
    func testPortalProgressUsesBoundedLineTiming() {
        XCTAssertEqual(SceneEngine.portalProgress(position: 0.5, start: 0, end: 1), 0.5)
        XCTAssertEqual(SceneEngine.portalProgress(position: -1, start: 0, end: 1), 0)
        XCTAssertEqual(SceneEngine.portalProgress(position: 2, start: 0, end: 1), 1)
    }

    func testTextPrefixCountsExtendedGraphemeClusters() {
        XCTAssertEqual(SceneEngine.textPrefix("a😀bc", characterCount: 2), "a😀")
        XCTAssertEqual(SceneEngine.textPrefix("a😀bc", characterCount: 0), "")
        XCTAssertEqual(SceneEngine.textPrefix("a😀bc", characterCount: -1), "")
        XCTAssertEqual(SceneEngine.textPrefix("a😀bc", characterCount: 20), "a😀bc")
    }

    func testScriptHistoryContainsAtMostEightLines() {
        XCTAssertEqual(SceneEngine.scriptLineIndices(active: 12), Array(5...12))
        XCTAssertEqual(SceneEngine.scriptLineIndices(active: 0), [0])
        XCTAssertEqual(SceneEngine.scriptLineIndices(active: -1), [])
    }

    func testCutsceneScenesMatchSpecifiedSlots() {
        XCTAssertEqual(SceneEngine.cutsceneScene(position: 0, hasArtwork: false, hasLandmark: false), .lyrics)
        XCTAssertEqual(SceneEngine.cutsceneScene(position: 0, hasArtwork: true, hasLandmark: true), .artwork)
        XCTAssertEqual(SceneEngine.cutsceneScene(position: 2, hasArtwork: true, hasLandmark: true), .map)
        XCTAssertEqual(SceneEngine.cutsceneScene(position: 4, hasArtwork: true, hasLandmark: true), .messages)
    }

    func testNewTrackAndSeeksUseOnlySuppliedPosition() {
        XCTAssertEqual(SceneEngine.cutsceneScene(position: 4, hasArtwork: true, hasLandmark: true), .messages)
        XCTAssertEqual(SceneEngine.cutsceneScene(position: 0, hasArtwork: true, hasLandmark: true), .artwork)
        XCTAssertEqual(SceneEngine.cutsceneScene(position: 0, hasArtwork: false, hasLandmark: false), .lyrics)
        XCTAssertEqual(SceneEngine.cutsceneScene(position: 6, hasArtwork: true, hasLandmark: true), .lyrics)
        XCTAssertEqual(SceneEngine.cutsceneScene(position: 8, hasArtwork: true, hasLandmark: true), .artwork)
    }

    func testMissingResourcesFallBackToLyrics() {
        XCTAssertEqual(SceneEngine.cutsceneScene(position: 0, hasArtwork: false, hasLandmark: true), .lyrics)
        XCTAssertEqual(SceneEngine.cutsceneScene(position: 2, hasArtwork: true, hasLandmark: false), .lyrics)
        XCTAssertEqual(SceneEngine.cutsceneScene(position: 2, hasArtwork: false, hasLandmark: true), .map)
        XCTAssertEqual(SceneEngine.cutsceneScene(position: -2, hasArtwork: true, hasLandmark: true), .lyrics)
        XCTAssertEqual(SceneEngine.cutsceneScene(position: .nan, hasArtwork: true, hasLandmark: true), .lyrics)
    }

    @MainActor
    func testSharedLandmarkCardRetainsExistingCue() {
        let landmark = LandmarkCue(
            name: "Existing Landmark",
            coordinate: LandmarkCoordinate(latitude: 35.6595, longitude: 139.7005)
        )
        let card = LandmarkSceneCard(landmark: landmark, allowsMotion: false)
        XCTAssertEqual(card.landmark, landmark)
        XCTAssertFalse(card.allowsMotion)
    }

    @MainActor
    func testArtworkCacheDecodesOncePerTrackAndArtworkValue() {
        var decodeCount = 0
        let cache = SceneArtworkCache(decoder: { _ in
            decodeCount += 1
            return NSImage()
        })
        let artwork = Data([1, 2, 3])

        XCTAssertNotNil(cache.image(trackID: "track-a", artworkData: artwork))
        XCTAssertNotNil(cache.image(trackID: "track-a", artworkData: artwork))
        XCTAssertEqual(decodeCount, 1)

        XCTAssertNotNil(cache.image(trackID: "track-b", artworkData: artwork))
        XCTAssertEqual(decodeCount, 2)
        XCTAssertNotNil(cache.image(trackID: "track-b", artworkData: Data([3, 2, 1])))
        XCTAssertEqual(decodeCount, 3)
        XCTAssertNil(cache.image(trackID: "track-b", artworkData: nil))
        XCTAssertEqual(decodeCount, 3)
    }

    @MainActor
    func testInvalidArtworkFallsBackSynchronouslyAndCachesFailure() {
        var decodeCount = 0
        let cache = SceneArtworkCache(decoder: { _ in
            decodeCount += 1
            return nil
        })
        let invalidArtwork = Data("not an image".utf8)

        XCTAssertNil(cache.image(trackID: "track-a", artworkData: invalidArtwork))
        XCTAssertNil(cache.image(trackID: "track-a", artworkData: invalidArtwork))
        XCTAssertEqual(decodeCount, 1)
    }
}
