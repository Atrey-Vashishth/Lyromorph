import AppKit
import CoreGraphics
import IOKit.pwr_mgt
import LyromorphCore

@MainActor
final class IdleScreensaverManager {
    private weak var model: AppModel?
    private var timer: Timer?
    private var globalMonitors: [Any] = []
    private var localMonitor: Any?
    private var mouseOrigin: CGPoint?
    private var assertionID = IOPMAssertionID(0)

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
        releaseSleepAssertion()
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
            allowPaused: model.settings.allowScreensaverWhenPaused
           ) {
            model.activateScreensaver()
        }
        updateSleepAssertion()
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
        releaseSleepAssertion()
        mouseOrigin = nil
    }

    private func updateSleepAssertion() {
        guard let model else { return }
        let shouldHold = ScreensaverPolicy.shouldPreventDisplaySleep(
            isVisible: model.lifecycle == .screensaverActive,
            isPlaying: model.isPlaying
        )
        if shouldHold {
            if assertionID == 0 {
                IOPMAssertionCreateWithName(
                    kIOPMAssertionTypePreventUserIdleDisplaySleep as CFString,
                    IOPMAssertionLevel(kIOPMAssertionLevelOn),
                    "Lyromorph is playing music" as CFString,
                    &assertionID
                )
            }
        } else {
            releaseSleepAssertion()
        }
    }

    private func releaseSleepAssertion() {
        guard assertionID != 0 else { return }
        IOPMAssertionRelease(assertionID)
        assertionID = 0
    }
}
