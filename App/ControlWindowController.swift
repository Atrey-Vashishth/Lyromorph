import AppKit
import SwiftUI
import LyromorphVisuals

@MainActor
final class ControlWindowController: NSObject, NSWindowDelegate {
    private weak var model: AppModel?
    private(set) var window: NSWindow?

    var isHostingPlayer: Bool {
        window?.contentViewController is NSHostingController<ControlWindowRootView>
    }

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
            window.level = model.settings.miniPlayer.floatPlayerWindowOnTop ? .floating : .normal
            window.makeKeyAndOrderFront(nil)
            NSApp.activate(ignoringOtherApps: true)
            return
        }

        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 400, height: 600),
            styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        window.title = "Lyromorph"
        window.titleVisibility = .hidden
        window.titlebarAppearsTransparent = true
        window.isMovableByWindowBackground = true
        window.backgroundColor = NSColor(calibratedRed: 0.04, green: 0.04, blue: 0.042, alpha: 1)
        window.appearance = NSAppearance(named: .darkAqua)
        window.level = model.settings.miniPlayer.floatPlayerWindowOnTop ? .floating : .normal
        window.contentMinSize = NSSize(width: 360, height: 520)
        window.contentViewController = NSHostingController(rootView: ControlWindowRootView(model: model))
        window.delegate = self
        window.isReleasedWhenClosed = false
        self.window = window
        window.center()
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    func setFloatOnTop(_ enabled: Bool) {
        window?.level = enabled ? .floating : .normal
    }

    func windowWillClose(_ notification: Notification) {
        guard let closingWindow = notification.object as? NSWindow, closingWindow === window else { return }
        window = nil
        model?.setPlayerWindowVisible(false)
    }
}

private enum ControlWindowSheet: String, Identifiable {
    case onboarding
    case license
    case updateCheck

    var id: String { rawValue }
}

private struct ControlWindowRootView: View {
    let model: AppModel

    private var activeSheet: Binding<ControlWindowSheet?> {
        Binding(
            get: {
                if model.showingOnboarding { return .onboarding }
                if model.showingLicense { return .license }
                if model.showingUpdateCheck { return .updateCheck }
                return nil
            },
            set: { newValue in
                model.showingOnboarding = newValue == .onboarding
                model.showingLicense = newValue == .license
                model.showingUpdateCheck = newValue == .updateCheck
            }
        )
    }

    var body: some View {
        PlayerView(model: model)
            .sheet(item: activeSheet) { sheet in
                switch sheet {
                case .onboarding:
                    OnboardingView(model: model)
                case .license:
                    LicenseSheetView { model.showingLicense = false }
                case .updateCheck:
                    UpdateCheckSheetView(model: model) { model.showingUpdateCheck = false }
                }
            }
    }
}
