import XCTest
@testable import Lyromorph
import LyromorphCore

final class DedicatedBackgroundTests: XCTestCase {
    func testDedicatedDisplayUsesCoverPaletteBackground() {
        let palette = ColorPalette(
            primary: ColorPalette.fallback.primary,
            secondary: ColorPalette.fallback.secondary,
            accent: ColorPalette.fallback.accent,
            deepBackground: RGBColor(red: 0.12, green: 0.2, blue: 0.3, opacity: 1)
        )
        XCTAssertEqual(
            DedicatedBackgroundPolicy.background(isClockOnly: false, palette: palette),
            palette.deepBackground
        )
    }

    func testClockOnlyScreensaverKeepsBlackBackground() {
        XCTAssertEqual(
            DedicatedBackgroundPolicy.background(isClockOnly: true, palette: .fallback),
            RGBColor(red: 0, green: 0, blue: 0, opacity: 1)
        )
    }
}
