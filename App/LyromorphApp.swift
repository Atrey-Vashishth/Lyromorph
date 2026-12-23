import AppKit
import SwiftUI

@main
struct LyromorphApp: App {
    @State private(set) var model: AppModel

    init() {
        self.init(model: AppModel())
    }

    init(model: AppModel) {
        _model = State(initialValue: model)
        Task { await model.start() }
    }

    var body: some Scene {
        MenuBarExtra {
            MenuBarContentView(model: model)
        } label: {
            if let ticker = model.activeMenuBarTicker {
                HStack(spacing: 4) {
                    if model.settings.notificationToast.showMenuBarWaveform && model.isPlaying {
                        Image(nsImage: Self.waveformTemplateImage(levels: model.menuBarWaveformLevels))
                    } else {
                        Image(systemName: "sparkles")
                    }
                    Text(ticker)
                }
            } else if model.settings.notificationToast.showMenuBarWaveform && model.isPlaying {
                Image(nsImage: Self.waveformTemplateImage(levels: model.menuBarWaveformLevels))
                    .accessibilityLabel("Lyromorph")
            } else {
                Image(systemName: "sparkles")
                    .accessibilityLabel("Lyromorph")
            }
        }
        .menuBarExtraStyle(.menu)

        Settings {
            SettingsView(model: model)
        }
    }

    private static func waveformTemplateImage(levels: [Double]) -> NSImage {
        let size = NSSize(width: 18, height: 14)
        let image = NSImage(size: size, flipped: false) { rect in
            NSColor.labelColor.setFill()
            let barWidth: CGFloat = 2.5
            let gap: CGFloat = 2.0
            let totalWidth = barWidth * 4 + gap * 3
            let startX = (rect.width - totalWidth) * 0.5
            for index in 0..<4 {
                let raw = index < levels.count ? levels[index] : 0.3
                let clamped = CGFloat(min(1.0, max(0.15, raw)))
                let barHeight = max(3, min(13, 3 + clamped * 10))
                let x = startX + CGFloat(index) * (barWidth + gap)
                let y = (rect.height - barHeight) * 0.5
                let path = NSBezierPath(
                    roundedRect: NSRect(x: x, y: y, width: barWidth, height: barHeight),
                    xRadius: barWidth * 0.5,
                    yRadius: barWidth * 0.5
                )
                path.fill()
            }
            return true
        }
        image.isTemplate = true
        return image
    }
}
