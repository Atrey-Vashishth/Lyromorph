import AppKit
import CoreGraphics
import SwiftUI
import LyromorphCore
import LyromorphVisuals

@MainActor
final class DesktopWallpaperWindowController {
    private weak var model: AppModel?
    private var windows: [String: NSWindow] = [:]

    init(model: AppModel) {
        self.model = model
    }

    func sync(with config: DesktopWallpaperConfig, isPlaying: Bool) {
        guard config.isEnabled else {
            hideAll()
            return
        }
        guard let model else { return }
        let alpha: CGFloat = (!isPlaying && config.dimWhenPaused) ? 0.25 : CGFloat(config.opacity)
        let screens = NSScreen.screens
        var liveIDs = Set<String>()
        for screen in screens {
            let number = screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber
            let id = number.map { "\($0.uint32Value)" } ?? "\(screen.frame.origin.x)x\(screen.frame.origin.y)"
            liveIDs.insert(id)
            if let existing = windows[id] {
                existing.setFrame(screen.frame, display: true)
                existing.alphaValue = alpha
                existing.orderBack(nil)
            } else {
                let window = NSWindow(
                    contentRect: screen.frame,
                    styleMask: [.borderless],
                    backing: .buffered,
                    defer: false
                )
                window.level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.desktopWindow)) + 1)
                window.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle]
                window.ignoresMouseEvents = true
                window.isOpaque = false
                window.backgroundColor = .clear
                window.hasShadow = false
                window.isReleasedWhenClosed = false
                window.alphaValue = alpha
                window.contentViewController = NSHostingController(rootView: DesktopWallpaperHostView(model: model))
                windows[id] = window
                window.orderBack(nil)
            }
        }
        for (id, window) in windows where !liveIDs.contains(id) {
            window.orderOut(nil)
            window.close()
            windows.removeValue(forKey: id)
        }
    }

    func hideAll() {
        for (_, window) in windows {
            window.orderOut(nil)
            window.close()
        }
        windows.removeAll()
    }
}

private struct DesktopWallpaperHostView: View {
    let model: AppModel

    var body: some View {
        GeometryReader { geometry in
            let frame = model.frameState(for: geometry.size)
            ZStack {
                UniversalBackgroundView(state: frame, isActive: model.isPlaying)
                    .ignoresSafeArea()
                if model.settings.edgeGlow.isEnabled {
                    MetalEdgeGlowView(state: frame, isActive: model.isPlaying)
                        .opacity(0.6)
                        .ignoresSafeArea()
                }
            }
        }
    }
}
