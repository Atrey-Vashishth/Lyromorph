import XCTest
@testable import LyromorphVisuals
import LyromorphCore
import AppKit

final class ColorPaletteTests: XCTestCase {
    func testExtractsVibrantPaletteAndDarkBackground() throws {
        let image = NSBitmapImageRep(
            bitmapDataPlanes: nil,
            pixelsWide: 64,
            pixelsHigh: 64,
            bitsPerSample: 8,
            samplesPerPixel: 4,
            hasAlpha: true,
            isPlanar: false,
            colorSpaceName: .deviceRGB,
            bytesPerRow: 0,
            bitsPerPixel: 0
        )!
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: image)
        NSColor.red.setFill()
        NSRect(x: 0, y: 0, width: 32, height: 64).fill()
        NSColor.systemBlue.setFill()
        NSRect(x: 32, y: 0, width: 32, height: 32).fill()
        NSColor.systemPurple.setFill()
        NSRect(x: 32, y: 32, width: 32, height: 32).fill()
        NSGraphicsContext.restoreGraphicsState()
        let data = image.representation(using: .png, properties: [:])!

        let palette = try XCTUnwrap(ColorPaletteExtractor.extract(from: data))
        XCTAssertGreaterThan(palette.primary.saturation, 0.2)
        XCTAssertGreaterThan(palette.accent.saturation, 0.2)
        XCTAssertLessThan(palette.deepBackground.luminance, 0.15)
    }

    func testPaletteInterpolationCompletesIn1Point2Seconds() {
        let first = ColorPalette.fallback
        let second = ColorPalette(
            primary: RGBColor(red: 1, green: 0, blue: 0),
            secondary: RGBColor(red: 0, green: 1, blue: 0),
            accent: RGBColor(red: 0, green: 0, blue: 1),
            deepBackground: RGBColor(red: 0, green: 0, blue: 0)
        )
        let animation = PaletteInterpolator(from: first, to: second, startedAt: 10)
        XCTAssertEqual(animation.palette(at: 10.6).primary.red, 0.62, accuracy: 0.000_001)
        XCTAssertEqual(animation.palette(at: 11.2).primary.red, 1, accuracy: 0.000_001)
        XCTAssertEqual(animation.palette(at: 10, allowsMotion: false).primary.red, 1, accuracy: 0.000_001)
    }

    func testAutoSyncIgnoresOverridesAndManualModeAppliesThem() {
        let base = ColorPalette(
            primary: RGBColor(red: 0.2, green: 0.3, blue: 0.4),
            secondary: RGBColor(red: 0.5, green: 0.6, blue: 0.7),
            accent: RGBColor(red: 0.8, green: 0.2, blue: 0.9),
            deepBackground: RGBColor(red: 0.02, green: 0.03, blue: 0.04),
            highlight: RGBColor(red: 0.9, green: 0.8, blue: 0.1)
        )
        let lyricOverride = RGBColor(red: 1, green: 0.95, blue: 0.9)
        let highlightOverride = RGBColor(red: 0.1, green: 1, blue: 0.4)
        let secondaryOverride = RGBColor(red: 0.6, green: 0.7, blue: 1)

        let autoSynced = base.applyingOverrides(
            autoSync: true,
            lyricText: lyricOverride,
            highlight: highlightOverride,
            secondaryText: secondaryOverride
        )
        XCTAssertEqual(autoSynced, base)

        let manual = base.applyingOverrides(
            autoSync: false,
            lyricText: lyricOverride,
            highlight: highlightOverride,
            secondaryText: secondaryOverride
        )
        XCTAssertEqual(manual.primary, lyricOverride)
        XCTAssertEqual(manual.highlight, highlightOverride)
        XCTAssertEqual(manual.secondary, secondaryOverride)
        XCTAssertEqual(manual.accent, base.accent)
        XCTAssertEqual(manual.deepBackground, base.deepBackground)

        let resetEquivalent = base.applyingOverrides(
            autoSync: false,
            lyricText: nil,
            highlight: nil,
            secondaryText: nil
        )
        XCTAssertEqual(resetEquivalent, base)
    }
}

extension LyromorphCore.RGBColor {
    var saturation: Double {
        let maximum = max(red, green, blue)
        let minimum = min(red, green, blue)
        return maximum == 0 ? 0 : (maximum - minimum) / maximum
    }
    var luminance: Double { 0.2126 * red + 0.7152 * green + 0.0722 * blue }
}
