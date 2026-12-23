import AppKit
import CoreGraphics
import SwiftUI
import LyromorphCore

@MainActor
final class DisplayOrchestrator {
    private weak var model: AppModel?
    private var windows: [NSWindow] = []
    private var closeHandlers: [WindowCloseHandler] = []
    private var previousState: WindowLifecycleState = .menuBarIdle
    nonisolated(unsafe) private var screenObserver: NSObjectProtocol?
    private var isCursorHidden = false

    var displayProvider: @MainActor () -> [DisplayDescriptor] = DisplayOrchestrator.systemDisplays

    init(model: AppModel) {
        self.model = model
        screenObserver = NotificationCenter.default.addObserver(
            forName: NSApplication.didChangeScreenParametersNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in self?.rebuildForScreenChange() }
        }
    }

    deinit {
        if let screenObserver {
            NotificationCenter.default.removeObserver(screenObserver)
        }
    }

    private func hideCursorIfNeeded() {
        guard !isCursorHidden else { return }
        NSCursor.hide()
        isCursorHidden = true
    }

    private func unhideCursorIfNeeded() {
        guard isCursorHidden else { return }
        NSCursor.unhide()
        isCursorHidden = false
    }

    func connectedDisplays() -> [DisplayDescriptor] {
        displayProvider()
    }

    func displayLabels() -> [String: String] {
        DisplayLabeler.labels(for: connectedDisplays())
    }

    func showDedicated(mode: DisplayMode? = nil) {
        guard let model else { return }
        guard model.settings.nonLockscreenVisibility else { return }
        if let mode {
            model.settings.displayMode = mode
            let displays = connectedDisplays()
            model.settings.displayConfiguration = DisplayConfiguration.migrated(
                from: mode,
                theme: model.settings.selectedTheme,
                backgroundMode: model.settings.backgroundMode,
                displays: displays
            )
        }
        showConfiguredDisplays()
    }

    func showConfiguredDisplays() {
        guard let model else { return }
        guard model.settings.nonLockscreenVisibility else { return }
        closeAllWindows(animated: false)

        let descriptors = connectedDisplays()
        let labels = DisplayLabeler.labels(for: descriptors)
        let config = model.resolvedDisplayConfiguration()
        let active = config.activeAssignments(
            for: descriptors,
            fallbackTheme: model.settings.selectedTheme,
            fallbackBackground: model.settings.backgroundMode
        )

        let screensByID = Dictionary(
            uniqueKeysWithValues: NSScreen.screens.map { (Self.stableDisplayID(for: $0), $0) }
        )
        var created = 0
        for assignment in active {
            guard let screen = screensByID[assignment.displayID] else { continue }
            let descriptor = descriptors.first { $0.id == assignment.displayID }
            let context = DisplayRenderContext(
                displayID: assignment.displayID,
                label: labels[assignment.displayID] ?? descriptor?.name ?? "Display",
                assignment: assignment,
                safeArea: descriptor?.safeArea ?? Self.safeArea(for: screen)
            )
            createWindow(on: screen, context: context, level: .floating)
            created += 1
        }

        if created == 0, let fallbackScreen = NSScreen.main ?? NSScreen.screens.first {
            let id = Self.stableDisplayID(for: fallbackScreen)
            let context = DisplayRenderContext(
                displayID: id,
                label: fallbackScreen.localizedName,
                assignment: DisplayAssignment(
                    displayID: id,
                    isEnabled: true,
                    theme: config.mirrored ? config.mirroredAssignment.theme : model.settings.selectedTheme,
                    backgroundMode: config.mirrored ? config.mirroredAssignment.backgroundMode : model.settings.backgroundMode
                ),
                safeArea: Self.safeArea(for: fallbackScreen)
            )
            createWindow(on: fallbackScreen, context: context, level: .floating)
            created = 1
        }

        if config.mirrored && created > 1 {
            model.setLifecycle(.dedicatedMirrored)
        } else if created > 1 {
            model.setLifecycle(.dedicatedSplit)
        } else if created == 1 {
            model.setLifecycle(.dedicatedSingle)
        } else {
            model.setLifecycle(.menuBarIdle)
        }
        NSApp.activate(ignoringOtherApps: true)
    }

    func hideDedicated() {
        closeAllWindows(animated: true)
        model?.setLifecycle(.menuBarIdle)
        unhideCursorIfNeeded()
    }

    func activateScreensaver() {
        guard let model, model.lifecycle != .screensaverActive else { return }
        guard model.settings.screensaverPlayerEnabled || model.settings.showsClock else { return }
        previousState = model.lifecycle
        closeAllWindows(animated: false)

        let descriptors = connectedDisplays()
        let labels = DisplayLabeler.labels(for: descriptors)
        let config = model.resolvedDisplayConfiguration()
        for screen in NSScreen.screens {
            let id = Self.stableDisplayID(for: screen)
            let saved = config.mirrored
                ? config.mirroredAssignment
                : (config.independentAssignments[id] ?? DisplayAssignment(
                    displayID: id,
                    isEnabled: true,
                    theme: model.settings.selectedTheme,
                    backgroundMode: model.settings.backgroundMode
                ))
            let context = DisplayRenderContext(
                displayID: id,
                label: labels[id] ?? screen.localizedName,
                assignment: DisplayAssignment(
                    displayID: id,
                    isEnabled: true,
                    theme: saved.theme,
                    backgroundMode: saved.backgroundMode
                ),
                safeArea: Self.safeArea(for: screen)
            )
            createWindow(on: screen, context: context, level: .screenSaver, initialAlpha: 0)
        }
        model.setLifecycle(.screensaverActive)
        for window in windows {
            window.orderFrontRegardless()
            NSAnimationContext.runAnimationGroup { context in
                context.duration = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion ? 0 : 0.45
                window.animator().alphaValue = 1
            }
        }
        hideCursorIfNeeded()
        model.idleScreensaver.resetMouseOrigin()
    }

    func dismissScreensaver() {
        guard model?.lifecycle == .screensaverActive else { return }
        closeAllWindows(animated: true)
        unhideCursorIfNeeded()
        let restore = previousState
        previousState = .menuBarIdle
        switch restore {
        case .dedicatedSingle, .dedicatedSplit, .dedicatedMirrored:
            if model?.settings.nonLockscreenVisibility == true {
                showConfiguredDisplays()
            } else {
                model?.setLifecycle(.menuBarIdle)
            }
        default:
            model?.setLifecycle(.menuBarIdle)
        }
    }

    private func createWindow(on screen: NSScreen, context: DisplayRenderContext, level: NSWindow.Level, initialAlpha: CGFloat = 1) {
        guard let model else { return }
        let window = VisualizerWindow(
            contentRect: screen.frame,
            styleMask: [.borderless],
            backing: .buffered,
            defer: false,
            screen: screen
        )
        window.level = level
        window.appearance = NSAppearance(named: .darkAqua)
        window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        window.isOpaque = false
        window.backgroundColor = .clear
        window.hasShadow = false
        window.alphaValue = initialAlpha
        window.isReleasedWhenClosed = false
        window.contentViewController = NSHostingController(
            rootView: VisualizerWindowView(model: model, context: context)
        )
        window.setFrame(screen.frame, display: true)
        let handler = WindowCloseHandler { [weak self] closingWindow in
            self?.windowDidClose(closingWindow)
        }
        window.delegate = handler
        closeHandlers.append(handler)
        windows.append(window)
        window.orderFrontRegardless()
    }

    private func windowDidClose(_ closingWindow: NSWindow) {
        if let index = windows.firstIndex(where: { $0 === closingWindow }) {
            let window = windows.remove(at: index)
            closeHandlers.removeAll { $0 === window.delegate }
        }
        if windows.isEmpty, model?.lifecycle != .screensaverActive {
            model?.setLifecycle(.menuBarIdle)
        }
    }

    private func closeAllWindows(animated: Bool) {
        let oldWindows = windows
        windows.removeAll()
        closeHandlers.removeAll()
        for window in oldWindows {
            window.delegate = nil
            if animated {
                NSAnimationContext.runAnimationGroup { context in
                    context.duration = 0.25
                    window.animator().alphaValue = 0
                } completionHandler: {
                    Task { @MainActor in window.close() }
                }
            } else {
                window.close()
            }
        }
    }

    func rebuildForScreenChange() {
        guard let model else { return }
        model.handleScreenParametersChanged()
        switch model.lifecycle {
        case .dedicatedSingle, .dedicatedSplit, .dedicatedMirrored:
            if model.settings.nonLockscreenVisibility {
                showConfiguredDisplays()
            } else {
                hideDedicated()
            }
        case .screensaverActive:
            let savedPreviousState = previousState
            model.setLifecycle(.menuBarIdle)
            activateScreensaver()
            previousState = savedPreviousState
        case .menuBarIdle:
            break
        }
    }

    private static func systemDisplays() -> [DisplayDescriptor] {
        let mainID = NSScreen.main.map(stableDisplayID(for:))
        return NSScreen.screens.map { screen in
            let id = stableDisplayID(for: screen)
            return DisplayDescriptor(
                id: id,
                name: screen.localizedName,
                isMain: id == mainID,
                isBuiltIn: isBuiltIn(screen),
                frameWidth: screen.frame.width,
                frameHeight: screen.frame.height,
                safeArea: safeArea(for: screen)
            )
        }
    }

    static func stableDisplayID(for screen: NSScreen) -> String {
        guard let number = screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber else {
            return screen.localizedName
        }
        let displayID = number.uint32Value
        if let uuid = CGDisplayCreateUUIDFromDisplayID(displayID)?.takeRetainedValue() {
            return CFUUIDCreateString(nil, uuid) as String
        }
        return "display-\(displayID)"
    }

    static func safeArea(for screen: NSScreen) -> DisplaySafeArea {
        let insets = screen.safeAreaInsets
        let leftAux = screen.auxiliaryTopLeftArea.map { Double($0.width) }
        let rightAux = screen.auxiliaryTopRightArea.map { Double($0.width) }
        return DisplaySafeArea.from(
            frameWidth: screen.frame.width,
            frameHeight: screen.frame.height,
            safeAreaInsets: (
                top: insets.top,
                bottom: insets.bottom,
                leading: insets.left,
                trailing: insets.right
            ),
            auxiliaryTopLeftWidth: leftAux,
            auxiliaryTopRightWidth: rightAux,
            backingScale: screen.backingScaleFactor
        )
    }

    private static func isBuiltIn(_ screen: NSScreen) -> Bool {
        guard let number = screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber else { return false }
        return CGDisplayIsBuiltin(number.uint32Value) != 0
    }
}

private final class VisualizerWindow: NSWindow {
    override var canBecomeKey: Bool { true }
}

private final class WindowCloseHandler: NSObject, NSWindowDelegate {
    let onClose: (NSWindow) -> Void
    init(onClose: @escaping (NSWindow) -> Void) { self.onClose = onClose }
    func windowWillClose(_ notification: Notification) {
        guard let window = notification.object as? NSWindow else { return }
        onClose(window)
    }
}
