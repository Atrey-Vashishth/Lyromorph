import AppKit
import Foundation
import Observation
import QuartzCore
import SwiftUI
import LyromorphCore
import LyromorphMusicBridge
import LyromorphAudio
import LyromorphLyrics
import LyromorphVisuals

@MainActor
@Observable
final class AppModel {
    @ObservationIgnored let musicCoordinator: MusicPlaybackCoordinator
    @ObservationIgnored private let multiSourceScripting: MultiSourceMusicScripting?
    @ObservationIgnored private let artworkLookup: (any ArtworkLookup)?
    @ObservationIgnored private let launchAtLoginManager: any LaunchAtLoginManaging
    @ObservationIgnored let audioEngine: AudioAnalysisEngine
    @ObservationIgnored let displaySleep: DisplaySleepController
    @ObservationIgnored let updateChecker: UpdateChecker
    @ObservationIgnored private let powerStateMonitor: PowerStateMonitor
    @ObservationIgnored private let cache: DiskTrackCacheStore
    @ObservationIgnored private let journalStore: LyricJournalStore
    @ObservationIgnored private let secrets: KeychainSecretsStore
    @ObservationIgnored private var pipeline: TrackPipeline
    @ObservationIgnored private var lyricsCoordinator: LyricsCoordinator
    @ObservationIgnored private let defaults: UserDefaults

    @ObservationIgnored private(set) lazy var displays = DisplayOrchestrator(model: self)
    @ObservationIgnored private(set) lazy var controlWindow = ControlWindowController(model: self)
    @ObservationIgnored private(set) lazy var floatingLyricsWindow = FloatingLyricsWindowController(model: self)
    @ObservationIgnored private(set) lazy var miniPlayerWindow = MiniPlayerWindowController(model: self)
    @ObservationIgnored private(set) lazy var desktopWallpaperWindow = DesktopWallpaperWindowController(model: self)
    @ObservationIgnored private(set) lazy var trackToastWindow = TrackToastWindowController()
    @ObservationIgnored private(set) lazy var idleScreensaver = IdleScreensaverManager(model: self)
    @ObservationIgnored private(set) lazy var globalShortcut = GlobalShortcutController()
    @ObservationIgnored private var deepLinkHandler: DeepLinkEventHandler?

    var settings: AppSettings {
        didSet {
            persistSettings()
            if oldValue.appleTTMLProviderEnabled != settings.appleTTMLProviderEnabled ||
                oldValue.llmEnrichmentEnabled != settings.llmEnrichmentEnabled ||
                oldValue.contextualLocationCardsEnabled != settings.contextualLocationCardsEnabled {
                rebuildProviders()
            }
            if oldValue.showDockIcon != settings.showDockIcon {
                NSApp.setActivationPolicy(settings.showDockIcon ? .regular : .accessory)
            }
            if oldValue.globalShortcut != settings.globalShortcut {
                globalShortcut.update(shortcut: settings.globalShortcut) { [weak self] in
                    self?.toggleDedicatedDisplay()
                }
            }
            if oldValue.keepAwakeDuringPlayback != settings.keepAwakeDuringPlayback {
                updateDisplaySleepAssertion()
            }
            if lifecycle == .screensaverActive,
               !settings.screensaverPlayerEnabled,
               !settings.showsClock {
                displays.dismissScreensaver()
            }
            if oldValue.nonLockscreenVisibility != settings.nonLockscreenVisibility {
                handleNonLockscreenVisibilityChange(enabled: settings.nonLockscreenVisibility)
            }
            if oldValue.backdropMode != settings.backdropMode {
                let synced: BackgroundMode = settings.backdropMode == .pureBlack
                    ? .pureBlack
                    : (settings.backgroundMode == .pureBlack ? .ambientMesh : settings.backgroundMode)
                if settings.backgroundMode != synced {
                    settings.backgroundMode = synced
                }
            }
            if oldValue.audioGain != settings.audioGain {
                frameState.audio = settings.audioGain.apply(to: lastRawAudioSnapshot)
            }
            if oldValue.showMenuBarLyricTicker != settings.showMenuBarLyricTicker ||
                oldValue.floatingLyrics.isEnabled != settings.floatingLyrics.isEnabled ||
                oldValue.miniPlayer.isEnabled != settings.miniPlayer.isEnabled ||
                oldValue.desktopWallpaper.isEnabled != settings.desktopWallpaper.isEnabled ||
                oldValue.notificationToast.showMenuBarWaveform != settings.notificationToast.showMenuBarWaveform {
                syncLiveActivity()
            }
            if oldValue.desktopWallpaper != settings.desktopWallpaper {
                if hasStarted && settings.desktopWallpaper.isEnabled && !hadHiddenForPause {
                    desktopWallpaperWindow.sync(with: settings.desktopWallpaper, isPlaying: isPlaying)
                } else if !settings.desktopWallpaper.isEnabled || !hasStarted {
                    desktopWallpaperWindow.hideAll()
                }
            }
            if oldValue.themeRotation != settings.themeRotation {
                themeRotationEngine.reset(
                    currentTheme: settings.selectedTheme,
                    config: settings.themeRotation,
                    now: CACurrentMediaTime()
                )
            }
            if oldValue.floatingLyrics != settings.floatingLyrics {
                if !settings.floatingLyrics.isEnabled || !hasStarted {
                    floatingLyricsWindow.hide()
                } else if !hadHiddenForPause {
                    floatingLyricsWindow.sync(with: settings.floatingLyrics)
                }
            }
            if oldValue.miniPlayer != settings.miniPlayer {
                if oldValue.miniPlayer.floatPlayerWindowOnTop != settings.miniPlayer.floatPlayerWindowOnTop {
                    controlWindow.setFloatOnTop(settings.miniPlayer.floatPlayerWindowOnTop)
                }
                if !settings.miniPlayer.isEnabled || !hasStarted {
                    miniPlayerWindow.hide()
                } else if !hadHiddenForPause && (oldValue.miniPlayer.isEnabled != settings.miniPlayer.isEnabled || oldValue.miniPlayer.pinBesideNotch != settings.miniPlayer.pinBesideNotch) {
                    miniPlayerWindow.sync(with: settings.miniPlayer)
                }
            }
            if oldValue.autoHideWhenPausedSeconds != settings.autoHideWhenPausedSeconds,
               settings.autoHideWhenPausedSeconds == 0,
               hadHiddenForPause {
                restoreOverlaysAfterPause()
            }
            if !isUpdatingDisplayAssignment,
               (oldValue.selectedTheme != settings.selectedTheme || oldValue.backgroundMode != settings.backgroundMode),
               var config = settings.displayConfiguration {
                let mainID = displays.connectedDisplays().first(where: \.isMain)?.id
                config.mirroredAssignment.theme = settings.selectedTheme
                config.mirroredAssignment.backgroundMode = settings.backgroundMode
                for (id, var assignment) in config.independentAssignments {
                    var changed = false
                    if oldValue.selectedTheme != settings.selectedTheme,
                       (id == mainID || assignment.theme == oldValue.selectedTheme) {
                        assignment.theme = settings.selectedTheme
                        changed = true
                    }
                    if oldValue.backgroundMode != settings.backgroundMode,
                       (id == mainID || assignment.backgroundMode == oldValue.backgroundMode) {
                        assignment.backgroundMode = settings.backgroundMode
                        changed = true
                    }
                    if changed {
                        config.independentAssignments[id] = assignment
                    }
                }
                isUpdatingDisplayAssignment = true
                settings.displayConfiguration = config
                isUpdatingDisplayAssignment = false
            }
            if oldValue.playbackSource != settings.playbackSource, let multi = multiSourceScripting {
                let pref = settings.playbackSource
                Task { [weak self] in
                    await multi.setPreference(pref)
                    guard let self else { return }
                    self.automationPermission = await self.musicCoordinator.automationPermission()
                    await self.musicCoordinator.engine.refresh()
                }
            }
            if !isReconcilingLaunchAtLogin, oldValue.launchAtLogin != settings.launchAtLogin {
                do {
                    try launchAtLoginManager.setEnabled(settings.launchAtLogin)
                    launchAtLoginError = nil
                } catch {
                    launchAtLoginError = error.localizedDescription
                    isReconcilingLaunchAtLogin = true
                    settings.launchAtLogin = oldValue.launchAtLogin
                    isReconcilingLaunchAtLogin = false
                }
            }
            if oldValue.showLyricTranslation != settings.showLyricTranslation, !settings.showLyricTranslation {
                translatedLines = [:]
                translationStatus = ""
            }
            if oldValue.translationTargetLanguage != settings.translationTargetLanguage {
                translatedLines = [:]
                translationStatus = ""
            }
            if oldValue.autoThemeByEnergy != settings.autoThemeByEnergy {
                vibeSelector.reset()
            }
        }
    }
    private(set) var frameState: VisualizerFrameState
    private(set) var lifecycle: WindowLifecycleState = .menuBarIdle
    private(set) var isVisible = false
    private(set) var isPlayerWindowVisible = false
    var automationPermission: PermissionStatus = .unknown
    var audioPermission: AudioCapturePermissionStatus = .unknown
    var appleTokenNeedsRefresh = false
    var connectionTestStatus = ""
    var hybridCredentialError: String?
    var isTestingHybridConnection = false
    var isSavingHybridCredentials = false
    var systemReduceMotion = false
    var showingOnboarding = false
    var showingGlowSettings = false
    var showingLicense = false
    var showingUpdateCheck = false
    var showingQuickSwitcher = false
    var showingLyricCardExporter = false
    var showingLyricsVersionPicker = false
    var showingLyricJournal = false
    var showingTapToTimeEditor = false
    var cardExportOverrideQuote: SavedLyricQuote?
    var menuBarWaveformLevels: [Double] = [0.25, 0.55, 0.35, 0.45]
    var bookmarkFeedback = ""
    var detectedBPM: Double?
    private(set) var sleepTimerMode: SleepTimerMode = .off
    private(set) var sleepTimerRemainingSeconds: TimeInterval?
    private(set) var journalRevision = 0
    var alternateLyricsCandidates: [LyricsCandidate] = []
    var isLoadingAlternateLyrics = false
    var translatedLines: [Int: String] = [:]
    var translationStatus = ""
    var launchAtLoginError: String?
    var importLyricsStatus = ""
    var importLyricsIsError = false
    private(set) var openLyricsRequestID = 0
    private(set) var lyricsContentRevision = 0
    private(set) var currentLyricTimingOffset: TimeInterval = 0
    private(set) var deliveredFPS: Double = 0
    private(set) var testLyricsRequestID = 0
    private(set) var isCheckingForUpdates = false
    private(set) var updateCheckResult: UpdateCheckResult?
    private(set) var isFavoriteWritePending = false

    @ObservationIgnored private(set) var hasStarted = false
    @ObservationIgnored private var frameTask: Task<Void, Never>?
    @ObservationIgnored private var playbackTask: Task<Void, Never>?
    @ObservationIgnored private var audioTask: Task<Void, Never>?
    @ObservationIgnored private var pipelineTask: Task<Void, Never>?
    @ObservationIgnored private var artworkRetryTask: Task<Void, Never>?
    @ObservationIgnored private var terminateObserver: (any NSObjectProtocol)?
    @ObservationIgnored private var hadActiveDedicatedBeforeVisibilityHide = false
    @ObservationIgnored private var hadActiveDedicatedBeforePauseHide = false
    @ObservationIgnored private var hadHiddenForPause = false
    @ObservationIgnored private var isUpdatingDisplayAssignment = false
    @ObservationIgnored private var isReconcilingLaunchAtLogin = false
    @ObservationIgnored private var lastWaveformUpdateAt: TimeInterval = 0
    @ObservationIgnored private var lastKnownPosition: TimeInterval = 0
    @ObservationIgnored private var pausedSince: TimeInterval?
    @ObservationIgnored private var vibeSelector = VibeThemeSelector()
    @ObservationIgnored private var bpmEstimator = BPMEstimator()
    @ObservationIgnored private var themeRotationEngine = ThemeRotationEngine()
    @ObservationIgnored private var hasSeenInitialTrack = false
    @ObservationIgnored private var sleepTimerTargetTime: TimeInterval?
    @ObservationIgnored private var savedVolumeBeforeFade: Int?
    @ObservationIgnored private var lastAppliedFadeVolume: Int?
    @ObservationIgnored private var sleepTimerTask: Task<Void, Never>?
    @ObservationIgnored private var currentTrackID: String?
    @ObservationIgnored private var currentArtworkData: Data?
    @ObservationIgnored private var paletteAnimation: PaletteInterpolator?
    @ObservationIgnored private var credentialOperations = LatestOperation()
    @ObservationIgnored private var favoriteOperations = LatestOperation()
    @ObservationIgnored private var offsetOperations = LatestOperation()
    @ObservationIgnored private var lastRawAudioSnapshot: AudioEnergySnapshot = .zero
    @ObservationIgnored private var pendingAudioSnapshot: AudioEnergySnapshot?
    @ObservationIgnored private var cachedShiftedLyrics: (source: TimedTrackLyrics?, offset: TimeInterval, result: TimedTrackLyrics?) = (nil, 0, nil)
    @ObservationIgnored private var lastFrameTickAt: TimeInterval?

    init(
        defaults: UserDefaults = .standard,
        legacyDefaults: UserDefaults? = UserDefaults(suiteName: "com.lumina.music"),
        musicCoordinator: MusicPlaybackCoordinator? = nil,
        artworkLookup: (any ArtworkLookup)? = nil,
        launchAtLoginManager: (any LaunchAtLoginManaging)? = nil,
        cacheDirectory: URL? = nil,
        legacyCacheDirectory: URL? = nil,
        journalURL: URL? = nil,
        displaySleep: DisplaySleepController? = nil,
        updateChecker: UpdateChecker = UpdateChecker(),
        powerStateMonitor: PowerStateMonitor = PowerStateMonitor()
    ) {
        self.defaults = defaults
        let loadedSettings = AppModel.loadSettings(defaults: defaults, legacyDefaults: legacyDefaults)
        if let musicCoordinator {
            self.musicCoordinator = musicCoordinator
            self.multiSourceScripting = nil
        } else {
            let multi = MultiSourceMusicScripting(preference: loadedSettings.playbackSource)
            self.multiSourceScripting = multi
            self.musicCoordinator = MusicPlaybackCoordinator(scripting: multi)
        }
        let isRunningTests = ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil
        if let launchAtLoginManager {
            self.launchAtLoginManager = launchAtLoginManager
        } else if isRunningTests {
            self.launchAtLoginManager = NoOpLaunchAtLoginManager()
        } else {
            self.launchAtLoginManager = SMAppServiceLaunchAtLoginManager()
        }
        if let artworkLookup {
            self.artworkLookup = artworkLookup
        } else if isRunningTests {
            self.artworkLookup = nil
        } else {
            let artworkCacheDirectory: URL?
            if let cacheDirectory {
                artworkCacheDirectory = cacheDirectory.appending(path: "Artwork", directoryHint: .isDirectory)
            } else {
                let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
                artworkCacheDirectory = appSupport?.appending(path: "Lyromorph/ArtworkCache", directoryHint: .isDirectory)
            }
            self.artworkLookup = CatalogArtworkFetcher(cacheDirectory: artworkCacheDirectory)
        }
        self.audioEngine = AudioAnalysisEngine()
        self.displaySleep = displaySleep ?? DisplaySleepController()
        self.updateChecker = updateChecker
        self.powerStateMonitor = powerStateMonitor
        let cache = DiskTrackCacheStore(directory: cacheDirectory, legacyDirectory: legacyCacheDirectory)
        self.cache = cache
        if let journalURL {
            self.journalStore = LyricJournalStore(fileURL: journalURL)
        } else if isRunningTests {
            self.journalStore = LyricJournalStore(fileURL: nil)
        } else {
            self.journalStore = LyricJournalStore(fileURL: LyricJournalStore.defaultURL())
        }
        self.secrets = KeychainSecretsStore()
        let coordinator = LyricsCoordinator.zeroKeyDefault
        self.lyricsCoordinator = coordinator
        self.pipeline = TrackPipeline(lyricsCoordinator: coordinator, cache: cache)
        self.settings = loadedSettings
        self.frameState = VisualizerFrameState(
            playback: .stopped,
            audio: .zero,
            palette: .neutral,
            artworkPalette: .neutral,
            edgeGlow: loadedSettings.edgeGlow,
            viewport: ViewportSize(width: 1_440, height: 900),
            showsClock: loadedSettings.showsClock,
            typography: loadedSettings.typography
        )
        let completedOnboarding = defaults.bool(forKey: "hasCompletedOnboarding") || (legacyDefaults?.bool(forKey: "hasCompletedOnboarding") ?? false)
        self.showingOnboarding = !completedOnboarding
        if !isRunningTests {
            let handler = DeepLinkEventHandler { [weak self] url in
                _ = self?.handleDeepLink(url)
            }
            handler.register()
            self.deepLinkHandler = handler
        }
        rebuildProviders()
    }

    var playback: PlaybackSnapshot { frameState.playback }
    var isPlaying: Bool { playback.isPlaying }

    func start() async {
        guard !hasStarted else { return }
        hasStarted = true
        NSApp.setActivationPolicy(settings.showDockIcon ? .regular : .accessory)
        controlWindow.show()
        automationPermission = await musicCoordinator.automationPermission()
        await musicCoordinator.start()
        observePlayback()
        observeAudio()
        observePipeline()
        if automationPermission == .granted { await musicCoordinator.engine.refresh() }
        audioPermission = audioEngine.capturePermission
        globalShortcut.update(shortcut: settings.globalShortcut) { [weak self] in
            self?.toggleDedicatedDisplay()
        }
        themeRotationEngine.reset(
            currentTheme: settings.selectedTheme,
            config: settings.themeRotation,
            now: CACurrentMediaTime()
        )
        if ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] == nil,
           settings.launchAtLogin != launchAtLoginManager.isEnabled {
            isReconcilingLaunchAtLogin = true
            settings.launchAtLogin = launchAtLoginManager.isEnabled
            isReconcilingLaunchAtLogin = false
        }
        idleScreensaver.start()
        if terminateObserver == nil {
            terminateObserver = NotificationCenter.default.addObserver(
                forName: NSApplication.willTerminateNotification,
                object: nil,
                queue: nil
            ) { [weak self] _ in
                if Thread.isMainThread {
                    MainActor.assumeIsolated {
                        self?.displaySleep.stop()
                        self?.restoreVolumeOnTeardown()
                    }
                } else {
                    Task { @MainActor in
                        self?.displaySleep.stop()
                        self?.restoreVolumeOnTeardown()
                    }
                }
            }
        }
        if settings.floatingLyrics.isEnabled {
            floatingLyricsWindow.sync(with: settings.floatingLyrics)
        }
        if settings.miniPlayer.isEnabled {
            miniPlayerWindow.sync(with: settings.miniPlayer)
        }
        if settings.desktopWallpaper.isEnabled {
            desktopWallpaperWindow.sync(with: settings.desktopWallpaper, isPlaying: isPlaying)
        }
        setVisible(false)
    }

    func stop() async {
        guard hasStarted else { return }
        hasStarted = false
        restoreVolumeOnTeardown()
        artworkRetryTask?.cancel()
        artworkRetryTask = nil
        sleepTimerTask?.cancel()
        sleepTimerTask = nil
        sleepTimerMode = .off
        sleepTimerTargetTime = nil
        sleepTimerRemainingSeconds = nil
        lastAppliedFadeVolume = nil
        frameTask?.cancel()
        frameTask = nil
        pendingAudioSnapshot = nil
        lastFrameTickAt = nil
        deliveredFPS = 0
        hadHiddenForPause = false
        hadActiveDedicatedBeforePauseHide = false
        isVisible = false
        isPlayerWindowVisible = false
        floatingLyricsWindow.hide()
        miniPlayerWindow.hide()
        desktopWallpaperWindow.hideAll()
        trackToastWindow.dismiss()
        audioEngine.setVisible(false)
        playbackTask?.cancel()
        playbackTask = nil
        audioTask?.cancel()
        audioTask = nil
        pipelineTask?.cancel()
        pipelineTask = nil
        idleScreensaver.stop()
        if let terminateObserver {
            NotificationCenter.default.removeObserver(terminateObserver)
            self.terminateObserver = nil
        }
        displaySleep.stop()
        globalShortcut.unregister()
        await pipeline.stop()
        await musicCoordinator.stop()
    }

    private func restoreVolumeOnTeardown() {
        guard let saved = savedVolumeBeforeFade else { return }
        savedVolumeBeforeFade = nil
        lastAppliedFadeVolume = nil
        let engine = musicCoordinator.engine
        Task { try? await engine.setSoundVolume(saved) }
    }

    func frameState(for size: CGSize) -> VisualizerFrameState {
        var state = frameState
        state.viewport = ViewportSize(width: size.width, height: size.height)
        state.edgeGlow = settings.edgeGlow
        state.showsClock = settings.showsClock
        state.typography = settings.typography
        state.backgroundMode = settings.backgroundMode
        state.lyrics = resolvedLyrics(for: frameState.lyrics, offset: currentLyricTimingOffset)
        let allowsMotion = MotionPolicy.allowsAmbientMotion(
            systemReducedMotion: systemReduceMotion,
            userPaused: settings.ambientMotionPaused
        )
        state.allowsAmbientMotion = allowsMotion
        let targetFPS = currentTargetFPS(allowsMotion: allowsMotion)
        state.targetFPS = targetFPS
        state.showRomanization = settings.showRomanization
        state.showTranslation = settings.showLyricTranslation
        state.translatedLines = settings.showLyricTranslation ? translatedLines : [:]
        state.showDiagnosticsHUD = settings.showDiagnosticsHUD
        state.detectedBPM = detectedBPM
        state.diagnostics = settings.showDiagnosticsHUD
            ? currentDiagnosticsSnapshot(allowsMotion: allowsMotion)
            : nil
        let basePalette: ColorPalette
        if let paletteAnimation {
            basePalette = paletteAnimation.palette(at: CACurrentMediaTime(), allowsMotion: allowsMotion)
        } else {
            basePalette = state.artworkPalette ?? state.palette
        }
        state.artworkPalette = basePalette
        state.palette = basePalette.applyingOverrides(
            autoSync: settings.autoSyncColors,
            lyricText: settings.lyricTextOverride,
            highlight: settings.highlightOverride,
            secondaryText: settings.secondaryTextOverride
        )
        return state
    }

    private func resolvedLyrics(for source: TimedTrackLyrics?, offset: TimeInterval) -> TimedTrackLyrics? {
        guard let source else { return nil }
        guard offset != 0 else { return source }
        if cachedShiftedLyrics.source == source && cachedShiftedLyrics.offset == offset {
            return cachedShiftedLyrics.result
        }
        let shifted = source.shifted(by: offset)
        cachedShiftedLyrics = (source, offset, shifted)
        return shifted
    }

    var needsFrameLoop: Bool {
        let hasActiveSurface = isVisible || isPlayerWindowVisible
        let hasActiveOverlays = hasStarted && !hadHiddenForPause && (
            settings.floatingLyrics.isEnabled ||
            settings.miniPlayer.isEnabled ||
            settings.desktopWallpaper.isEnabled
        )
        let hasActiveMenuBar = hasStarted && isPlaying && (
            settings.showMenuBarLyricTicker ||
            settings.notificationToast.showMenuBarWaveform
        )
        return hasActiveSurface || hasActiveOverlays || hasActiveMenuBar || (hasStarted && sleepTimerMode != .off)
    }

    var needsAudioCapture: Bool {
        let hasActiveSurface = isVisible || isPlayerWindowVisible
        let hasActiveOverlays = hasStarted && !hadHiddenForPause && (
            settings.miniPlayer.isEnabled ||
            settings.desktopWallpaper.isEnabled
        )
        return hasActiveSurface || hasActiveOverlays || (hasStarted && settings.notificationToast.showMenuBarWaveform && isPlaying)
    }

    func setVisible(_ visible: Bool) {
        isVisible = visible
        syncLiveActivity()
    }

    func setPlayerWindowVisible(_ visible: Bool) {
        guard isPlayerWindowVisible != visible else { return }
        isPlayerWindowVisible = visible
        syncLiveActivity()
    }

    private func syncLiveActivity() {
        audioEngine.setVisible(needsAudioCapture)
        if needsFrameLoop {
            startFrameLoop()
        } else {
            frameTask?.cancel()
            frameTask = nil
            lastFrameTickAt = nil
            deliveredFPS = 0
        }
    }

    var allSceneProfiles: [SceneProfile] {
        SceneProfile.builtInProfiles + settings.customSceneProfiles
    }

    func applySceneProfile(_ profile: SceneProfile) {
        settings = profile.applied(to: settings)
    }

    @discardableResult
    func saveCurrentAsSceneProfile(name: String) -> SceneProfile? {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        let profile = SceneProfile(
            id: "custom-\(UUID().uuidString)",
            name: trimmed,
            theme: settings.selectedTheme,
            backgroundMode: settings.backgroundMode,
            showsClock: settings.showsClock,
            edgeGlowEnabled: settings.edgeGlow.isEnabled,
            edgeGlowStyle: settings.edgeGlow.animationStyle,
            isBuiltIn: false
        )
        settings.customSceneProfiles.append(profile)
        return profile
    }

    func deleteSceneProfile(id: String) {
        settings.customSceneProfiles.removeAll { $0.id == id && !$0.isBuiltIn }
    }

    var savedQuotes: [SavedLyricQuote] {
        _ = journalRevision
        return journalStore.snapshot.quotes
    }

    var listeningHistory: [ListeningHistoryEntry] {
        _ = journalRevision
        return journalStore.snapshot.history
    }

    var breathingCycleDuration: TimeInterval {
        guard settings.tempoLockedBreathing, let bpm = detectedBPM, bpm.isFinite, bpm > 0 else { return 4.0 }
        return min(6.0, max(2.0, (60.0 / bpm) * 8.0))
    }

    private func dismissAllSheets() {
        showingOnboarding = false
        showingLicense = false
        showingUpdateCheck = false
        showingQuickSwitcher = false
        showingLyricCardExporter = false
        showingLyricsVersionPicker = false
        showingLyricJournal = false
        showingTapToTimeEditor = false
    }

    func presentQuickSwitcher() {
        dismissAllSheets()
        showingQuickSwitcher = true
        presentControlWindow()
    }

    func presentLyricCardExporter() {
        dismissAllSheets()
        cardExportOverrideQuote = nil
        showingLyricCardExporter = true
        presentControlWindow()
    }

    func presentLyricJournal() {
        dismissAllSheets()
        showingLyricJournal = true
        presentControlWindow()
    }

    func presentTapToTimeEditor() {
        dismissAllSheets()
        showingTapToTimeEditor = true
        presentControlWindow()
    }

    func presentLyricsView() {
        openLyricsRequestID += 1
        presentControlWindow()
    }

    func handleScreenParametersChanged() {
        guard hasStarted, !hadHiddenForPause else { return }
        if settings.desktopWallpaper.isEnabled {
            desktopWallpaperWindow.sync(with: settings.desktopWallpaper, isPlaying: isPlaying)
        }
        if settings.miniPlayer.isEnabled {
            miniPlayerWindow.repositionForScreenChange(config: settings.miniPlayer)
        }
        if settings.floatingLyrics.isEnabled {
            floatingLyricsWindow.repositionForScreenChange(config: settings.floatingLyrics)
        }
    }

    @discardableResult
    func bookmarkCurrentLyricLine() -> SavedLyricQuote? {
        guard let track = playback.track,
              let lyrics = resolvedLyrics(for: frameState.lyrics, offset: currentLyricTimingOffset),
              lyrics.quality != .instrumental,
              !lyrics.lines.isEmpty else {
            return nil
        }
        let lineIndex: Int
        if let active = LyricsTimeline.activeLine(in: lyrics, at: playback.position), active < lyrics.lines.count {
            lineIndex = active
        } else {
            lineIndex = 0
        }
        let text = lyrics.lines[lineIndex].text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return nil }
        let quote = SavedLyricQuote(
            text: text,
            trackID: track.persistentID,
            trackTitle: track.title,
            artist: track.artist,
            album: track.album,
            timestamp: max(0, playback.position)
        )
        journalStore.addQuote(quote)
        journalRevision += 1
        bookmarkFeedback = "Saved quote"
        Task { [weak self] in
            try? await Task.sleep(for: .seconds(2))
            if self?.bookmarkFeedback == "Saved quote" {
                self?.bookmarkFeedback = ""
            }
        }
        return quote
    }

    func deleteSavedQuote(id: String) {
        journalStore.deleteQuote(id: id)
        journalRevision += 1
    }

    func clearListeningHistory() {
        journalStore.clearHistory()
        journalRevision += 1
    }

    func exportQuoteAsCard(_ quote: SavedLyricQuote) {
        let wasJournalOpen = showingLyricJournal
        dismissAllSheets()
        cardExportOverrideQuote = quote
        if wasJournalOpen {
            Task { @MainActor [weak self] in
                try? await Task.sleep(for: .milliseconds(60))
                guard let self, self.cardExportOverrideQuote?.id == quote.id else { return }
                self.showingLyricCardExporter = true
                self.presentControlWindow()
            }
        } else {
            showingLyricCardExporter = true
            presentControlWindow()
        }
    }

    func saveTapToTimeLyrics(_ timedLyrics: TimedTrackLyrics) async {
        guard let track = playback.track else {
            importLyricsIsError = true
            importLyricsStatus = "Start playing a track to save synced lyrics."
            return
        }
        await pipeline.stop()
        let enrichmentProvider = LocalRuleEnrichmentProvider()
        let enrichment = (try? await enrichmentProvider.enrich(track: track, lyrics: timedLyrics))
            ?? TrackEnrichment(cues: [], providerID: "local-rules")
        let data = CachedTrackData(
            lyrics: timedLyrics,
            enrichment: enrichment,
            lyricTimingOffset: currentLyricTimingOffset
        )
        try? await cache.save(data, for: track)
        frameState.lyrics = timedLyrics
        frameState.enrichment = enrichment
        translatedLines = [:]
        translationStatus = ""
        cachedShiftedLyrics = (nil, 0, nil)
        lyricsContentRevision += 1
        importLyricsIsError = false
        importLyricsStatus = "Saved tap-synced lyrics"
        showingTapToTimeEditor = false
    }

    func startSleepTimer(_ mode: SleepTimerMode) {
        sleepTimerTask?.cancel()
        sleepTimerTask = nil
        lastAppliedFadeVolume = nil
        if let saved = savedVolumeBeforeFade {
            savedVolumeBeforeFade = nil
            let engine = musicCoordinator.engine
            Task { try? await engine.setSoundVolume(saved) }
        }
        if mode == .off {
            cancelSleepTimer(restoreVolume: false)
            return
        }
        sleepTimerMode = mode
        switch mode {
        case let .minutes(mins):
            let clamped = max(1, min(240, mins))
            sleepTimerMode = .minutes(clamped)
            let duration = TimeInterval(clamped * 60)
            sleepTimerTargetTime = CACurrentMediaTime() + duration
            sleepTimerRemainingSeconds = duration
            startSleepTimerLoop()
        case .endOfTrack:
            sleepTimerTargetTime = nil
            sleepTimerRemainingSeconds = nil
        case .off:
            break
        }
        syncLiveActivity()
    }

    func cancelSleepTimer(restoreVolume: Bool = true) {
        sleepTimerTask?.cancel()
        sleepTimerTask = nil
        sleepTimerMode = .off
        sleepTimerTargetTime = nil
        sleepTimerRemainingSeconds = nil
        lastAppliedFadeVolume = nil
        if restoreVolume, let saved = savedVolumeBeforeFade {
            savedVolumeBeforeFade = nil
            Task { [weak self] in
                try? await self?.musicCoordinator.engine.setSoundVolume(saved)
            }
        } else {
            savedVolumeBeforeFade = nil
        }
        syncLiveActivity()
    }

    private func startSleepTimerLoop() {
        sleepTimerTask = Task { [weak self] in
            while !Task.isCancelled {
                guard let self, self.sleepTimerMode != .off else { break }
                guard let target = self.sleepTimerTargetTime else { break }
                let remaining = max(0, target - CACurrentMediaTime())
                self.sleepTimerRemainingSeconds = remaining
                if remaining <= SleepTimerPolicy.defaultFadeWindowSeconds {
                    if self.savedVolumeBeforeFade == nil {
                        self.savedVolumeBeforeFade = try? await self.musicCoordinator.engine.soundVolume()
                    }
                    if let baseVolume = self.savedVolumeBeforeFade {
                        let factor = SleepTimerPolicy.fadeVolumeFactor(remainingSeconds: remaining)
                        let faded = Int((Double(baseVolume) * factor).rounded())
                        if self.lastAppliedFadeVolume != faded {
                            self.lastAppliedFadeVolume = faded
                            try? await self.musicCoordinator.engine.setSoundVolume(faded)
                        }
                    }
                }
                if remaining <= 0 {
                    await self.finishSleepTimer()
                    break
                }
                try? await Task.sleep(for: .milliseconds(250))
            }
        }
    }

    private func finishSleepTimer() async {
        let restore = savedVolumeBeforeFade
        sleepTimerTask?.cancel()
        sleepTimerTask = nil
        sleepTimerMode = .off
        sleepTimerTargetTime = nil
        sleepTimerRemainingSeconds = nil
        savedVolumeBeforeFade = nil
        lastAppliedFadeVolume = nil
        try? await musicCoordinator.engine.pause()
        if let restore {
            try? await musicCoordinator.engine.setSoundVolume(restore)
        }
        hadHiddenForPause = true
        floatingLyricsWindow.hide()
        miniPlayerWindow.hide()
        switch lifecycle {
        case .dedicatedSingle, .dedicatedSplit, .dedicatedMirrored:
            hadActiveDedicatedBeforePauseHide = true
            displays.hideDedicated()
        default:
            break
        }
        syncLiveActivity()
    }

    @discardableResult
    func handleDeepLink(_ url: URL) -> Bool {
        guard let link = LyromorphDeepLink.parse(url) else { return false }
        switch link {
        case .open:
            presentControlWindow()
        case .toggleDisplay:
            toggleDedicatedDisplay()
        case .toggleFloatingLyrics:
            settings.floatingLyrics.isEnabled.toggle()
        case .toggleMiniPlayer:
            settings.miniPlayer.isEnabled.toggle()
        case .toggleWallpaper:
            settings.desktopWallpaper.isEnabled.toggle()
        case .showLyrics:
            presentLyricsView()
        case .exportCard:
            presentLyricCardExporter()
        case let .selectTheme(theme):
            settings.selectedTheme = theme
        case let .applyScene(name):
            if let profile = allSceneProfiles.first(where: {
                $0.id.caseInsensitiveCompare(name) == .orderedSame ||
                    $0.name.caseInsensitiveCompare(name) == .orderedSame
            }) {
                applySceneProfile(profile)
            } else {
                return false
            }
        case let .sleepTimer(minutes):
            startSleepTimer(minutes == 0 ? .off : .minutes(minutes))
        }
        return true
    }

    func presentLyricsVersionPicker() {
        dismissAllSheets()
        showingLyricsVersionPicker = true
        presentControlWindow()
        Task { await fetchAlternateLyricsCandidates() }
    }

    func fetchAlternateLyricsCandidates() async {
        guard let track = playback.track else {
            alternateLyricsCandidates = []
            return
        }
        isLoadingAlternateLyrics = true
        let candidates = await lyricsCoordinator.searchCandidates(for: track)
        if currentTrackID == track.persistentID {
            alternateLyricsCandidates = candidates
        }
        isLoadingAlternateLyrics = false
    }

    func selectLyricsCandidate(_ candidate: LyricsCandidate) async {
        guard let track = playback.track else { return }
        await pipeline.stop()
        let selectedLyrics = TimedTrackLyrics(
            lines: candidate.lyrics.lines,
            quality: candidate.quality,
            providerID: LocalLyricsImporter.providerID
        )
        let enrichmentProvider = LocalRuleEnrichmentProvider()
        let enrichment = (try? await enrichmentProvider.enrich(track: track, lyrics: selectedLyrics))
            ?? TrackEnrichment(cues: [], providerID: "local-rules")
        let data = CachedTrackData(
            lyrics: selectedLyrics,
            enrichment: enrichment,
            lyricTimingOffset: currentLyricTimingOffset
        )
        try? await cache.save(data, for: track)
        frameState.lyrics = selectedLyrics
        frameState.enrichment = enrichment
        translatedLines = [:]
        translationStatus = ""
        cachedShiftedLyrics = (nil, 0, nil)
        lyricsContentRevision += 1
        showingLyricsVersionPicker = false
    }

    func applyTranslatedLines(_ map: [Int: String], forTrackID trackID: String, language: String) {
        guard currentTrackID == trackID, settings.translationTargetLanguage == language else { return }
        translatedLines = map
        translationStatus = map.isEmpty ? "" : "Translated to \(language.uppercased())"
    }

    var isCurrentTrackThemePinned: Bool {
        guard let trackID = currentTrackID else { return false }
        return settings.pinnedThemesByTrackID[trackID] != nil
    }

    func pinCurrentThemeForTrack() {
        guard let trackID = currentTrackID else { return }
        settings.pinnedThemesByTrackID[trackID] = settings.selectedTheme
    }

    func unpinCurrentTrackTheme() {
        guard let trackID = currentTrackID else { return }
        settings.pinnedThemesByTrackID.removeValue(forKey: trackID)
    }

    func clearPinnedTrackThemes() {
        settings.pinnedThemesByTrackID.removeAll()
    }

    func adjustLyricTimingOffset(by delta: TimeInterval) {
        let clamped = CachedTrackData.clampTimingOffset(currentLyricTimingOffset + delta)
        let rounded = (clamped * 1_000.0).rounded() / 1_000.0
        currentLyricTimingOffset = rounded
        Task { await setLyricTimingOffset(rounded) }
    }

    func resetLyricTimingOffset() {
        currentLyricTimingOffset = 0
        Task { await setLyricTimingOffset(0) }
    }

    func setLyricTimingOffset(_ offset: TimeInterval) async {
        let op = offsetOperations.begin()
        let clamped = CachedTrackData.clampTimingOffset(offset)
        let rounded = (clamped * 1_000.0).rounded() / 1_000.0
        currentLyricTimingOffset = rounded
        guard let track = playback.track else { return }
        let existing = try? await cache.load(for: track)
        guard offsetOperations.isCurrent(op), currentTrackID == track.persistentID else { return }
        let lyrics = existing?.lyrics ?? frameState.lyrics ?? TimedTrackLyrics(lines: [], quality: .unsynced, providerID: "none")
        let enrichment = existing?.enrichment ?? frameState.enrichment ?? TrackEnrichment(cues: [], providerID: "none")
        let updatedData = CachedTrackData(
            lyrics: lyrics,
            enrichment: enrichment,
            lyricTimingOffset: rounded
        )
        try? await cache.save(updatedData, for: track)
    }

    func importLocalLyrics(from url: URL) async throws {
        guard let track = playback.track else {
            throw LocalLyricsImportError.unparseable("No active track is playing.")
        }
        let imported = try LocalLyricsImporter.importFile(at: url, track: track)
        await pipeline.stop()
        let enrichmentProvider = LocalRuleEnrichmentProvider()
        let enrichment = (try? await enrichmentProvider.enrich(track: track, lyrics: imported))
            ?? TrackEnrichment(cues: [], providerID: "local-rules")
        let data = CachedTrackData(
            lyrics: imported,
            enrichment: enrichment,
            lyricTimingOffset: currentLyricTimingOffset
        )
        try await cache.save(data, for: track)
        frameState.lyrics = imported
        frameState.enrichment = enrichment
        translatedLines = [:]
        translationStatus = ""
        cachedShiftedLyrics = (nil, 0, nil)
        lyricsContentRevision += 1
        importLyricsIsError = false
        importLyricsStatus = "Imported \(url.lastPathComponent)"
    }

    func importLocalLyricsFromUI(url: URL) async {
        do {
            try await importLocalLyrics(from: url)
        } catch {
            importLyricsIsError = true
            importLyricsStatus = error.localizedDescription
        }
    }

    func currentTargetFPS(allowsMotion: Bool) -> Int {
        let power = powerStateMonitor.currentState()
        return PowerPacingPolicy.targetFPS(
            allowsMotion: allowsMotion,
            isLowPowerMode: power.isLowPowerMode,
            isOnBattery: power.isOnBattery,
            batterySaverEnabled: settings.batterySaverFramePacing
        )
    }

    func currentDiagnosticsSnapshot(allowsMotion: Bool) -> DiagnosticsSnapshot {
        let power = powerStateMonitor.currentState()
        let targetFPS = PowerPacingPolicy.targetFPS(
            allowsMotion: allowsMotion,
            isLowPowerMode: power.isLowPowerMode,
            isOnBattery: power.isOnBattery,
            batterySaverEnabled: settings.batterySaverFramePacing
        )
        let active = isVisible || isPlayerWindowVisible
        let fps = active ? min(Double(targetFPS), deliveredFPS) : 0
        return DiagnosticsSnapshot(
            deliveredFPS: fps,
            targetFPS: targetFPS,
            audioSource: frameState.audio.isFallbackAmbient ? "Ambient Fallback" : "Live Tap",
            powerMode: power.label,
            lyricOffsetSeconds: currentLyricTimingOffset,
            lyricsProvider: frameState.lyrics?.providerID ?? "none",
            detectedBPM: detectedBPM
        )
    }

    var activeMenuBarTicker: String? {
        guard settings.showMenuBarLyricTicker,
              playback.isPlaying,
              let lyrics = resolvedLyrics(for: frameState.lyrics, offset: currentLyricTimingOffset),
              lyrics.quality != .instrumental,
              lyrics.quality != .unsynced,
              let lineIndex = LyricsTimeline.activeLine(in: lyrics, at: playback.position),
              lineIndex < lyrics.lines.count else {
            return nil
        }
        return MenuBarTickerFormatter.format(line: lyrics.lines[lineIndex].text)
    }

    internal func handleAudioSnapshotForTesting(_ snapshot: AudioEnergySnapshot) {
        lastRawAudioSnapshot = snapshot
        frameState.audio = settings.audioGain.apply(to: snapshot)
    }

    func resolvedDisplayConfiguration() -> DisplayConfiguration {
        if let existing = settings.displayConfiguration {
            return existing
        }
        let migrated = DisplayConfiguration.migrated(
            from: settings.displayMode,
            theme: settings.selectedTheme,
            backgroundMode: settings.backgroundMode,
            displays: displays.connectedDisplays()
        )
        return migrated
    }

    func setDisplayEnabled(_ enabled: Bool, for displayID: String) {
        var config = resolvedDisplayConfiguration()
        config.setEnabled(
            enabled,
            for: displayID,
            defaultTheme: settings.selectedTheme,
            defaultBackground: settings.backgroundMode
        )
        settings.displayConfiguration = config
        refreshDedicatedIfActive()
    }

    func setDisplayMirrored(_ mirrored: Bool) {
        var config = resolvedDisplayConfiguration()
        let mainID = displays.connectedDisplays().first(where: \.isMain)?.id
            ?? displays.connectedDisplays().first?.id
        config.setMirrored(mirrored, mainDisplayID: mainID)
        settings.displayConfiguration = config
        refreshDedicatedIfActive()
    }

    func setDisplayTheme(_ theme: VisualizerThemeKind, for displayID: String) {
        isUpdatingDisplayAssignment = true
        defer { isUpdatingDisplayAssignment = false }
        var config = resolvedDisplayConfiguration()
        config.updateAssignment(displayID: displayID, theme: theme)
        settings.displayConfiguration = config
        let mainID = displays.connectedDisplays().first(where: \.isMain)?.id
            ?? displays.connectedDisplays().first?.id
        if config.mirrored || mainID == displayID {
            settings.selectedTheme = theme
        }
        refreshDedicatedIfActive()
    }

    func setDisplayBackground(_ backgroundMode: BackgroundMode, for displayID: String) {
        isUpdatingDisplayAssignment = true
        defer { isUpdatingDisplayAssignment = false }
        var config = resolvedDisplayConfiguration()
        config.updateAssignment(displayID: displayID, backgroundMode: backgroundMode)
        settings.displayConfiguration = config
        let mainID = displays.connectedDisplays().first(where: \.isMain)?.id
            ?? displays.connectedDisplays().first?.id
        if config.mirrored || mainID == displayID {
            settings.backgroundMode = backgroundMode
            settings.backdropMode = backgroundMode == .pureBlack ? .pureBlack : .ambientCanvas
        }
        refreshDedicatedIfActive()
    }

    private func refreshDedicatedIfActive() {
        switch lifecycle {
        case .dedicatedSingle, .dedicatedSplit, .dedicatedMirrored:
            if settings.nonLockscreenVisibility {
                displays.showConfiguredDisplays()
            } else {
                hadActiveDedicatedBeforeVisibilityHide = true
                displays.hideDedicated()
            }
        default:
            break
        }
    }

    private func handleNonLockscreenVisibilityChange(enabled: Bool) {
        if !enabled {
            switch lifecycle {
            case .dedicatedSingle, .dedicatedSplit, .dedicatedMirrored:
                hadActiveDedicatedBeforeVisibilityHide = true
                displays.hideDedicated()
            default:
                break
            }
        } else if hadActiveDedicatedBeforeVisibilityHide {
            hadActiveDedicatedBeforeVisibilityHide = false
            displays.showConfiguredDisplays()
        }
    }

    func selectDisplayMode(_ mode: DisplayMode) {
        guard settings.displayMode != mode else { return }
        settings.displayMode = mode
        settings.displayConfiguration = DisplayConfiguration.migrated(
            from: mode,
            theme: settings.selectedTheme,
            backgroundMode: settings.backgroundMode,
            displays: displays.connectedDisplays()
        )
        switch lifecycle {
        case .dedicatedSingle, .dedicatedSplit, .dedicatedMirrored:
            showDedicated(mode)
        default:
            break
        }
    }

    func showDedicated(_ mode: DisplayMode? = nil) {
        guard settings.nonLockscreenVisibility else { return }
        displays.showDedicated(mode: mode)
    }

    func hideDedicated() {
        displays.hideDedicated()
    }

    func toggleDedicatedDisplay() {
        switch lifecycle {
        case .menuBarIdle: showDedicated()
        case .screensaverActive: displays.dismissScreensaver()
        default: hideDedicated()
        }
    }

    func activateScreensaver() {
        guard settings.screensaverPlayerEnabled || settings.showsClock else { return }
        displays.activateScreensaver()
    }

    func setLifecycle(_ state: WindowLifecycleState) {
        lifecycle = state
        setVisible(state != .menuBarIdle)
        updateDisplaySleepAssertion()
    }

    func updateDisplaySleepAssertion() {
        displaySleep.update(
            isPlaying: isPlaying,
            keepAwake: settings.keepAwakeDuringPlayback,
            screensaverVisible: lifecycle == .screensaverActive
        )
    }

    func transportActions() -> TransportActions {
        TransportActions(
            playPause: { [weak self] in
                guard let self else { return }
                Task { await self.performTransport({ try await self.musicCoordinator.engine.playPause() }) }
            },
            next: { [weak self] in
                guard let self else { return }
                Task { await self.performTransport({ try await self.musicCoordinator.engine.nextTrack() }) }
            },
            previous: { [weak self] in
                guard let self else { return }
                Task { await self.performTransport({ try await self.musicCoordinator.engine.previousTrack() }) }
            },
            seek: { [weak self] seconds in
                guard let self else { return }
                Task { await self.performTransport({ try await self.musicCoordinator.engine.seek(to: seconds) }) }
            },
            toggleFavorite: { [weak self] in
                guard let self else { return }
                Task { await self.toggleFavorite() }
            }
        )
    }

    private func toggleFavorite() async {
        guard !isFavoriteWritePending, let sourceTrack = playback.track else { return }
        let operation = favoriteOperations.begin()
        let sourceTrackID = sourceTrack.persistentID
        let targetValue = !sourceTrack.isFavorited
        isFavoriteWritePending = true
        await performTransport {
            try await self.musicCoordinator.engine.setFavorited(targetValue, forTrackID: sourceTrackID)
            guard self.favoriteOperations.isCurrent(operation), self.currentTrackID == sourceTrackID else { return }
            let snapshot = await self.musicCoordinator.engine.currentSnapshot()
            guard self.favoriteOperations.isCurrent(operation),
                  self.currentTrackID == sourceTrackID,
                  snapshot.track?.persistentID == sourceTrackID else { return }
            self.handlePlayback(snapshot)
        }
        if favoriteOperations.isCurrent(operation) {
            isFavoriteWritePending = false
        }
    }

    private func performTransport(_ operation: @MainActor () async throws -> Void) async {
        do {
            try await operation()
        } catch {
            connectionTestStatus = "Playback control failed. Check Apple Music or Spotify automation permission."
        }
    }

    func refreshPermissions() async {
        automationPermission = await musicCoordinator.automationPermission()
        audioPermission = audioEngine.capturePermission
    }

    func requestAutomationPermission() async {
        automationPermission = await musicCoordinator.requestAutomationPermission()
        if automationPermission == .granted { await musicCoordinator.engine.refresh() }
    }

    func requestAudioPermission() {
        audioEngine.setVisible(true)
        Task { [weak self] in
            try? await Task.sleep(for: .seconds(1.5))
            guard let self else { return }
            self.audioPermission = self.audioEngine.capturePermission
            self.syncLiveActivity()
        }
    }

    func presentControlWindow() {
        controlWindow.show()
    }

    func requestTestLyricsPreview() {
        testLyricsRequestID += 1
        presentControlWindow()
    }

    func presentOnboarding() {
        dismissAllSheets()
        showingOnboarding = true
        presentControlWindow()
    }

    func presentGlowSettings() {
        showingGlowSettings = true
        presentControlWindow()
    }

    func presentLicense() {
        dismissAllSheets()
        showingLicense = true
        presentControlWindow()
    }

    func presentUpdateCheck() {
        dismissAllSheets()
        showingUpdateCheck = true
        presentControlWindow()
        Task { await checkForUpdates() }
    }

    func checkForUpdates() async {
        guard !isCheckingForUpdates else { return }
        isCheckingForUpdates = true
        defer { isCheckingForUpdates = false }
        updateCheckResult = await updateChecker.checkLatestRelease()
    }

    func completeOnboarding() {
        showingOnboarding = false
        defaults.set(true, forKey: "hasCompletedOnboarding")
    }

    @discardableResult
    func saveHybridCredentials(mediaUserToken: String? = nil, llmAPIKey: String? = nil, llmBaseURL: String? = nil) async -> Bool {
        let operation = credentialOperations.begin()
        isSavingHybridCredentials = true
        isTestingHybridConnection = false
        hybridCredentialError = nil
        defer {
            if credentialOperations.isCurrent(operation) { isSavingHybridCredentials = false }
        }
        var succeeded = true
        if let mediaUserToken {
            let tokenWriteSucceeded = mediaUserToken.isEmpty
                ? secrets.remove(.mediaUserToken)
                : secrets.set(mediaUserToken, for: .mediaUserToken)
            succeeded = tokenWriteSucceeded && succeeded
            if tokenWriteSucceeded, !mediaUserToken.isEmpty {
                await lyricsCoordinator.clearAppleTokenWarning()
                guard credentialOperations.isCurrent(operation) else { return false }
                appleTokenNeedsRefresh = false
            }
        }
        if let llmAPIKey {
            succeeded = (llmAPIKey.isEmpty
                ? secrets.remove(.llmAPIKey)
                : secrets.set(llmAPIKey, for: .llmAPIKey)) && succeeded
        }
        if let llmBaseURL {
            succeeded = (llmBaseURL.isEmpty
                ? secrets.remove(.llmBaseURL)
                : secrets.set(llmBaseURL, for: .llmBaseURL)) && succeeded
        }
        guard credentialOperations.isCurrent(operation) else { return false }
        if !succeeded {
            hybridCredentialError = "Keychain could not save these credentials. Check your input and try again."
        } else {
            connectionTestStatus = "Credentials saved in Keychain."
        }
        return succeeded
    }

    func storedLLMBaseURL() -> String? {
        secrets.string(for: .llmBaseURL)
    }

    func testHybridConnection() async {
        let operation = credentialOperations.begin()
        isTestingHybridConnection = true
        isSavingHybridCredentials = false
        hybridCredentialError = nil
        connectionTestStatus = "Testing…"
        defer {
            if credentialOperations.isCurrent(operation) { isTestingHybridConnection = false }
        }
        guard let base = secrets.string(for: .llmBaseURL), !base.isEmpty else {
            hybridCredentialError = "Add an LLM base URL first."
            connectionTestStatus = ""
            return
        }
        do {
            let url = try LLMEnrichmentProvider.validatedEndpoint(base)
            let modelsURL = url.path.hasSuffix("/v1") ? url.appending(path: "models") : url.appending(path: "/v1/models")
            var request = URLRequest(url: modelsURL)
            request.timeoutInterval = 10
            if let key = secrets.string(for: .llmAPIKey), !key.isEmpty {
                request.setValue("Bearer \(key)", forHTTPHeaderField: "Authorization")
            }
            let (_, response) = try await URLSession.shared.data(for: request)
            guard credentialOperations.isCurrent(operation) else { return }
            if let status = (response as? HTTPURLResponse)?.statusCode, (200..<300).contains(status) {
                connectionTestStatus = "Connection succeeded."
            } else {
                hybridCredentialError = "Server returned HTTP \((response as? HTTPURLResponse)?.statusCode ?? 0). Check the base URL and API key."
                connectionTestStatus = ""
            }
        } catch {
            guard credentialOperations.isCurrent(operation) else { return }
            hybridCredentialError = "Connection failed: \(error.localizedDescription)"
            connectionTestStatus = ""
        }
    }

    func clearTrackCache() async {
        try? await cache.clear()
        await artworkLookup?.clearCache()
        currentLyricTimingOffset = 0
        translatedLines = [:]
        translationStatus = ""
        cachedShiftedLyrics = (nil, 0, nil)
        frameState.lyrics = nil
        frameState.enrichment = nil
        lyricsContentRevision += 1
        if let track = playback.track { await pipeline.start(for: track) }
    }

    private func observePlayback() {
        let stream = musicCoordinator.engine.snapshots
        playbackTask = Task { [weak self] in
            for await snapshot in stream {
                guard let self else { break }
                self.handlePlayback(snapshot)
            }
        }
    }

    private func observeAudio() {
        let stream = audioEngine.snapshots
        audioTask = Task { [weak self] in
            for await snapshot in stream {
                guard let self else { break }
                let now = CACurrentMediaTime()
                self.lastRawAudioSnapshot = snapshot
                let shaped = self.settings.audioGain.apply(to: snapshot)
                let bpm = self.bpmEstimator.ingest(audio: shaped, now: now)
                if self.detectedBPM != bpm {
                    self.detectedBPM = bpm
                }
                if self.settings.notificationToast.showMenuBarWaveform && self.isPlaying,
                   (now - self.lastWaveformUpdateAt) >= 0.08 {
                    let quantized: [Double] = [shaped.bass, shaped.mid, shaped.treble, shaped.rms].map { value in
                        let clamped = min(1.0, max(0.1, Double(value)))
                        return (clamped * 8.0).rounded() / 8.0
                    }
                    if self.menuBarWaveformLevels != quantized {
                        self.menuBarWaveformLevels = quantized
                    }
                    self.lastWaveformUpdateAt = now
                }
                if self.frameTask == nil {
                    self.frameState.audio = shaped
                } else {
                    self.pendingAudioSnapshot = shaped
                }
                let permission = self.audioEngine.capturePermission
                if self.audioPermission != permission {
                    self.audioPermission = permission
                }
            }
        }
    }

    private func observePipeline() {
        guard pipelineTask == nil else { return }
        let stream = pipeline.events
        pipelineTask = Task { [weak self] in
            for await event in stream {
                guard let self else { break }
                switch event {
                case let .lyricsReady(trackID, lyrics):
                    guard trackID == self.currentTrackID else { continue }
                    self.frameState.lyrics = lyrics
                    self.lyricsContentRevision += 1
                case let .completed(trackID, data):
                    guard trackID == self.currentTrackID else { continue }
                    self.frameState.lyrics = data.lyrics
                    self.frameState.enrichment = data.enrichment
                    self.currentLyricTimingOffset = data.lyricTimingOffset
                    self.lyricsContentRevision += 1
                case let .failed(trackID, message):
                    guard trackID == self.currentTrackID else { continue }
                    self.connectionTestStatus = message
                }
                self.appleTokenNeedsRefresh = await self.lyricsCoordinator.appleTokenNeedsRefresh
            }
        }
    }

    private func restoreOverlaysAfterPause() {
        guard hadHiddenForPause else { return }
        hadHiddenForPause = false
        if settings.floatingLyrics.isEnabled { floatingLyricsWindow.sync(with: settings.floatingLyrics) }
        if settings.miniPlayer.isEnabled { miniPlayerWindow.sync(with: settings.miniPlayer) }
        if settings.desktopWallpaper.isEnabled {
            desktopWallpaperWindow.sync(with: settings.desktopWallpaper, isPlaying: isPlaying)
        }
        if hadActiveDedicatedBeforePauseHide && settings.nonLockscreenVisibility {
            hadActiveDedicatedBeforePauseHide = false
            displays.showConfiguredDisplays()
        }
        syncLiveActivity()
    }

    private func handlePlayback(_ snapshot: PlaybackSnapshot) {
        var resolved = snapshot
        if resolved.track?.persistentID == currentTrackID, resolved.track?.artworkData == nil {
            resolved.track?.artworkData = currentArtworkData
        }
        let previousPosition = lastKnownPosition
        lastKnownPosition = resolved.position
        let trackID = resolved.track?.persistentID
        let newArtwork = resolved.track?.artworkData
        let artworkChanged = newArtwork != currentArtworkData
        let playbackChanged: Bool = {
            let current = frameState.playback
            if current.track != resolved.track ||
                current.state != resolved.state ||
                current.duration != resolved.duration {
                return true
            }
            return abs(resolved.position - current.position) >= 0.001
        }()
        let wasPlaying = frameState.playback.isPlaying
        if playbackChanged { frameState.playback = resolved }
        updateDisplaySleepAssertion()
        let now = CACurrentMediaTime()
        if resolved.isPlaying {
            pausedSince = nil
            if hadHiddenForPause {
                restoreOverlaysAfterPause()
            }
        } else if pausedSince == nil {
            pausedSince = now
        }
        evaluateAutoHideForPause(isPlaying: resolved.isPlaying, now: now)
        if wasPlaying != resolved.isPlaying {
            syncLiveActivity()
            if settings.desktopWallpaper.isEnabled && !hadHiddenForPause {
                desktopWallpaperWindow.sync(with: settings.desktopWallpaper, isPlaying: resolved.isPlaying)
            }
        }

        if currentTrackID == trackID {
            if sleepTimerMode == .endOfTrack,
               resolved.isPlaying,
               resolved.duration > 10,
               previousPosition >= (resolved.duration - 5),
               resolved.position < 3.0 {
                Task { [weak self] in await self?.finishSleepTimer() }
                return
            }
            if artworkChanged {
                currentArtworkData = newArtwork
                if newArtwork != nil {
                    artworkRetryTask?.cancel()
                    artworkRetryTask = nil
                }
                if let track = resolved.track {
                    trackToastWindow.update(track: track, palette: frameState.resolvedArtworkPalette)
                    extractPalette(from: track)
                }
            }
            return
        }
        let previousTrackID = currentTrackID
        if previousTrackID != nil, sleepTimerMode == .endOfTrack {
            currentTrackID = trackID
            currentArtworkData = newArtwork
            Task { [weak self] in await self?.finishSleepTimer() }
            return
        }
        currentTrackID = trackID
        currentArtworkData = newArtwork
        artworkRetryTask?.cancel()
        artworkRetryTask = nil
        currentLyricTimingOffset = 0
        importLyricsStatus = ""
        importLyricsIsError = false
        translatedLines = [:]
        translationStatus = ""
        alternateLyricsCandidates = []
        vibeSelector.reset()
        bpmEstimator.reset()
        detectedBPM = nil
        cachedShiftedLyrics = (nil, 0, nil)
        frameState.lyrics = nil
        frameState.enrichment = nil
        lyricsContentRevision += 1
        guard let track = resolved.track else {
            paletteAnimation = PaletteInterpolator(from: frameState.resolvedArtworkPalette, to: .neutral, startedAt: CACurrentMediaTime())
            frameState.artworkPalette = .neutral
            return
        }
        journalStore.recordTrack(track)
        journalRevision += 1
        let isSubsequentTrack = hasSeenInitialTrack
        hasSeenInitialTrack = true
        if let pinned = settings.pinnedThemesByTrackID[track.persistentID] {
            if settings.selectedTheme != pinned {
                settings.selectedTheme = pinned
            }
        } else if isSubsequentTrack,
                  !settings.autoThemeByEnergy,
                  let rotated = themeRotationEngine.nextThemeOnTrackChange(config: settings.themeRotation, now: now),
                  settings.selectedTheme != rotated {
            settings.selectedTheme = rotated
        }
        if isSubsequentTrack, settings.notificationToast.isEnabled {
            trackToastWindow.show(
                track: track,
                palette: frameState.resolvedArtworkPalette,
                durationSeconds: settings.notificationToast.durationSeconds,
                offsetBelowMiniPlayer: settings.miniPlayer.isEnabled
            )
        }
        Task { await pipeline.start(for: track) }
        if newArtwork != nil {
            extractPalette(from: track)
        } else {
            paletteAnimation = PaletteInterpolator(from: frameState.resolvedArtworkPalette, to: .neutral, startedAt: CACurrentMediaTime())
            scheduleArtworkRetry(for: track)
        }
    }

    private func scheduleArtworkRetry(for track: TrackMetadata) {
        let trackID = track.persistentID
        artworkRetryTask?.cancel()
        artworkRetryTask = Task { [weak self] in
            if let self, let lookup = self.artworkLookup {
                if let data = await lookup.fetchArtwork(for: track) {
                    guard !Task.isCancelled, self.currentTrackID == trackID, self.currentArtworkData == nil else { return }
                    await self.musicCoordinator.engine.setArtwork(data, forTrackID: trackID)
                    return
                }
            }
            let delays: [Duration] = [.milliseconds(600), .milliseconds(1_500), .seconds(3)]
            for delay in delays {
                try? await Task.sleep(for: delay)
                guard !Task.isCancelled, let self else { return }
                guard self.currentTrackID == trackID, self.currentArtworkData == nil else { return }
                await self.musicCoordinator.engine.refreshArtwork()
                guard self.currentTrackID == trackID, self.currentArtworkData == nil else { return }
            }
        }
    }

    private func extractPalette(from track: TrackMetadata) {
        guard let data = track.artworkData else { return }
        let trackID = track.persistentID
        Task.detached(priority: .utility) { [weak self, data, trackID] in
            guard let palette = ColorPaletteExtractor.extract(from: data) else { return }
            await self?.applyPalette(palette, trackID: trackID)
        }
    }

    private func applyPalette(_ palette: ColorPalette, trackID: String) {
        guard currentTrackID == trackID else { return }
        paletteAnimation = PaletteInterpolator(from: frameState.resolvedArtworkPalette, to: palette, startedAt: CACurrentMediaTime())
        frameState.artworkPalette = palette
        frameState.palette = palette
        trackToastWindow.update(track: frameState.playback.track, palette: palette)
    }

    private func startFrameLoop() {
        guard frameTask == nil else { return }
        frameTask = Task { [weak self] in
            while !Task.isCancelled {
                guard let self, self.needsFrameLoop else { break }
                let snapshot = await self.musicCoordinator.engine.currentSnapshot()
                self.handlePlayback(snapshot)
                if let pendingAudio = self.pendingAudioSnapshot {
                    self.pendingAudioSnapshot = nil
                    if self.isPlaying || self.frameState.audio != pendingAudio {
                        self.frameState.audio = pendingAudio
                    }
                }
                let now = CACurrentMediaTime()
                if self.settings.autoThemeByEnergy, self.isPlaying {
                    let pinned = self.currentTrackID.flatMap { self.settings.pinnedThemesByTrackID[$0] }
                    if let recommended = self.vibeSelector.recommendedTheme(
                        for: self.frameState.audio,
                        now: now,
                        pinnedTheme: pinned
                    ), self.settings.selectedTheme != recommended {
                        self.settings.selectedTheme = recommended
                    }
                } else if self.isPlaying,
                          self.currentTrackID.flatMap({ self.settings.pinnedThemesByTrackID[$0] }) == nil,
                          let rotated = self.themeRotationEngine.nextThemeIfDue(config: self.settings.themeRotation, now: now),
                          self.settings.selectedTheme != rotated {
                    self.settings.selectedTheme = rotated
                }
                self.evaluateAutoHideForPause(isPlaying: self.isPlaying, now: now)
                if let paletteAnimation = self.paletteAnimation {
                    let allowsMotion = MotionPolicy.allowsAmbientMotion(
                        systemReducedMotion: self.systemReduceMotion,
                        userPaused: self.settings.ambientMotionPaused
                    )
                    let interpolated = paletteAnimation.palette(at: now, allowsMotion: allowsMotion)
                    self.frameState.artworkPalette = interpolated
                    self.frameState.palette = interpolated
                    if paletteAnimation.isFinished(at: now, allowsMotion: allowsMotion) {
                        self.paletteAnimation = nil
                    }
                }
                if let lastTick = self.lastFrameTickAt {
                    let delta = now - lastTick
                    if delta > 0.001 {
                        let instantFPS = 1.0 / delta
                        self.deliveredFPS = self.deliveredFPS == 0
                            ? instantFPS
                            : (self.deliveredFPS * 0.8 + instantFPS * 0.2)
                    }
                }
                self.lastFrameTickAt = now
                let allowsMotion = MotionPolicy.allowsAmbientMotion(
                    systemReducedMotion: self.systemReduceMotion,
                    userPaused: self.settings.ambientMotionPaused,
                    isActive: self.isVisible ||
                        self.isPlayerWindowVisible ||
                        self.settings.desktopWallpaper.isEnabled ||
                        self.settings.floatingLyrics.isEnabled ||
                        self.settings.miniPlayer.isEnabled
                )
                let targetFPS = self.currentTargetFPS(allowsMotion: allowsMotion)
                let intervalMs = (!self.isPlaying && self.paletteAnimation == nil)
                    ? 100
                    : max(16, PowerPacingPolicy.frameLoopIntervalMilliseconds(targetFPS: targetFPS))
                try? await Task.sleep(for: .milliseconds(intervalMs))
            }
            self?.frameTask = nil
        }
    }

    private func evaluateAutoHideForPause(isPlaying: Bool, now: TimeInterval) {
        guard !hadHiddenForPause else { return }
        if AutoHideOnPausePolicy.shouldAutoHide(
            isPlaying: isPlaying,
            pausedSince: pausedSince,
            now: now,
            timeoutSeconds: settings.autoHideWhenPausedSeconds
        ) {
            hadHiddenForPause = true
            floatingLyricsWindow.hide()
            miniPlayerWindow.hide()
            desktopWallpaperWindow.hideAll()
            switch lifecycle {
            case .dedicatedSingle, .dedicatedSplit, .dedicatedMirrored:
                hadActiveDedicatedBeforePauseHide = true
                displays.hideDedicated()
            default:
                break
            }
            syncLiveActivity()
        }
    }

    private func rebuildProviders() {
        let providers: [any LyricsProvider] = settings.appleTTMLProviderEnabled
            ? [AppleTTMLProvider(secrets: secrets), LRCLIBProvider()]
            : [LRCLIBProvider()]
        let contextualSearch = settings.contextualLocationCardsEnabled
            ? ContextualLocationSearchService(isEnabled: true)
            : nil
        let localRules = LocalRuleEnrichmentProvider(contextualSearch: contextualSearch)
        let enrichment: [any EnrichmentProvider] = settings.llmEnrichmentEnabled
            ? [LLMEnrichmentProvider(secrets: secrets), localRules]
            : [localRules]
        lyricsCoordinator = LyricsCoordinator(providers: providers)
        pipelineTask?.cancel()
        pipelineTask = nil
        let oldPipeline = pipeline
        Task { await oldPipeline.stop() }
        pipeline = TrackPipeline(
            lyricsCoordinator: lyricsCoordinator,
            enrichmentProviders: enrichment,
            cache: cache
        )
        observePipeline()
        if let track = playback.track { Task { await pipeline.start(for: track) } }
    }

    private func persistSettings() {
        guard let data = try? JSONEncoder().encode(settings) else { return }
        defaults.set(data, forKey: "AppSettings.v1")
    }

    static func loadSettings(defaults: UserDefaults, legacyDefaults: UserDefaults? = nil) -> AppSettings {
        if let data = defaults.data(forKey: "AppSettings.v1"),
           let settings = try? JSONDecoder().decode(AppSettings.self, from: data) {
            return settings
        }
        if let legacyData = legacyDefaults?.data(forKey: "AppSettings.v1"),
           let settings = try? JSONDecoder().decode(AppSettings.self, from: legacyData) {
            defaults.set(legacyData, forKey: "AppSettings.v1")
            return settings
        }
        return AppSettings()
    }
}
