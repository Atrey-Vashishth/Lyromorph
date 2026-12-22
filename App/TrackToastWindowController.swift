import AppKit
import SwiftUI
import LyromorphCore
import LyromorphVisuals

@MainActor
final class TrackToastWindowController {
    private var panel: NSPanel?
    private var dismissTask: Task<Void, Never>?

    func show(track: TrackMetadata, palette: ColorPalette, durationSeconds: Double) {
        dismissTask?.cancel()
        if let existing = panel {
            existing.orderOut(nil)
            existing.close()
            panel = nil
        }

        guard let screen = NSScreen.main ?? NSScreen.screens.first else { return }
        let visible = screen.visibleFrame
        let size = NSSize(width: 300, height: 64)
        let origin = NSPoint(x: visible.maxX - size.width - 16, y: visible.maxY - size.height - 16)

        let panel = NSPanel(
            contentRect: NSRect(origin: origin, size: size),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.level = .floating
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
        panel.ignoresMouseEvents = true
        panel.isReleasedWhenClosed = false
        panel.contentViewController = NSHostingController(
            rootView: TrackChangeToastView(track: track, palette: palette)
        )
        panel.alphaValue = 0
        self.panel = panel
        panel.orderFrontRegardless()
        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0.25
            panel.animator().alphaValue = 1
        }

        let clamped = max(1.5, min(8.0, durationSeconds))
        dismissTask = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(Int(clamped * 1_000)))
            guard !Task.isCancelled else { return }
            self?.dismiss()
        }
    }

    func dismiss() {
        dismissTask?.cancel()
        dismissTask = nil
        guard let panel else { return }
        self.panel = nil
        NSAnimationContext.runAnimationGroup({ context in
            context.duration = 0.25
            panel.animator().alphaValue = 0
        }, completionHandler: {
            MainActor.assumeIsolated {
                panel.orderOut(nil)
                panel.close()
            }
        })
    }
}
