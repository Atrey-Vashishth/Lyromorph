import AppKit
import SwiftUI
import LyromorphCore
import LyromorphVisuals

@MainActor
final class FloatingLyricsWindowController: NSObject, NSWindowDelegate {
    private static let shadowMargin: CGFloat = 20
    private static let contentSize = NSSize(width: 680, height: 110)

    private weak var model: AppModel?
    private(set) var panel: NSPanel?
    private var isPositioning = false
    private var isSavingFromDrag = false
    private var dragPersistTask: Task<Void, Never>?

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

    func repositionForScreenChange(config: FloatingLyricsConfig) {
        guard let panel, config.isEnabled else { return }
        position(panel, config: config)
    }

    func show(config: FloatingLyricsConfig) {
        guard let model else { return }
        if let panel {
            panel.ignoresMouseEvents = config.clickThrough
            panel.isMovableByWindowBackground = !config.clickThrough
            if !isSavingFromDrag {
                position(panel, config: config)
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
        dragPersistTask?.cancel()
        dragPersistTask = nil
        panel?.orderOut(nil)
        panel?.close()
        panel = nil
    }

    func windowDidMove(_ notification: Notification) {
        guard !isPositioning,
              let moving = notification.object as? NSPanel, moving === panel,
              let model,
              !model.settings.floatingLyrics.clickThrough else { return }
        let origin = moving.frame.origin
        dragPersistTask?.cancel()
        dragPersistTask = Task { @MainActor [weak self, weak model] in
            try? await Task.sleep(for: .milliseconds(120))
            guard !Task.isCancelled, let self, let model else { return }
            self.isSavingFromDrag = true
            var updated = model.settings.floatingLyrics
            updated.position = .custom
            updated.customOriginX = Double(origin.x)
            updated.customOriginY = Double(origin.y)
            model.settings.floatingLyrics = updated
            self.isSavingFromDrag = false
        }
    }

    private func position(_ panel: NSPanel, config: FloatingLyricsConfig) {
        guard let fallbackScreen = NSScreen.main ?? NSScreen.screens.first else { return }
        let size = panel.frame.size
        let origin: NSPoint
        switch config.position {
        case .bottom:
            let visible = fallbackScreen.visibleFrame
            origin = NSPoint(x: visible.midX - size.width * 0.5, y: visible.minY + 8)
        case .top:
            let visible = fallbackScreen.visibleFrame
            origin = NSPoint(x: visible.midX - size.width * 0.5, y: visible.maxY - size.height + 4)
        case .custom:
            if let cx = config.customOriginX, let cy = config.customOriginY {
                let targetPoint = NSPoint(x: CGFloat(cx) + size.width * 0.5, y: CGFloat(cy) + size.height * 0.5)
                let matchingScreen = NSScreen.screens.first(where: { $0.frame.contains(targetPoint) }) ?? fallbackScreen
                let visible = matchingScreen.visibleFrame
                let clampedX = min(max(visible.minX - Self.shadowMargin, CGFloat(cx)), max(visible.minX - Self.shadowMargin, visible.maxX - size.width + Self.shadowMargin))
                let clampedY = min(max(visible.minY - Self.shadowMargin, CGFloat(cy)), max(visible.minY - Self.shadowMargin, visible.maxY - size.height + Self.shadowMargin))
                origin = NSPoint(x: clampedX, y: clampedY)
            } else {
                let visible = fallbackScreen.visibleFrame
                origin = NSPoint(x: visible.midX - size.width * 0.5, y: visible.minY + 8)
            }
        }
        isPositioning = true
        panel.setFrameOrigin(origin)
        isPositioning = false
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
        .padding(20)
        .environment(\.colorScheme, .dark)
        .modifier(ConditionalLyricTranslationModifier(model: model, isEnabled: !model.isPlayerWindowVisible))
    }
}
