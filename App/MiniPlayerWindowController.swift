import AppKit
import SwiftUI
import LyromorphCore
import LyromorphVisuals

@MainActor
final class MiniPlayerWindowController: NSObject, NSWindowDelegate {
    private weak var model: AppModel?
    private(set) var panel: NSPanel?

    init(model: AppModel) {
        self.model = model
        super.init()
    }

    func sync(with config: MiniPlayerConfig) {
        if config.isEnabled {
            show(config: config)
        } else {
            hide()
        }
    }

    func show(config: MiniPlayerConfig) {
        guard let model else { return }
        if let panel {
            position(panel, config: config)
            panel.orderFrontRegardless()
            return
        }
        let panel = NSPanel(
            contentRect: NSRect(x: 0, y: 0, width: 320, height: 48),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.level = .floating
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
        panel.isMovableByWindowBackground = true
        panel.isReleasedWhenClosed = false
        panel.delegate = self
        panel.contentViewController = NSHostingController(rootView: MiniPlayerHostView(model: model))
        position(panel, config: config)
        self.panel = panel
        panel.orderFrontRegardless()
    }

    func hide() {
        panel?.orderOut(nil)
        panel?.close()
        panel = nil
    }

    private func position(_ panel: NSPanel, config: MiniPlayerConfig) {
        guard let screen = NSScreen.main ?? NSScreen.screens.first else { return }
        let frame = screen.frame
        let visible = screen.visibleFrame
        let size = panel.frame.size
        let safeTop = screen.safeAreaInsets.top
        let origin: NSPoint
        if config.pinBesideNotch, safeTop > 0 {
            let y = max(visible.maxY - size.height - 6, frame.maxY - max(safeTop + 14, size.height + 6))
            let x = max(visible.minX + 12, visible.maxX - size.width - 16)
            origin = NSPoint(x: x, y: y)
        } else {
            origin = NSPoint(x: visible.maxX - size.width - 16, y: visible.maxY - size.height - 16)
        }
        panel.setFrameOrigin(origin)
    }
}

private struct MiniPlayerHostView: View {
    let model: AppModel

    var body: some View {
        let frame = model.frameState(for: CGSize(width: 320, height: 48))
        MiniPlayerPillView(
            state: frame,
            transport: model.transportActions(),
            onExpand: { model.presentControlWindow() },
            onClose: { model.settings.miniPlayer.isEnabled = false }
        )
        .frame(width: 320, height: 48)
    }
}
