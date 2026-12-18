import Foundation

enum PlayerViewMode: Hashable {
    case card
    case immersive
    case lyrics
}

struct PlayerPresentationState: Hashable {
    private(set) var mode: PlayerViewMode
    private var nonLyricsMode: PlayerViewMode = .card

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
}
