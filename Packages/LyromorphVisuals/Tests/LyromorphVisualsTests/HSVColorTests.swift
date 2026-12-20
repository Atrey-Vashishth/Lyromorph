import XCTest
import SwiftUI
@testable import LyromorphVisuals
import LyromorphCore

final class HSVColorTests: XCTestCase {
    func testRGBRoundTripForBlackWhitePrimariesAndArbitraryColors() {
        let cases: [LyromorphCore.RGBColor] = [
            LyromorphCore.RGBColor(red: 0, green: 0, blue: 0),
            LyromorphCore.RGBColor(red: 1, green: 1, blue: 1),
            LyromorphCore.RGBColor(red: 1, green: 0, blue: 0),
            LyromorphCore.RGBColor(red: 0, green: 1, blue: 0),
            LyromorphCore.RGBColor(red: 0, green: 0, blue: 1),
            LyromorphCore.RGBColor(red: 0.25, green: 0.62, blue: 0.88),
            LyromorphCore.RGBColor(red: 0.91, green: 0.42, blue: 0.17)
        ]

        for expected in cases {
            let hsv = HSVColor(rgb: expected)
            let roundTripped = hsv.rgb
            XCTAssertEqual(roundTripped.red, expected.red, accuracy: 0.000_1)
            XCTAssertEqual(roundTripped.green, expected.green, accuracy: 0.000_1)
            XCTAssertEqual(roundTripped.blue, expected.blue, accuracy: 0.000_1)
        }
    }

    func testClampsNonFiniteAndOutOfRangeInputs() {
        let nanColor = HSVColor(hue: .nan, saturation: .nan, brightness: .nan)
        XCTAssertEqual(nanColor, HSVColor(hue: 0, saturation: 0, brightness: 0))

        let highColor = HSVColor(hue: 2.5, saturation: 3.0, brightness: .infinity)
        XCTAssertEqual(highColor.hue, 1, accuracy: 0.000_1)
        XCTAssertEqual(highColor.saturation, 1, accuracy: 0.000_1)
        XCTAssertEqual(highColor.brightness, 0, accuracy: 0.000_1)

        let lowColor = HSVColor(hue: -0.5, saturation: -1, brightness: -0.2)
        XCTAssertEqual(lowColor, HSVColor(hue: 0, saturation: 0, brightness: 0))
    }

    func testWheelPointMapsCenterAndFourCardinalPoints() {
        let radius = 100.0
        let center = HSVColor.fromWheelPoint(CGPoint(x: 100, y: 100), radius: radius, brightness: 0.8)
        XCTAssertEqual(center.saturation, 0, accuracy: 0.000_1)
        XCTAssertEqual(center.brightness, 0.8, accuracy: 0.000_1)

        let east = HSVColor.fromWheelPoint(CGPoint(x: 200, y: 100), radius: radius, brightness: 1)
        XCTAssertEqual(east.hue, 0, accuracy: 0.000_1)
        XCTAssertEqual(east.saturation, 1, accuracy: 0.000_1)

        let south = HSVColor.fromWheelPoint(CGPoint(x: 100, y: 200), radius: radius, brightness: 1)
        XCTAssertEqual(south.hue, 0.25, accuracy: 0.000_1)
        XCTAssertEqual(south.saturation, 1, accuracy: 0.000_1)

        let west = HSVColor.fromWheelPoint(CGPoint(x: 0, y: 100), radius: radius, brightness: 1)
        XCTAssertEqual(west.hue, 0.5, accuracy: 0.000_1)
        XCTAssertEqual(west.saturation, 1, accuracy: 0.000_1)

        let north = HSVColor.fromWheelPoint(CGPoint(x: 100, y: 0), radius: radius, brightness: 1)
        XCTAssertEqual(north.hue, 0.75, accuracy: 0.000_1)
        XCTAssertEqual(north.saturation, 1, accuracy: 0.000_1)

        let farOutside = HSVColor.fromWheelPoint(CGPoint(x: 400, y: 100), radius: radius, brightness: 1)
        XCTAssertEqual(farOutside.saturation, 1, accuracy: 0.000_1)
    }

    func testKeyboardBrightnessAdjustmentClampsSafely() {
        let start = HSVColor(hue: 0.5, saturation: 0.8, brightness: 0.5)
        XCTAssertEqual(start.adjustingBrightness(by: 0.1).brightness, 0.6, accuracy: 0.000_1)
        XCTAssertEqual(start.adjustingBrightness(by: 1.0).brightness, 1, accuracy: 0.000_1)
        XCTAssertEqual(start.adjustingBrightness(by: -1.0).brightness, 0, accuracy: 0.000_1)
        XCTAssertEqual(start.adjustingBrightness(by: .nan).brightness, 0.5, accuracy: 0.000_1)
    }

    @MainActor
    func testVisualSettingsPanelResetColorsAndRendersCleanly() {
        var settings = AppSettings()
        settings.autoSyncColors = false
        settings.lyricTextOverride = LyromorphCore.RGBColor(red: 1, green: 0, blue: 0)
        settings.highlightOverride = LyromorphCore.RGBColor(red: 0, green: 1, blue: 0)
        settings.secondaryTextOverride = LyromorphCore.RGBColor(red: 0, green: 0, blue: 1)

        VisualSettingsPanel.resetColors(in: &settings)
        XCTAssertTrue(settings.autoSyncColors)
        XCTAssertNil(settings.lyricTextOverride)
        XCTAssertNil(settings.highlightOverride)
        XCTAssertNil(settings.secondaryTextOverride)

        let panel = VisualSettingsPanel(
            settings: .constant(settings),
            onTestLyrics: {},
            onAdvancedSettings: {}
        )
        let renderer = ImageRenderer(content: panel.frame(width: 340, height: 640))
        XCTAssertNotNil(renderer.cgImage)
    }
}
