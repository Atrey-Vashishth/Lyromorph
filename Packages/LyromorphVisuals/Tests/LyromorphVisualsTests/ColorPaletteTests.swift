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

    func testMonochromeWhiteBlackCoverExtractsNeutralPalette() throws {
        let data = makeSolidOrSplitPNG {
            NSColor(white: 0.92, alpha: 1).setFill()
            NSRect(x: 0, y: 0, width: 64, height: 64).fill()
            NSColor(white: 0.1, alpha: 1).setFill()
            NSRect(x: 20, y: 20, width: 24, height: 16).fill()
        }
        let palette = try XCTUnwrap(ColorPaletteExtractor.extract(from: data))
        XCTAssertNotEqual(palette, .fallback)
        XCTAssertLessThan(palette.primary.saturation, 0.12)
        XCTAssertLessThan(palette.secondary.saturation, 0.12)
        XCTAssertLessThan(palette.accent.saturation, 0.12)
        XCTAssertLessThan(palette.deepBackground.luminance, 0.10)
        XCTAssertLessThan(abs(palette.primary.blue - palette.primary.red), 0.05)
    }

    func testDarkMonochromeCoverExtractsDarkNeutralTones() throws {
        let data = makeSolidOrSplitPNG {
            NSColor(white: 0.06, alpha: 1).setFill()
            NSRect(x: 0, y: 0, width: 64, height: 64).fill()
            NSColor(white: 0.22, alpha: 1).setFill()
            NSRect(x: 16, y: 16, width: 32, height: 32).fill()
        }
        let palette = try XCTUnwrap(ColorPaletteExtractor.extract(from: data))
        XCTAssertNotEqual(palette, .fallback)
        XCTAssertLessThan(palette.primary.saturation, 0.12)
        XCTAssertLessThan(palette.primary.luminance, 0.55)
        XCTAssertLessThan(palette.deepBackground.luminance, 0.05)
    }

    func testSingleHueWarmCoverAvoidsChannelSwizzle() throws {
        let data = makeSolidOrSplitPNG {
            NSColor(srgbRed: 0.88, green: 0.28, blue: 0.12, alpha: 1).setFill()
            NSRect(x: 0, y: 0, width: 64, height: 64).fill()
        }
        let palette = try XCTUnwrap(ColorPaletteExtractor.extract(from: data))
        XCTAssertGreaterThan(palette.primary.red, palette.primary.blue)
        XCTAssertGreaterThan(palette.secondary.red, palette.secondary.blue)
        XCTAssertGreaterThan(palette.accent.red, palette.accent.blue)
    }

    func testMutedWarmSepiaCoverDoesNotFallBackToBlue() throws {
        let data = makeSolidOrSplitPNG {
            // HSV saturation ~ 0.14
            NSColor(srgbRed: 0.62, green: 0.56, blue: 0.53, alpha: 1).setFill()
            NSRect(x: 0, y: 0, width: 64, height: 64).fill()
        }
        let palette = try XCTUnwrap(ColorPaletteExtractor.extract(from: data))
        XCTAssertNotEqual(palette, .fallback)
        XCTAssertGreaterThan(palette.primary.red, palette.primary.blue)
        XCTAssertGreaterThan(palette.accent.red, palette.accent.blue)
    }

    @MainActor
    func testEdgeGlowDynamicModeIgnoresManualTextOverrides() {
        let artworkPalette = ColorPalette(
            primary: LyromorphCore.RGBColor(red: 0.82, green: 0.82, blue: 0.84),
            secondary: LyromorphCore.RGBColor(red: 0.45, green: 0.45, blue: 0.47),
            accent: LyromorphCore.RGBColor(red: 0.94, green: 0.94, blue: 0.96),
            deepBackground: LyromorphCore.RGBColor(red: 0.04, green: 0.04, blue: 0.042)
        )
        let manualTextPalette = artworkPalette.applyingOverrides(
            autoSync: false,
            lyricText: LyromorphCore.RGBColor(red: 0.95, green: 0.1, blue: 0.55),
            highlight: LyromorphCore.RGBColor(red: 0.95, green: 0.75, blue: 0.0),
            secondaryText: LyromorphCore.RGBColor(red: 0.8, green: 0.03, blue: 0.17)
        )
        let state = VisualizerFrameState(
            playback: .stopped,
            audio: .zero,
            palette: manualTextPalette,
            artworkPalette: artworkPalette,
            edgeGlow: EdgeGlowConfig(isEnabled: true, colorMode: .dynamicAlbumArt),
            viewport: ViewportSize(width: 800, height: 600)
        )
        let colors = MetalEdgeGlowView.resolvedColors(for: state)
        XCTAssertEqual(colors, [artworkPalette.primary, artworkPalette.secondary, artworkPalette.accent, artworkPalette.primary])
    }

    func testPaletteInterpolatorReportsCompletion() {
        let animation = PaletteInterpolator(from: .neutral, to: .fallback, startedAt: 10)
        XCTAssertFalse(animation.isFinished(at: 10.5))
        XCTAssertTrue(animation.isFinished(at: 11.2))
        XCTAssertTrue(animation.isFinished(at: 10.0, allowsMotion: false))
    }

    @MainActor
    func testArtworkBlurredBackdropAndFontCacheWork() throws {
        let data = makeSolidOrSplitPNG {
            NSColor.systemRed.setFill()
            NSRect(x: 0, y: 0, width: 64, height: 64).fill()
        }
        let track = TrackMetadata(
            persistentID: "cache-test-track",
            title: "Test",
            artist: "Artist",
            album: "Album",
            duration: 120,
            artworkData: data
        )
        let first = try XCTUnwrap(ArtworkImageCache.blurredBackdrop(for: track))
        let second = try XCTUnwrap(ArtworkImageCache.blurredBackdrop(for: track))
        XCTAssertTrue(first === second)

        let fontA = TypographyResolver.fittedFont(points: 28, weight: .semibold, choice: .didot)
        let fontB = TypographyResolver.fittedFont(points: 28, weight: .semibold, choice: .didot)
        XCTAssertEqual(fontA, fontB)
    }

    func testSaturatedBlueCoverMaintainsAccessibleHighlightLuminance() throws {
        let data = makeSolidOrSplitPNG {
            NSColor(srgbRed: 0.05, green: 0.12, blue: 0.92, alpha: 1).setFill()
            NSRect(x: 0, y: 0, width: 64, height: 64).fill()
        }
        let palette = try XCTUnwrap(ColorPaletteExtractor.extract(from: data))
        XCTAssertGreaterThanOrEqual(palette.highlight.luminance, 0.54)
    }

    private func makeSolidOrSplitPNG(_ draw: () -> Void) -> Data {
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
        draw()
        NSGraphicsContext.restoreGraphicsState()
        return image.representation(using: .png, properties: [:])!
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
