import Foundation
import LyromorphCore

/// Connects distributed Music.app events to the interpolation engine without polling at frame rate.
public actor MusicPlaybackCoordinator {
    public nonisolated let engine: PlaybackSyncEngine
    private let observer: MusicNotificationObserver
    private let scripting: any MusicScripting
    private var observationTask: Task<Void, Never>?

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
            for await event in observer.events {
                guard let self else { return }
                let previousTrackID = await self.engine.currentSnapshot().track?.persistentID
                if let position = event.position {
                    await self.engine.reanchor(track: event.track, state: event.state, position: position)
                } else if event.state == .stopped {
                    await self.engine.reanchor(track: nil, state: .stopped, position: 0)
                }
                if event.state != .stopped,
                   event.position == nil || previousTrackID != event.track?.persistentID {
                    await self.engine.refresh()
                }
            }
        }
    }

    public func stop() async {
        observationTask?.cancel()
        observationTask = nil
        await engine.stop()
    }

    public func automationPermission() async -> PermissionStatus {
        await scripting.permissionStatus()
    }

    public func requestAutomationPermission() async -> PermissionStatus {
        await scripting.requestPermission()
    }
}
