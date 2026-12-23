import Foundation

enum PlayerViewMode: Hashable {
    case card
    case immersive
    case lyrics
}

struct PlayerPresentationState: Hashable {
    private(set) var mode: PlayerViewMode
    private(set) var isPreviewing = false
    private var nonLyricsMode: PlayerViewMode = .card
    private var previewReturnMode: PlayerViewMode?

    init(mode: PlayerViewMode = .card) {
        self.mode = mode
        if mode != .lyrics {
            nonLyricsMode = mode
        }
    }

    mutating func showCard() {
        mode = .card
        nonLyricsMode = .card
    }

    mutating func showImmersive() {
        mode = .immersive
        nonLyricsMode = .immersive
    }

    mutating func showLyrics() {
        if mode != .lyrics {
            nonLyricsMode = mode
        }
        mode = .lyrics
    }

    mutating func toggleImmersive() {
        switch mode {
        case .card:
            mode = .immersive
            nonLyricsMode = .immersive
        case .immersive, .lyrics:
            mode = .card
            nonLyricsMode = .card
        }
    }

    mutating func toggleLyrics() {
        if mode == .lyrics {
            mode = nonLyricsMode
        } else {
            nonLyricsMode = mode
            mode = .lyrics
        }
    }

    mutating func startPreview() {
        guard !isPreviewing else { return }
        previewReturnMode = mode
        isPreviewing = true
        mode = .lyrics
    }

    mutating func stopPreview() {
        guard isPreviewing else { return }
        mode = previewReturnMode ?? nonLyricsMode
        previewReturnMode = nil
        isPreviewing = false
    }
}
