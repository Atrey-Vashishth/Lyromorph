import Foundation
import LyromorphCore

/// Connects distributed Music.app events to the interpolation engine without polling at frame rate.
public actor MusicPlaybackCoordinator {
    public nonisolated let engine: PlaybackSyncEngine
    private let observer: MusicNotificationObserver
    private let scripting: any MusicScripting
    private var observationTask: Task<Void, Never>?
    private var refreshTask: Task<Void, Never>?

    public init(
        observer: MusicNotificationObserver = MusicNotificationObserver(),
        scripting: any MusicScripting = MusicScriptingClient(),
        clock: any MonotonicClock = SystemMonotonicClock()
    ) {
        self.observer = observer
        self.scripting = scripting
        self.engine = PlaybackSyncEngine(scripting: scripting, clock: clock)
    }

    public func start() async {
        guard observationTask == nil else { return }
        await engine.start()
        observationTask = Task { [observer, weak self] in
            for await _ in observer.events {
                guard let self else { return }
                await self.scheduleRefresh()
            }
        }
    }

    private func scheduleRefresh() {
        refreshTask?.cancel()
        refreshTask = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(150))
            guard !Task.isCancelled else { return }
            await self?.engine.refresh()
        }
    }

    public func stop() async {
        observationTask?.cancel()
        observationTask = nil
        refreshTask?.cancel()
        refreshTask = nil
        await engine.stop()
    }

    public func automationPermission() async -> PermissionStatus {
        await scripting.permissionStatus()
    }

    public func requestAutomationPermission() async -> PermissionStatus {
        await scripting.requestPermission()
    }
}
