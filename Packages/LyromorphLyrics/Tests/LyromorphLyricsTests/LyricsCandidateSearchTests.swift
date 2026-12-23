import Foundation
import Testing
@testable import LyromorphLyrics
import LyromorphCore

@Suite("LRCLIB lyrics candidate search")
struct LyricsCandidateSearchTests {
    @Test("buildCandidates deduplicates, prioritizes synced over plain, and orders by duration")
    func buildCandidatesRanking() {
        let track = TrackMetadata(
            persistentID: "T1",
            title: "Test Song",
            artist: "Artist",
            album: "Album",
            duration: 180
        )
        let records: [LRCLIBRecord] = [
            LRCLIBRecord(id: 1, trackName: "Test Song", artistName: "Artist", albumName: "Album", duration: 180, instrumental: false, plainLyrics: "Hello world", syncedLyrics: nil),
            LRCLIBRecord(id: 2, trackName: "Test Song", artistName: "Artist", albumName: "Far", duration: 240, instrumental: false, plainLyrics: nil, syncedLyrics: "[00:05.00]Hello world far"),
            LRCLIBRecord(id: 3, trackName: "Test Song", artistName: "Artist", albumName: "Exact", duration: 181, instrumental: false, plainLyrics: nil, syncedLyrics: "[00:01.00]Hello world exact"),
            LRCLIBRecord(id: 4, trackName: "Test Song", artistName: "Artist", albumName: "Dup", duration: 181, instrumental: false, plainLyrics: nil, syncedLyrics: "[00:01.00]Hello world exact")
        ]
        let candidates = LRCLIBProvider.buildCandidates(from: records, track: track)
        #expect(candidates.count == 3)
        #expect(candidates[0].album == "Exact")
        #expect(candidates[1].album == "Far")
        #expect(candidates[2].quality == .unsynced)
    }

    @Test("primaryArtist extracts leading artist for multi-artist credits")
    func primaryArtistExtraction() {
        #expect(LRCLIBProvider.primaryArtist(from: "Arpit Bala, A.O.D. & Angad Virk") == "Arpit Bala")
        #expect(LRCLIBProvider.primaryArtist(from: "Frank Ocean") == "Frank Ocean")
    }
}
