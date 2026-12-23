import SwiftUI
import LyromorphCore

public enum MetalFramePacing {
    public static func clampedFPS(_ value: Int) -> Int {
        min(120, max(30, value))
    }
}

public extension DiagnosticsSnapshot {
    var formattedFPS: String {
        "\(Int(deliveredFPS.rounded())) fps"
    }

    var formattedOffset: String {
        let milliseconds = Int((lyricOffsetSeconds * 1_000.0).rounded())
        if milliseconds == 0 { return "0 ms" }
        return milliseconds > 0 ? "+\(milliseconds) ms" : "\(milliseconds) ms"
    }
}

public struct DiagnosticsOverlayView: View {
    public var snapshot: DiagnosticsSnapshot

    public init(snapshot: DiagnosticsSnapshot) {
        self.snapshot = snapshot
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            row(label: "FPS", value: "\(snapshot.formattedFPS) / \(snapshot.targetFPS)")
            row(label: "Audio", value: snapshot.audioSource)
            row(label: "Power", value: snapshot.powerMode)
            if let bpm = snapshot.detectedBPM {
                row(label: "BPM", value: "\(Int(bpm.rounded()))")
            }
            row(label: "Lyrics", value: snapshot.lyricsProvider)
            row(label: "Offset", value: snapshot.formattedOffset)
        }
        .font(.system(size: 11, weight: .medium, design: .monospaced))
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(.black.opacity(0.68))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .strokeBorder(.white.opacity(0.16), lineWidth: 1)
        )
        .foregroundStyle(.white.opacity(0.92))
        .allowsHitTesting(false)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(accessibilitySummary)
    }

    private var accessibilitySummary: String {
        var parts = [
            "Diagnostics: \(snapshot.formattedFPS) of \(snapshot.targetFPS) fps",
            "audio \(snapshot.audioSource)",
            "power \(snapshot.powerMode)"
        ]
        if let bpm = snapshot.detectedBPM {
            parts.append("\(Int(bpm.rounded())) BPM")
        }
        parts.append("lyrics \(snapshot.lyricsProvider)")
        parts.append("offset \(snapshot.formattedOffset)")
        return parts.joined(separator: ", ")
    }

    private func row(label: String, value: String) -> some View {
        HStack(spacing: 10) {
            Text(label)
                .foregroundStyle(.white.opacity(0.58))
                .frame(width: 46, alignment: .leading)
            Text(value)
                .foregroundStyle(.white)
                .lineLimit(1)
        }
    }
}
