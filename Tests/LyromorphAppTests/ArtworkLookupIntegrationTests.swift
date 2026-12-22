import AppKit
import XCTest
@testable import Lyromorph
import LyromorphCore
import LyromorphMusicBridge

@MainActor
final class ArtworkLookupIntegrationTests: XCTestCase {
    func testAppModelResolvesMissingStreamingArtworkAndExtractsPalette() async throws {
        _ = NSApplication.shared
        let root = FileManager.default.temporaryDirectory.appending(path: "LyromorphArtLookup-\(UUID().uuidString)", directoryHint: .isDirectory)
        defer { try? FileManager.default.removeItem(at: root) }

        let artworkData = try makeCrimsonPNG()
        let stubLookup = StubArtworkLookup(data: artworkData)
        let streamingTrack = TrackMetadata(
            persistentID: "STREAM-CHAMPAKALI",
            title: "Champakali",
            artist: "Arpit Bala, Natiq, toorjo dey & Angad Virk",
            album: "Keychain Laalu",
            duration: 135.3,
            artworkData: nil
        )
        let scripting = PermissionScripting()
        _ = await scripting.requestPermission()
        await scripting.setTrack(streamingTrack)
        let coordinator = MusicPlaybackCoordinator(scripting: scripting)
        let suiteName = "LyromorphArtworkLookupTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let model = AppModel(
            defaults: defaults,
            legacyDefaults: nil,
            musicCoordinator: coordinator,
            artworkLookup: stubLookup,
            cacheDirectory: root.appending(path: "Lyromorph/Cache", directoryHint: .isDirectory),
            legacyCacheDirectory: root.appending(path: "Lumina/Cache", directoryHint: .isDirectory)
        )
        await model.start()
        defer {
            model.controlWindow.window?.close()
        }

        let deadline = ContinuousClock.now + .seconds(3)
        while ContinuousClock.now < deadline {
            if model.playback.track?.artworkData == artworkData {
                let artPalette = model.frameState(for: CGSize(width: 800, height: 600)).resolvedArtworkPalette
                if artPalette.primary.red > artPalette.primary.blue + 0.25 {
                    break
                }
            }
            try await Task.sleep(for: .milliseconds(25))
        }

        let resolvedTrack = model.playback.track
        XCTAssertEqual(resolvedTrack?.persistentID, streamingTrack.persistentID)
        XCTAssertEqual(resolvedTrack?.artworkData, artworkData)
        let calls = await stubLookup.callCount
        XCTAssertGreaterThanOrEqual(calls, 1)

        let artPalette = model.frameState(for: CGSize(width: 800, height: 600)).resolvedArtworkPalette
        XCTAssertGreaterThan(artPalette.primary.red, artPalette.primary.blue + 0.25)

        await model.stop()
        model.controlWindow.window?.close()
    }

    private func makeCrimsonPNG() throws -> Data {
        let rep = try XCTUnwrap(NSBitmapImageRep(
            bitmapDataPlanes: nil,
            pixelsWide: 32,
            pixelsHigh: 32,
            bitsPerSample: 8,
            samplesPerPixel: 4,
            hasAlpha: true,
            isPlanar: false,
            colorSpaceName: .deviceRGB,
            bytesPerRow: 0,
            bitsPerPixel: 0
        ))
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
        NSColor(srgbRed: 0.85, green: 0.16, blue: 0.18, alpha: 1).setFill()
        NSRect(x: 0, y: 0, width: 32, height: 32).fill()
        NSGraphicsContext.restoreGraphicsState()
        return try XCTUnwrap(rep.representation(using: .png, properties: [:]))
    }
}

private actor StubArtworkLookup: ArtworkLookup {
    private let data: Data?
    private(set) var callCount = 0

    init(data: Data?) {
        self.data = data
    }

    func fetchArtwork(for track: TrackMetadata) async -> Data? {
        callCount += 1
        return data
    }
}
