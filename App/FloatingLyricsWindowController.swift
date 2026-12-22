import AppKit
import SwiftUI
import LyromorphCore
import LyromorphVisuals

@MainActor
final class FloatingLyricsWindowController: NSObject, NSWindowDelegate {
    private weak var model: AppModel?
    private(set) var panel: NSPanel?

    init(model: AppModel) {
        self.model = model
        super.init()
    }

    func sync(with config: FloatingLyricsConfig) {
        if config.isEnabled {
            show(config: config)
        } else {
            hide()
        }
    }

    func show(config: FloatingLyricsConfig) {
        guard let model else { return }
        if let panel {
            panel.ignoresMouseEvents = config.clickThrough
            panel.isMovableByWindowBackground = !config.clickThrough
            position(panel, config: config)
            panel.orderFrontRegardless()
            return
        }
        let panel = NSPanel(
            contentRect: NSRect(x: 0, y: 0, width: 680, height: 110),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.level = .floating
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
        panel.ignoresMouseEvents = config.clickThrough
        panel.isMovableByWindowBackground = !config.clickThrough
        panel.isReleasedWhenClosed = false
        panel.delegate = self
        panel.contentViewController = NSHostingController(rootView: FloatingLyricsHostView(model: model))
        position(panel, config: config)
        self.panel = panel
        panel.orderFrontRegardless()
    }

    func hide() {
        panel?.orderOut(nil)
        panel?.close()
        panel = nil
    }

    func windowDidMove(_ notification: Notification) {
        guard let moving = notification.object as? NSPanel, moving === panel,
              let model,
              !model.settings.floatingLyrics.clickThrough else { return }
        let origin = moving.frame.origin
        model.settings.floatingLyrics.position = .custom
        model.settings.floatingLyrics.customOriginX = Double(origin.x)
        model.settings.floatingLyrics.customOriginY = Double(origin.y)
    }

    private func position(_ panel: NSPanel, config: FloatingLyricsConfig) {
        guard let screen = NSScreen.main ?? NSScreen.screens.first else { return }
        let visible = screen.visibleFrame
        let size = panel.frame.size
        let origin: NSPoint
        switch config.position {
        case .bottom:
            origin = NSPoint(x: visible.midX - size.width * 0.5, y: visible.minY + 28)
        case .top:
            origin = NSPoint(x: visible.midX - size.width * 0.5, y: visible.maxY - size.height - 16)
        case .custom:
            if let cx = config.customOriginX, let cy = config.customOriginY {
                let clampedX = min(max(visible.minX, CGFloat(cx)), max(visible.minX, visible.maxX - size.width))
                let clampedY = min(max(visible.minY, CGFloat(cy)), max(visible.minY, visible.maxY - size.height))
                origin = NSPoint(x: clampedX, y: clampedY)
            } else {
                origin = NSPoint(x: visible.midX - size.width * 0.5, y: visible.minY + 28)
            }
        }
        panel.setFrameOrigin(origin)
    }
}

private struct FloatingLyricsHostView: View {
    let model: AppModel

    var body: some View {
        let frame = model.frameState(for: CGSize(width: 680, height: 110))
        FloatingLyricsView(
            state: frame,
            config: model.settings.floatingLyrics,
            transport: model.transportActions(),
            onToggleClickThrough: {
                model.settings.floatingLyrics.clickThrough.toggle()
            },
            onClose: {
                model.settings.floatingLyrics.isEnabled = false
            }
        )
        .frame(width: 680, height: 110, alignment: .center)
    }
}
