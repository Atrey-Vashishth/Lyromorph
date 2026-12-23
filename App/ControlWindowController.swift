import AppKit
import SwiftUI
import LyromorphCore
import LyromorphVisuals

@MainActor
final class ControlWindowController: NSObject, NSWindowDelegate {
    private weak var model: AppModel?
    private(set) var window: NSWindow?

    var isHostingPlayer: Bool {
        window?.contentViewController is NSHostingController<ControlWindowRootView>
    }

    init(model: AppModel) {
        self.model = model
        super.init()
    }

    func show() {
        guard let model else {
            window = nil
            return
        }
        if let window {
            window.level = model.settings.miniPlayer.floatPlayerWindowOnTop ? .floating : .normal
            window.makeKeyAndOrderFront(nil)
            NSApp.activate(ignoringOtherApps: true)
            return
        }

        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 400, height: 600),
            styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        window.title = "Lyromorph"
        window.titleVisibility = .hidden
        window.titlebarAppearsTransparent = true
        window.isMovableByWindowBackground = true
        window.backgroundColor = NSColor(calibratedRed: 0.04, green: 0.04, blue: 0.042, alpha: 1)
        window.appearance = NSAppearance(named: .darkAqua)
        window.level = model.settings.miniPlayer.floatPlayerWindowOnTop ? .floating : .normal
        window.contentMinSize = NSSize(width: 360, height: 520)
        window.contentViewController = NSHostingController(rootView: ControlWindowRootView(model: model))
        window.delegate = self
        window.isReleasedWhenClosed = false
        self.window = window
        window.center()
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    func setFloatOnTop(_ enabled: Bool) {
        window?.level = enabled ? .floating : .normal
    }

    func windowWillClose(_ notification: Notification) {
        guard let closingWindow = notification.object as? NSWindow, closingWindow === window else { return }
        window = nil
        model?.setPlayerWindowVisible(false)
    }
}

private enum ControlWindowSheet: String, Identifiable {
    case onboarding
    case license
    case updateCheck
    case quickSwitcher
    case lyricCardExporter
    case lyricsVersionPicker
    case lyricJournal
    case tapToTimeEditor

    var id: String { rawValue }
}

private struct ControlWindowRootView: View {
    let model: AppModel

    private var activeSheet: Binding<ControlWindowSheet?> {
        Binding(
            get: {
                if model.showingOnboarding { return .onboarding }
                if model.showingLicense { return .license }
                if model.showingUpdateCheck { return .updateCheck }
                if model.showingQuickSwitcher { return .quickSwitcher }
                if model.showingLyricCardExporter { return .lyricCardExporter }
                if model.showingLyricsVersionPicker { return .lyricsVersionPicker }
                if model.showingLyricJournal { return .lyricJournal }
                if model.showingTapToTimeEditor { return .tapToTimeEditor }
                return nil
            },
            set: { newValue in
                model.showingOnboarding = newValue == .onboarding
                model.showingLicense = newValue == .license
                model.showingUpdateCheck = newValue == .updateCheck
                model.showingQuickSwitcher = newValue == .quickSwitcher
                model.showingLyricCardExporter = newValue == .lyricCardExporter
                if newValue != .lyricCardExporter {
                    model.cardExportOverrideQuote = nil
                }
                model.showingLyricsVersionPicker = newValue == .lyricsVersionPicker
                model.showingLyricJournal = newValue == .lyricJournal
                model.showingTapToTimeEditor = newValue == .tapToTimeEditor
            }
        )
    }

    var body: some View {
        PlayerView(model: model)
            .sheet(item: activeSheet) { sheet in
                switch sheet {
                case .onboarding:
                    OnboardingView(model: model)
                case .license:
                    LicenseSheetView { model.showingLicense = false }
                case .updateCheck:
                    UpdateCheckSheetView(model: model) { model.showingUpdateCheck = false }
                case .quickSwitcher:
                    QuickSwitcherView(
                        profiles: model.allSceneProfiles,
                        activeTheme: model.settings.selectedTheme,
                        onSelectProfile: { model.applySceneProfile($0) },
                        onSelectTheme: { model.settings.selectedTheme = $0 },
                        onDismiss: { model.showingQuickSwitcher = false }
                    )
                case .lyricCardExporter:
                    let currentFrame = model.frameState(for: CGSize(width: 800, height: 600))
                    let quote = model.cardExportOverrideQuote
                    let isSameTrack = quote == nil || quote?.trackID == currentFrame.playback.track?.persistentID
                    let cardTrack: TrackMetadata? = quote.map {
                        TrackMetadata(
                            persistentID: $0.trackID,
                            title: $0.trackTitle,
                            artist: $0.artist,
                            album: $0.album,
                            duration: isSameTrack ? (currentFrame.playback.track?.duration ?? 0) : 0,
                            artworkData: isSameTrack ? currentFrame.playback.track?.artworkData : nil
                        )
                    } ?? currentFrame.playback.track
                    let cardPalette = isSameTrack ? currentFrame.resolvedArtworkPalette : .neutral
                    let activeLineIdx = currentFrame.lyrics.flatMap { LyricsTimeline.activeLine(in: $0, at: currentFrame.playback.position) }
                    LyricCardExportSheet(
                        track: cardTrack,
                        lyrics: isSameTrack ? currentFrame.lyrics : nil,
                        palette: cardPalette,
                        typography: model.settings.typography,
                        initialSelectedLineIndex: isSameTrack ? activeLineIdx : nil,
                        overrideLines: quote.map { [$0.text] },
                        onDismiss: {
                            model.cardExportOverrideQuote = nil
                            model.showingLyricCardExporter = false
                        }
                    )
                case .lyricsVersionPicker:
                    LyricsVersionPickerView(
                        trackTitle: model.playback.track?.title ?? "Current Track",
                        candidates: model.alternateLyricsCandidates,
                        isLoading: model.isLoadingAlternateLyrics,
                        currentProviderID: model.frameState.lyrics?.providerID,
                        onSelect: { candidate in
                            Task { await model.selectLyricsCandidate(candidate) }
                        },
                        onRefresh: {
                            Task { await model.fetchAlternateLyricsCandidates() }
                        },
                        onDismiss: { model.showingLyricsVersionPicker = false }
                    )
                case .lyricJournal:
                    LyricJournalView(
                        quotes: model.savedQuotes,
                        history: model.listeningHistory,
                        currentTrackID: model.playback.track?.persistentID,
                        onSeek: { position in
                            model.transportActions().seek(position)
                            model.showingLyricJournal = false
                        },
                        onExportQuote: { quote in
                            model.exportQuoteAsCard(quote)
                        },
                        onDeleteQuote: { id in
                            model.deleteSavedQuote(id: id)
                        },
                        onClearHistory: {
                            model.clearListeningHistory()
                        },
                        onDismiss: { model.showingLyricJournal = false }
                    )
                case .tapToTimeEditor:
                    let currentFrame = model.frameState(for: CGSize(width: 800, height: 600))
                    TapToTimeEditorView(
                        trackTitle: currentFrame.playback.track?.title ?? "No Active Track",
                        trackDuration: currentFrame.playback.duration,
                        initialLines: currentFrame.lyrics?.lines.map(\.text) ?? [],
                        currentPosition: { model.playback.position },
                        isPlaying: model.isPlaying,
                        hasActiveTrack: currentFrame.playback.track != nil,
                        onSeek: { position in model.transportActions().seek(position) },
                        onTogglePlayPause: { model.transportActions().playPause() },
                        onSave: { timed in
                            Task { await model.saveTapToTimeLyrics(timed) }
                        },
                        onDismiss: { model.showingTapToTimeEditor = false }
                    )
                }
            }
    }
}
