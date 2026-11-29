import CoreAudio
import Foundation
import LyromorphCore
import QuartzCore

public enum AudioCapturePermissionStatus: String, Sendable {
    case unknown
    case granted
    case denied
    case unavailable
}

public final class AudioAnalysisEngine: @unchecked Sendable {
    public let snapshots: AsyncStream<AudioEnergySnapshot>
    private let continuation: AsyncStream<AudioEnergySnapshot>.Continuation
    private let ring: SPSCRingBuffer
    private let queue = DispatchQueue(label: "com.lyromorph.audio.dsp", qos: .userInitiated)
    private let lock = NSLock()
    private var timer: DispatchSourceTimer?
    private var tap: MusicProcessTap?
    private var analyzer = VDSPAudioAnalyzer()
    private var fallback = AmbientFallbackGenerator()
    private var readBuffer = [Float](repeating: 0, count: 1_024)
    private var isVisible = false
    private var lastRealFrames: TimeInterval = 0
    private var lastAttachAttempt: TimeInterval = 0
    private var storedCapturePermission: AudioCapturePermissionStatus = .unknown

    public var capturePermission: AudioCapturePermissionStatus {
        lock.lock()
        defer { lock.unlock() }
        return storedCapturePermission
    }

    public init(ring: SPSCRingBuffer = SPSCRingBuffer()) {
        self.ring = ring
        let stream = AsyncStream<AudioEnergySnapshot>.makeStream(bufferingPolicy: .bufferingNewest(4))
        self.snapshots = stream.stream
        self.continuation = stream.continuation
    }

    deinit {
        timer?.cancel()
        tap?.stop()
        continuation.finish()
    }

    public func setVisible(_ visible: Bool) {
        lock.lock()
        let changed = isVisible != visible
        isVisible = visible
        lock.unlock()
        guard changed else { return }
        if visible { start() } else { stop() }
    }

    public func start() {
        lock.lock()
        isVisible = true
        let alreadyRunning = timer != nil
        lock.unlock()
        guard !alreadyRunning else { return }
        lastRealFrames = CACurrentMediaTime()
        let timer = DispatchSource.makeTimerSource(queue: queue)
        timer.schedule(deadline: .now(), repeating: 1.0 / 60.0)
        timer.setEventHandler { [weak self] in self?.analyze() }
        self.timer = timer
        timer.resume()
    }

    public func stop() {
        lock.lock()
        isVisible = false
        let oldTimer = timer
        timer = nil
        lock.unlock()
        oldTimer?.cancel()
        queue.async { [weak self] in
            self?.tap?.stop()
            self?.tap = nil
        }
    }

    private func analyze() {
        let now = CACurrentMediaTime()
        refreshTapIfNeeded(at: now)
        let frames = readBuffer.withUnsafeMutableBufferPointer { buffer in
            ring.read(into: buffer.baseAddress!, frameCount: buffer.count)
        }
        if frames > 0 {
            setCapturePermission(.granted)
            lastRealFrames = now
            let samples = Array(readBuffer.prefix(frames))
            continuation.yield(analyzer.analyze(samples: samples, sampleRate: tap?.sampleRate ?? 48_000, sampledAt: now))
        } else if now - lastRealFrames >= 0.5 {
            continuation.yield(fallback.snapshot(at: now, elapsed: 1.0 / 60))
        } else {
            continuation.yield(.zero)
        }
    }

    private func refreshTapIfNeeded(at now: TimeInterval) {
        guard now - lastAttachAttempt >= 2 else { return }
        lastAttachAttempt = now
        let processID = MusicProcessTap.currentMusicProcessID()
        if processID == nil || processID != tap?.processID {
            tap?.stop()
            tap = nil
        }
        guard tap == nil, let processID else {
            if processID == nil { setCapturePermission(.unavailable) }
            return
        }
        do {
            tap = try MusicProcessTap(ring: ring, processID: processID)
        } catch AudioTapError.permissionDenied {
            setCapturePermission(.denied)
        } catch {
            setCapturePermission(.unavailable)
        }
    }

    private func setCapturePermission(_ value: AudioCapturePermissionStatus) {
        lock.lock()
        storedCapturePermission = value
        lock.unlock()
    }
}
