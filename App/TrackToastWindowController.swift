import AppKit
import Observation
import SwiftUI
import LyromorphCore
import LyromorphVisuals

@MainActor
@Observable
private final class TrackToastState {
    var track: TrackMetadata
    var palette: ColorPalette

    init(track: TrackMetadata, palette: ColorPalette) {
        self.track = track
        self.palette = palette
    }
}

@MainActor
final class TrackToastWindowController {
    private static let shadowMargin: CGFloat = 20
    private static let contentSize = NSSize(width: 300, height: 64)

    private var panel: NSPanel?
    private var state: TrackToastState?
    private var dismissTask: Task<Void, Never>?

    func show(track: TrackMetadata, palette: ColorPalette, durationSeconds: Double, offsetBelowMiniPlayer: Bool = false) {
        dismissTask?.cancel()
        if let existing = panel {
            existing.orderOut(nil)
            existing.close()
            panel = nil
        }

        guard let screen = NSScreen.main ?? NSScreen.screens.first else { return }
        let visible = screen.visibleFrame
        let panelSize = NSSize(
            width: Self.contentSize.width + Self.shadowMargin * 2,
            height: Self.contentSize.height + Self.shadowMargin * 2
        )
        let extraOffset: CGFloat = offsetBelowMiniPlayer ? 62 : 0
        let origin = NSPoint(
            x: visible.maxX - Self.contentSize.width - 16 - Self.shadowMargin,
            y: visible.maxY - Self.contentSize.height - 16 - Self.shadowMargin - extraOffset
        )

        let toastState = TrackToastState(track: track, palette: palette)
        self.state = toastState

        let panel = NSPanel(
            contentRect: NSRect(origin: origin, size: panelSize),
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
        panel.ignoresMouseEvents = true
        panel.isReleasedWhenClosed = false
        panel.contentViewController = NSHostingController(
            rootView: TrackToastHostView(state: toastState)
        )
        let reduceMotion = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        panel.alphaValue = reduceMotion ? 1 : 0
        self.panel = panel
        panel.orderFrontRegardless()
        if !reduceMotion {
            NSAnimationContext.runAnimationGroup { context in
                context.duration = 0.25
                panel.animator().alphaValue = 1
            }
        }

        let clamped = max(1.5, min(8.0, durationSeconds))
        dismissTask = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(Int(clamped * 1_000)))
            guard !Task.isCancelled else { return }
            self?.dismiss()
        }
    }

    func update(track: TrackMetadata?, palette: ColorPalette) {
        guard let state, panel != nil else { return }
        if let track, state.track.persistentID == track.persistentID {
            state.track = track
        }
        state.palette = palette
    }

    func dismiss() {
        dismissTask?.cancel()
        dismissTask = nil
        state = nil
        guard let panel else { return }
        self.panel = nil
        let reduceMotion = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        if reduceMotion {
            panel.orderOut(nil)
            panel.close()
        } else {
            NSAnimationContext.runAnimationGroup({ context in
                context.duration = 0.2
                panel.animator().alphaValue = 0
            }, completionHandler: {
                MainActor.assumeIsolated {
                    panel.orderOut(nil)
                    panel.close()
                }
            })
        }
    }
}

private struct TrackToastHostView: View {
    let state: TrackToastState

    var body: some View {
        TrackChangeToastView(track: state.track, palette: state.palette)
            .frame(width: 300, height: 64)
            .padding(20)
            .environment(\.colorScheme, .dark)
    }
}
