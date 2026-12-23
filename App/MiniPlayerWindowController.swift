import AppKit
import SwiftUI
import LyromorphCore
import LyromorphVisuals

@MainActor
final class MiniPlayerWindowController: NSObject, NSWindowDelegate {
    private static let shadowMargin: CGFloat = 20
    private static let contentSize = NSSize(width: 320, height: 48)

    private weak var model: AppModel?
    private(set) var panel: NSPanel?
    private var isPositioning = false
    private var lastPinBesideNotch: Bool?
    private var dragPersistTask: Task<Void, Never>?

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

    func repositionForScreenChange(config: MiniPlayerConfig) {
        guard let panel, config.isEnabled else { return }
        position(panel, config: config)
    }

    func show(config: MiniPlayerConfig) {
        guard let model else { return }
        if let panel {
            if lastPinBesideNotch != config.pinBesideNotch {
                lastPinBesideNotch = config.pinBesideNotch
                var updated = config
                updated.customOriginX = nil
                updated.customOriginY = nil
                position(panel, config: updated)
            }
            panel.orderFrontRegardless()
            return
        }
        let panelSize = NSSize(
            width: Self.contentSize.width + Self.shadowMargin * 2,
            height: Self.contentSize.height + Self.shadowMargin * 2
        )
        let panel = NSPanel(
            contentRect: NSRect(origin: .zero, size: panelSize),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.appearance = NSAppearance(named: .darkAqua)
        panel.level = .floating
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
        panel.isMovableByWindowBackground = true
        panel.isReleasedWhenClosed = false
        panel.delegate = self
        panel.contentViewController = NSHostingController(rootView: MiniPlayerHostView(model: model))
        lastPinBesideNotch = config.pinBesideNotch
        position(panel, config: config)
        self.panel = panel
        panel.orderFrontRegardless()
    }

    func hide() {
        dragPersistTask?.cancel()
        dragPersistTask = nil
        lastPinBesideNotch = nil
        panel?.orderOut(nil)
        panel?.close()
        panel = nil
    }

    func windowDidMove(_ notification: Notification) {
        guard !isPositioning,
              let moving = notification.object as? NSPanel, moving === panel,
              let model else { return }
        let origin = moving.frame.origin
        dragPersistTask?.cancel()
        dragPersistTask = Task { @MainActor [weak self, weak model] in
            try? await Task.sleep(for: .milliseconds(120))
            guard !Task.isCancelled, let self, let model else { return }
            _ = self
            var updated = model.settings.miniPlayer
            updated.customOriginX = Double(origin.x)
            updated.customOriginY = Double(origin.y)
            model.settings.miniPlayer = updated
        }
    }

    private func position(_ panel: NSPanel, config: MiniPlayerConfig) {
        guard let fallbackScreen = NSScreen.main ?? NSScreen.screens.first else { return }
        let size = panel.frame.size
        let origin: NSPoint
        if let cx = config.customOriginX, let cy = config.customOriginY {
            let targetPoint = NSPoint(x: CGFloat(cx) + size.width * 0.5, y: CGFloat(cy) + size.height * 0.5)
            let screen = NSScreen.screens.first(where: { $0.frame.contains(targetPoint) }) ?? fallbackScreen
            let visible = screen.visibleFrame
            let minX = visible.minX - Self.shadowMargin
            let maxX = max(minX, visible.maxX - size.width + Self.shadowMargin)
            let minY = visible.minY - Self.shadowMargin
            let maxY = max(minY, visible.maxY - size.height + Self.shadowMargin)
            origin = NSPoint(x: min(max(minX, CGFloat(cx)), maxX), y: min(max(minY, CGFloat(cy)), maxY))
        } else {
            let frame = fallbackScreen.frame
            let visible = fallbackScreen.visibleFrame
            let safeTop = fallbackScreen.safeAreaInsets.top
            if config.pinBesideNotch, safeTop > 0 {
                let y = max(visible.maxY - size.height + Self.shadowMargin - 6, frame.maxY - max(safeTop + 14, Self.contentSize.height + 6) - Self.shadowMargin)
                let x = max(visible.minX + 12 - Self.shadowMargin, visible.maxX - Self.contentSize.width - 16 - Self.shadowMargin)
                origin = NSPoint(x: x, y: y)
            } else {
                origin = NSPoint(
                    x: visible.maxX - Self.contentSize.width - 16 - Self.shadowMargin,
                    y: visible.maxY - Self.contentSize.height - 16 - Self.shadowMargin
                )
            }
        }
        isPositioning = true
        panel.setFrameOrigin(origin)
        isPositioning = false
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
        .padding(20)
        .environment(\.colorScheme, .dark)
    }
}
