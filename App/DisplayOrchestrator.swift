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
    private var screenObserver: NSObjectProtocol?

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

    func showDedicated(mode: DisplayMode) {
        closeAllWindows(animated: false)
        switch mode {
        case .single:
            guard let screen = NSScreen.main ?? NSScreen.screens.first else { return }
            createWindow(on: screen, theme: nil, level: .floating)
            model?.setLifecycle(.dedicatedSingle)
        case .mirrored:
            for screen in NSScreen.screens { createWindow(on: screen, theme: nil, level: .floating) }
            model?.setLifecycle(.dedicatedMirrored)
        case .split:
            let builtIn = NSScreen.screens.first(where: Self.isBuiltIn)
            let external = NSScreen.screens.first(where: { !Self.isBuiltIn($0) })
            guard let builtIn, let external else {
                guard let screen = NSScreen.main ?? NSScreen.screens.first else { return }
                createWindow(on: screen, theme: nil, level: .floating)
                model?.setLifecycle(.dedicatedSingle)
                return
            }
            createWindow(on: builtIn, theme: .minimalCanvas, level: .floating)
            createWindow(on: external, theme: nil, level: .floating)
            model?.setLifecycle(.dedicatedSplit)
        }
        NSApp.activate(ignoringOtherApps: true)
    }

    func hideDedicated() {
        closeAllWindows(animated: true)
        model?.setLifecycle(.menuBarIdle)
        NSCursor.unhide()
    }

    func activateScreensaver() {
        guard let model, model.lifecycle != .screensaverActive else { return }
        previousState = model.lifecycle
        closeAllWindows(animated: false)
        for screen in NSScreen.screens { createWindow(on: screen, theme: nil, level: .screenSaver) }
        model.setLifecycle(.screensaverActive)
        for window in windows {
            window.alphaValue = 0
            window.orderFrontRegardless()
            NSAnimationContext.runAnimationGroup { context in
                context.duration = 0.45
                window.animator().alphaValue = 1
            }
        }
        NSCursor.hide()
        model.idleScreensaver.resetMouseOrigin()
    }

    func dismissScreensaver() {
        guard model?.lifecycle == .screensaverActive else { return }
        closeAllWindows(animated: true)
        NSCursor.unhide()
        let restore = previousState
        previousState = .menuBarIdle
        switch restore {
        case .dedicatedSingle: showDedicated(mode: .single)
        case .dedicatedSplit: showDedicated(mode: .split)
        case .dedicatedMirrored: showDedicated(mode: .mirrored)
        default: model?.setLifecycle(.menuBarIdle)
        }
    }

    private func createWindow(on screen: NSScreen, theme: VisualizerThemeKind?, level: NSWindow.Level) {
        guard let model else { return }
        let window = VisualizerWindow(
            contentRect: screen.frame,
            styleMask: [.borderless],
            backing: .buffered,
            defer: false,
            screen: screen
        )
        window.level = level
        window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        window.isOpaque = false
        window.backgroundColor = .clear
        window.hasShadow = false
        window.isReleasedWhenClosed = false
        window.contentViewController = NSHostingController(
            rootView: VisualizerWindowView(model: model, forcedTheme: theme)
        )
        window.setFrame(screen.frame, display: true)
        let handler = WindowCloseHandler { [weak self] in
            self?.windowDidClose()
        }
        window.delegate = handler
        closeHandlers.append(handler)
        windows.append(window)
        window.orderFrontRegardless()
    }

    private func windowDidClose() {
        windows.removeAll { !$0.isVisible }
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

    private func rebuildForScreenChange() {
        guard let model else { return }
        switch model.lifecycle {
        case .dedicatedSingle: showDedicated(mode: .single)
        case .dedicatedSplit: showDedicated(mode: .split)
        case .dedicatedMirrored: showDedicated(mode: .mirrored)
        case .screensaverActive:
            model.setLifecycle(.menuBarIdle)
            activateScreensaver()
        case .menuBarIdle:
            break
        }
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
    let onClose: () -> Void
    init(onClose: @escaping () -> Void) { self.onClose = onClose }
    func windowWillClose(_ notification: Notification) { onClose() }
}
