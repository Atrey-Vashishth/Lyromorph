import AppKit
import CoreGraphics
import LyromorphCore

@MainActor
final class IdleScreensaverManager {
    private weak var model: AppModel?
    private var timer: Timer?
    private var globalMonitors: [Any] = []
    private var localMonitor: Any?
    private var mouseOrigin: CGPoint?

    init(model: AppModel) { self.model = model }

    func start() {
        guard timer == nil else { return }
        timer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.evaluate() }
        }
        if let timer { RunLoop.main.add(timer, forMode: .common) }
        installInputMonitors()
    }

    func stop() {
        timer?.invalidate()
        timer = nil
        for monitor in globalMonitors { NSEvent.removeMonitor(monitor) }
        globalMonitors.removeAll()
        if let localMonitor { NSEvent.removeMonitor(localMonitor) }
        localMonitor = nil
        mouseOrigin = nil
    }

    func resetMouseOrigin() {
        mouseOrigin = NSEvent.mouseLocation
    }

    func evaluate() {
        guard let model else { return }
        let idle = CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType: CGEventType(rawValue: UInt32.max) ?? .null)
        if model.lifecycle == .menuBarIdle,
           ScreensaverPolicy.shouldActivate(
            idleTime: idle,
            timeout: model.settings.screensaverTimeout,
            isPlaying: model.isPlaying,
            allowPaused: model.settings.allowScreensaverWhenPaused,
            playerEnabled: model.settings.screensaverPlayerEnabled,
            showsClock: model.settings.showsClock
           ) {
            model.activateScreensaver()
        }
        model.updateDisplaySleepAssertion()
    }

    private func installInputMonitors() {
        let events: NSEvent.EventTypeMask = [.keyDown, .mouseMoved, .leftMouseDown, .rightMouseDown, .otherMouseDown, .scrollWheel]
        globalMonitors.append(NSEvent.addGlobalMonitorForEvents(matching: events) { [weak self] event in
            Task { @MainActor in self?.handleInput(event) }
        } as Any)
        localMonitor = NSEvent.addLocalMonitorForEvents(matching: events) { [weak self] event in
            Task { @MainActor in self?.handleInput(event) }
            return event
        }
    }

    private func handleInput(_ event: NSEvent) {
        guard model?.lifecycle == .screensaverActive else { return }
        if event.type == .mouseMoved {
            let location = NSEvent.mouseLocation
            defer { mouseOrigin = location }
            guard let origin = mouseOrigin else { return }
            let delta = hypot(location.x - origin.x, location.y - origin.y)
            guard ScreensaverPolicy.shouldDismiss(mouseDelta: delta) else { return }
        }
        model?.displays.dismissScreensaver()
        mouseOrigin = nil
    }
}
