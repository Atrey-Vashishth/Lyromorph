import AppKit
import CoreVideo
import Foundation
import LyromorphCore

public protocol MonotonicClock: Sendable {
    func now() -> TimeInterval
}

public struct SystemMonotonicClock: MonotonicClock {
    public init() {}
    public func now() -> TimeInterval { CACurrentMediaTime() }
}

public actor PlaybackSyncEngine: PlaybackSource {
    public static let driftPollInterval: TimeInterval = 0.75
    public static let driftSnapThreshold: TimeInterval = 0.080

    public nonisolated let snapshots: AsyncStream<PlaybackSnapshot>
    private let continuation: AsyncStream<PlaybackSnapshot>.Continuation
    private let scripting: any MusicScripting
    private let clock: any MonotonicClock

    private var track: TrackMetadata?
    private var state: PlaybackState = .stopped
    private var anchorPosition: TimeInterval = 0
    private var anchorTime: TimeInterval = 0
    private var duration: TimeInterval = 0
    private var pollTask: Task<Void, Never>?
    private var wakeTask: Task<Void, Never>?
    private var startupResyncTask: Task<Void, Never>?
    private var revision: UInt64 = 0
    private var latestRefreshID: UInt64 = 0

    public init(scripting: any MusicScripting, clock: any MonotonicClock = SystemMonotonicClock()) {
        self.scripting = scripting
        self.clock = clock
        let stream = AsyncStream<PlaybackSnapshot>.makeStream(bufferingPolicy: .bufferingNewest(32))
        self.snapshots = stream.stream
        self.continuation = stream.continuation
    }

    deinit {
        pollTask?.cancel()
        wakeTask?.cancel()
        startupResyncTask?.cancel()
        continuation.finish()
    }

    public func start() {
        guard pollTask == nil else { return }
        pollTask = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(Self.driftPollInterval))
                guard !Task.isCancelled else { return }
                await self?.performDriftCheck()
            }
        }
        wakeTask = Task { [weak self] in
            let notifications = NSWorkspace.shared.notificationCenter.notifications(named: NSWorkspace.didWakeNotification)
            for await _ in notifications {
                await self?.refresh()
            }
        }
    }

    public func stop() {
        pollTask?.cancel()
        wakeTask?.cancel()
        startupResyncTask?.cancel()
        pollTask = nil
        wakeTask = nil
        startupResyncTask = nil
    }

    public func currentSnapshot() -> PlaybackSnapshot {
        snapshot(at: clock.now())
    }

    public func interpolatedPosition(at time: TimeInterval) -> TimeInterval {
        guard state == .playing else { return anchorPosition }
        let elapsed = max(0, time - anchorTime)
        let position = max(0, anchorPosition + elapsed)
        return duration > 0 ? min(position, duration) : position
    }

    public func reanchor(
        track newTrack: TrackMetadata?,
        state newState: PlaybackState,
        position: TimeInterval,
        at time: TimeInterval? = nil
    ) {
        revision &+= 1
        if track?.persistentID != newTrack?.persistentID || newState != .playing {
            startupResyncTask?.cancel()
            startupResyncTask = nil
        }
        if track?.persistentID != newTrack?.persistentID {
            duration = newTrack?.duration ?? 0
        } else if let newDuration = newTrack?.duration, newDuration > 0 {
            duration = newDuration
        }
        track = newTrack
        state = newState
        anchorTime = time ?? clock.now()
        let safePosition = position.isFinite ? max(0, position) : 0
        anchorPosition = duration > 0 ? min(safePosition, duration) : safePosition
        continuation.yield(snapshot(at: anchorTime))
    }

    public func performDriftCheck() async {
        guard state == .playing else { return }
        guard await scripting.permissionStatus() == .granted else { return }
        let startRevision = revision
        let requestedAt = clock.now()
        do {
            let measuredPosition = try await scripting.playerPosition()
            let receivedAt = clock.now()
            guard revision == startRevision else { return }
            let measuredAt = (requestedAt + receivedAt) * 0.5
            let expectedPosition = interpolatedPosition(at: measuredAt)
            if measuredPosition + 2.0 < expectedPosition && measuredPosition < 5.0 {
                await refresh()
                return
            }
            let drift = measuredPosition - expectedPosition
            if abs(drift) > Self.driftSnapThreshold {
                let correctedPosition = measuredPosition + max(0, receivedAt - measuredAt)
                reanchor(track: track, state: state, position: correctedPosition, at: receivedAt)
            }
        } catch {
            // A transient Music.app exit is handled by workspace termination notifications.
        }
    }

    public func refresh() async {
        guard await scripting.permissionStatus() == .granted else { return }
        latestRefreshID &+= 1
        let requestID = latestRefreshID
        let startRevision = revision
        do {
            let playerState = try await scripting.playerState()
            if playerState == .stopped {
                guard latestRefreshID == requestID, revision == startRevision else { return }
                reanchor(track: nil, state: .stopped, position: 0)
                return
            }
            let currentTrack = try await scripting.currentTrack()
            let requestedAt = clock.now()
            let position = try await scripting.playerPosition()
            let positionReceivedAt = clock.now()
            guard latestRefreshID == requestID, revision == startRevision else { return }
            let measuredAt = (requestedAt + positionReceivedAt) * 0.5
            let resolvedPosition = playerState == .playing
                ? position + max(0, positionReceivedAt - measuredAt)
                : position
            reanchor(track: currentTrack, state: playerState, position: resolvedPosition, at: positionReceivedAt)
            if playerState == .playing, resolvedPosition < 1.0 {
                scheduleStartupResync()
            }
        } catch let error as MusicBridgeError where error == .musicNotRunning {
            guard latestRefreshID == requestID, revision == startRevision else { return }
            reanchor(track: nil, state: .stopped, position: 0)
        } catch {
            // Keep the last valid anchor during transient Apple Event failures.
        }
    }

    private func scheduleStartupResync() {
        startupResyncTask?.cancel()
        startupResyncTask = Task { [weak self] in
            for delay in [Duration.milliseconds(300), Duration.milliseconds(600)] {
                try? await Task.sleep(for: delay)
                guard !Task.isCancelled, let self else { return }
                await self.performDriftCheck()
            }
        }
    }

    public func refreshArtwork() async {
        guard await scripting.permissionStatus() == .granted else { return }
        guard let current = track, current.artworkData == nil else { return }
        let targetID = current.persistentID
        guard let data = try? await scripting.artworkData(), !data.isEmpty else { return }
        guard var latest = track, latest.persistentID == targetID, latest.artworkData == nil else { return }
        latest.artworkData = data
        track = latest
        continuation.yield(snapshot(at: clock.now()))
    }

    public func setArtwork(_ data: Data, forTrackID trackID: String) {
        guard !data.isEmpty,
              var latest = track,
              latest.persistentID == trackID,
              latest.artworkData == nil else { return }
        latest.artworkData = data
        track = latest
        continuation.yield(snapshot(at: clock.now()))
    }

    public func playPause() async throws {
        try await scripting.playPause()
        await refresh()
    }

    public func nextTrack() async throws {
        try await scripting.nextTrack()
        await refresh()
    }

    public func previousTrack() async throws {
        try await scripting.previousTrack()
        await refresh()
    }

    public func setFavorited(_ favorited: Bool, forTrackID trackID: String) async throws {
        try await scripting.setFavorited(favorited, forTrackID: trackID)
        await refresh()
    }

    public func seek(to seconds: TimeInterval, at time: TimeInterval? = nil) async throws {
        try await scripting.seek(to: seconds)
        reanchor(track: track, state: state, position: seconds, at: time)
    }

    public func soundVolume() async throws -> Int {
        try await scripting.soundVolume()
    }

    public func setSoundVolume(_ volume: Int) async throws {
        try await scripting.setSoundVolume(min(100, max(0, volume)))
    }

    public func pause() async throws {
        try await scripting.pause()
        await refresh()
    }

    private func snapshot(at time: TimeInterval) -> PlaybackSnapshot {
        PlaybackSnapshot(
            track: track,
            state: state,
            position: interpolatedPosition(at: time),
            duration: duration,
            sampledAt: time
        )
    }
}
