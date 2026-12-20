import XCTest
import SwiftUI
@testable import LyromorphVisuals
import LyromorphCore

final class NativeStylesTests: XCTestCase {
    func testStripOrientationUsesAspectRatioOnly() {
        XCTAssertEqual(StripView.layoutAxis(for: ViewportSize(width: 640, height: 360)), .horizontal)
        XCTAssertEqual(StripView.layoutAxis(for: ViewportSize(width: 400, height: 400)), .horizontal)
        XCTAssertEqual(StripView.layoutAxis(for: ViewportSize(width: 360, height: 640)), .vertical)
    }

    func testBranchesAndHaloRespectBoundedWordCounts() {
        XCTAssertEqual(BranchesView.visibleIndices(wordCount: 30).count, BranchesView.maximumNodes)
        XCTAssertEqual(BranchesView.maximumNodes, 16)
        XCTAssertEqual(HaloView.visibleIndices(wordCount: 30).count, HaloView.maximumWords)
        XCTAssertEqual(HaloView.maximumWords, 16)

        let angles = HaloView.angles(count: 8, rotation: 0)
        XCTAssertEqual(angles.count, 8)
        XCTAssertEqual(angles[0], -Double.pi / 2, accuracy: 0.001)
    }

    func testNativeSceneViewsRespectRowAndBannerCaps() {
        XCTAssertEqual(NotesStyleView.maximumLines, 10)
        XCTAssertEqual(MailStyleView.maximumRows, 6)
        XCTAssertEqual(NotificationsStyleView.maximumBanners, 4)

        XCTAssertEqual(NotesStyleView.visibleLineIndices(total: 25, activeLine: 20).count, 10)
        XCTAssertEqual(MailStyleView.visibleLineIndices(total: 25, activeLine: 20).count, 6)
        XCTAssertEqual(NotificationsStyleView.visibleLineIndices(total: 25, activeLine: 20).count, 4)
    }

    func testConstellationVisualMetricsSparkleScaleAndHistoryDecay() {
        let active = ConstellationVisualMetrics.metrics(
            isVisible: true,
            isActive: true,
            wordsAgo: 0,
            bass: 0.5,
            allowsMotion: true
        )
        let recent = ConstellationVisualMetrics.metrics(
            isVisible: true,
            isActive: false,
            wordsAgo: 1,
            bass: 0.5,
            allowsMotion: true
        )
        let older = ConstellationVisualMetrics.metrics(
            isVisible: true,
            isActive: false,
            wordsAgo: 6,
            bass: 0.5,
            allowsMotion: true
        )
        let reduced = ConstellationVisualMetrics.metrics(
            isVisible: true,
            isActive: true,
            wordsAgo: 0,
            bass: 0.9,
            allowsMotion: false
        )

        XCTAssertGreaterThan(active.wordScale, recent.wordScale)
        XCTAssertGreaterThan(recent.wordScale, older.wordScale)
        XCTAssertGreaterThan(recent.opacity, older.opacity)
        XCTAssertGreaterThan(active.sparkleRadius, 0)
        XCTAssertEqual(recent.sparkleRadius, 0)
        XCTAssertEqual(reduced.sparkleRadius, ConstellationVisualMetrics.baseSparkleRadius, accuracy: 0.001)
        XCTAssertLessThanOrEqual(active.sparkleRadius, ConstellationVisualMetrics.maxSparkleRadius)
    }

    func testExpressiveBadgeMapsOfflineKeywordsDeterministically() {
        XCTAssertEqual(NativeExpressiveBadge.symbolName(for: "dancing in the rain"), "cloud.rain")
        XCTAssertEqual(NativeExpressiveBadge.symbolName(for: "broken heart tonight"), "heart")
        XCTAssertNil(NativeExpressiveBadge.symbolName(for: "ordinary words"))
    }

    @MainActor
    func testElevenNewStylesRenderInLandscapeAndPortrait() {
        let newEleven: [VisualizerThemeKind] = [
            .styleStrip, .styleBranches, .styleHalo,
            .styleReticle,
            .styleCodestyle, .styleCodestyleVisual,
            .styleNativeDesign, .styleNativeDesignNotes,
            .styleNativeDesignMail, .styleNativeDesignNotifications,
            .styleAmbientLockScreen
        ]
        for style in newEleven {
            for viewport in [ViewportSize(width: 640, height: 360), ViewportSize(width: 360, height: 640)] {
                let state = VisualizerFrameState.presentationFixture(position: 0.5, viewport: viewport)
                let renderer = ImageRenderer(
                    content: LyricPresentationView(style: style, state: state)
                        .frame(width: viewport.width, height: viewport.height)
                )
                XCTAssertNotNil(renderer.cgImage, "\(style.rawValue) \(Int(viewport.width))x\(Int(viewport.height))")
            }
        }
    }
}
