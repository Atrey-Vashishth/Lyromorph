import AppKit
import SwiftUI
import LyromorphVisuals

@MainActor
final class ControlWindowController: NSObject, NSWindowDelegate {
    private weak var model: AppModel?
    private(set) var window: NSWindow?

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
            window.makeKeyAndOrderFront(nil)
            NSApp.activate(ignoringOtherApps: true)
            return
        }

        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 360, height: 560),
            styleMask: [.titled, .closable, .miniaturizable, .resizable],
            backing: .buffered,
            defer: false
        )
        window.title = "Lyromorph"
        window.contentMinSize = NSSize(width: 340, height: 500)
        window.contentViewController = NSHostingController(rootView: ControlWindowRootView(model: model))
        window.delegate = self
        window.isReleasedWhenClosed = false
        self.window = window
        window.center()
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    func windowWillClose(_ notification: Notification) {
        guard let closingWindow = notification.object as? NSWindow, closingWindow === window else { return }
        window = nil
    }
}

private struct ControlWindowRootView: View {
    let model: AppModel

    var body: some View {
        MenuBarContentView(model: model)
            .sheet(isPresented: Binding(
                get: { model.showingOnboarding },
                set: { model.showingOnboarding = $0 }
            )) {
                OnboardingView(model: model)
            }
            .popover(isPresented: Binding(
                get: { model.showingGlowSettings },
                set: { model.showingGlowSettings = $0 }
            )) {
                EdgeGlowSettingsPopover(config: Binding(
                    get: { model.settings.edgeGlow },
                    set: { model.settings.edgeGlow = $0 }
                ))
            }
    }
}
