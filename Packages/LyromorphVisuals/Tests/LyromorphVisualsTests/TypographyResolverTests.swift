import XCTest
import SwiftUI
@testable import LyromorphVisuals
import LyromorphCore

final class TypographyResolverTests: XCTestCase {
    func testScaledAppliesClampedTextScaleAndKeepsFinitePositiveValues() {
        XCTAssertEqual(
            TypographyResolver.scaled(20, settings: TypographySettings(font: .sfPro, textScale: 0.75)),
            15,
            accuracy: 0.000_1
        )
        XCTAssertEqual(
            TypographyResolver.scaled(20, settings: TypographySettings(font: .sfPro, textScale: 1)),
            20,
            accuracy: 0.000_1
        )
        XCTAssertEqual(
            TypographyResolver.scaled(20, settings: TypographySettings(font: .sfPro, textScale: 1.5)),
            30,
            accuracy: 0.000_1
        )

        let nanScaled = TypographyResolver.scaled(.nan, settings: TypographySettings(textScale: 1.5))
        let infScaled = TypographyResolver.scaled(.infinity, settings: TypographySettings(textScale: 1.5))
        let negScaled = TypographyResolver.scaled(-10, settings: TypographySettings(textScale: 1.5))
        XCTAssertTrue(nanScaled.isFinite && nanScaled >= 1)
        XCTAssertTrue(infScaled.isFinite && infScaled >= 1)
        XCTAssertTrue(negScaled.isFinite && negScaled >= 1)
    }

    @MainActor
    func testAllSevenFontChoicesResolveAndRenderWithFallback() {
        XCTAssertEqual(LyricFontChoice.allCases.count, 7)
        for choice in LyricFontChoice.allCases {
            let settings = TypographySettings(font: choice, textScale: 1.25)
            let font = TypographyResolver.font(points: 24, weight: .semibold, settings: settings)
            let renderer = ImageRenderer(
                content: Text("Lyromorph \(choice.displayName)")
                    .font(font)
                    .padding(8)
                    .background(Color.black)
                    .foregroundStyle(.white)
            )
            XCTAssertNotNil(renderer.cgImage, choice.rawValue)
        }
    }
}
