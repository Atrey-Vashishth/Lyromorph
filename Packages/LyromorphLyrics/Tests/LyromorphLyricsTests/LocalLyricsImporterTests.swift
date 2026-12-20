import Foundation
import Testing
import LyromorphCore
@testable import LyromorphLyrics

@Suite("Local lyrics import and cache offset preservation")
struct LocalLyricsImporterTests {
    private let sampleTrack = TrackMetadata(
        persistentID: "track-1",
        title: "Midnight Echo",
        artist: "Aurora Band",
        album: "Night Signals",
        duration: 180
    )

    @Test("Imports standard and enhanced LRC files with user-imported providerID")
    func importsLRCFormats() throws {
        let standard = """
        [00:01.00] First line here
        [00:04.50] Second line here
        """
        let stdLyrics = try LocalLyricsImporter.importText(standard, fileExtension: "lrc", track: sampleTrack)
        #expect(stdLyrics.providerID == LocalLyricsImporter.providerID)
        #expect(stdLyrics.quality == .lineInterpolated)
        #expect(stdLyrics.lines.count == 2)

        let enhanced = """
        [00:01.00]<00:01.00>Hello <00:01.50>world
        [00:04.00]<00:04.00>Stay <00:04.40>bright
        """
        let enhLyrics = try LocalLyricsImporter.importText(enhanced, fileExtension: "lrc", track: sampleTrack)
        #expect(enhLyrics.providerID == LocalLyricsImporter.providerID)
        #expect(enhLyrics.quality == .wordSynced)
        #expect(enhLyrics.lines.count == 2)
        #expect(enhLyrics.lines[0].words.count == 2)
    }

    @Test("Imports TTML files from URL with user-imported providerID")
    func importsTTMLFile() throws {
        let ttml = """
        <?xml version="1.0" encoding="UTF-8"?>
        <tt xmlns="http://www.w3.org/ns/ttml">
          <body>
            <div>
              <p begin="00:00:01.000" end="00:00:03.000">
                <span begin="00:00:01.000" end="00:00:02.000">Starlight</span>
                <span begin="00:00:02.000" end="00:00:03.000">falling</span>
              </p>
            </div>
          </body>
        </tt>
        """
        let tempURL = FileManager.default.temporaryDirectory
            .appending(path: "lyromorph-import-\(UUID().uuidString).ttml")
        defer { try? FileManager.default.removeItem(at: tempURL) }
        try Data(ttml.utf8).write(to: tempURL)

        let imported = try LocalLyricsImporter.importFile(at: tempURL, track: sampleTrack)
        #expect(imported.providerID == "user-imported")
        #expect(imported.quality == .wordSynced)
        #expect(imported.lines.count == 1)
    }

    @Test("Throws LocalLyricsImportError for unsupported, empty, or unparseable input")
    func rejectsInvalidInputs() {
        #expect(throws: LocalLyricsImportError.unsupportedFormat("txt")) {
            _ = try LocalLyricsImporter.importText("hello", fileExtension: "txt", track: sampleTrack)
        }
        #expect(throws: LocalLyricsImportError.emptyContent) {
            _ = try LocalLyricsImporter.importText("   \n  ", fileExtension: "lrc", track: sampleTrack)
        }
        var caughtUnparseable = false
        do {
            _ = try LocalLyricsImporter.importText("<broken", fileExtension: "ttml", track: sampleTrack)
        } catch LocalLyricsImportError.unparseable {
            caughtUnparseable = true
        } catch {
            Issue.record("Unexpected error: \(error)")
        }
        #expect(caughtUnparseable)
    }

    @Test("LyricsCoordinator never overwrites user-imported lyrics even with higher-priority providers")
    func coordinatorRespectsUserImportedPriority() {
        let appleProvider = LocalImportStubLyricsProvider(id: "apple-ttml", priority: 200, lyrics: nil)
        let lrclibProvider = LocalImportStubLyricsProvider(id: "lrclib", priority: 100, lyrics: nil)
        let coordinator = LyricsCoordinator(providers: [appleProvider, lrclibProvider])

        let userLyrics = TimedTrackLyrics(
            lines: [TimedLine(words: [TimedWord(text: "Mine", start: 0, end: 1)])],
            quality: .lineInterpolated,
            providerID: LocalLyricsImporter.providerID
        )
        #expect(coordinator.shouldRefresh(cachedLyrics: userLyrics) == false)

        let lrclibLyrics = TimedTrackLyrics(
            lines: [TimedLine(words: [TimedWord(text: "Remote", start: 0, end: 1)])],
            quality: .lineInterpolated,
            providerID: "lrclib"
        )
        #expect(coordinator.shouldRefresh(cachedLyrics: lrclibLyrics) == true)
    }

    @Test("TrackPipeline preserves lyricTimingOffset across enrichment upgrades")
    func pipelinePreservesTimingOffset() async throws {
        let cache = LocalImportMemoryCacheStore()
        let initialLyrics = TimedTrackLyrics(
            lines: [TimedLine(words: [TimedWord(text: "Hello", start: 1, end: 2)])],
            quality: .lineInterpolated,
            providerID: LocalLyricsImporter.providerID
        )
        let initialData = CachedTrackData(
            lyrics: initialLyrics,
            enrichment: TrackEnrichment(cues: [], providerID: "local-rules"),
            lyricTimingOffset: -0.35
        )
        try await cache.save(initialData, for: sampleTrack)

        let llmEnrichment = LocalImportStubEnrichmentProvider(
            id: "llm",
            result: TrackEnrichment(cues: [EnrichedCue(lineIndex: 0, emoji: "✨")], providerID: "llm")
        )
        let pipeline = TrackPipeline(
            lyricsCoordinator: LyricsCoordinator(providers: [LocalImportStubLyricsProvider(id: "apple-ttml", priority: 200, lyrics: nil)]),
            enrichmentProviders: [llmEnrichment],
            cache: cache
        )

        let observer = Task<[CachedTrackData], Never> {
            var collected: [CachedTrackData] = []
            for await event in pipeline.events {
                if case .completed(_, let data) = event {
                    collected.append(data)
                    if data.enrichment.providerID == "llm" { break }
                }
            }
            return collected
        }

        await pipeline.start(for: sampleTrack)
        let completedEvents = await observer.value
        await pipeline.stop()

        let upgraded = completedEvents.last
        #expect(upgraded?.enrichment.providerID == "llm")
        #expect(upgraded?.lyrics.providerID == LocalLyricsImporter.providerID)
        #expect(abs((upgraded?.lyricTimingOffset ?? 0) - (-0.35)) < 0.0001)
    }
}

private struct LocalImportStubLyricsProvider: LyricsProvider {
    let id: String
    let priority: Int
    let lyrics: TimedTrackLyrics?

    func lyrics(for track: TrackMetadata) async throws -> TimedTrackLyrics? {
        lyrics
    }
}

private struct LocalImportStubEnrichmentProvider: EnrichmentProvider {
    let id: String
    let result: TrackEnrichment

    func enrich(track: TrackMetadata, lyrics: TimedTrackLyrics) async throws -> TrackEnrichment {
        result
    }
}

private actor LocalImportMemoryCacheStore: TrackCacheStore {
    private var storage: [String: CachedTrackData] = [:]

    func load(for track: TrackMetadata) throws -> CachedTrackData? {
        storage[track.persistentID]
    }

    func save(_ data: CachedTrackData, for track: TrackMetadata) throws {
        storage[track.persistentID] = data
    }

    func clear() throws {
        storage.removeAll()
    }
}
