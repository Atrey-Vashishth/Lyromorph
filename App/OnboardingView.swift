import AppKit
import SwiftUI
import LyromorphMusicBridge
import LyromorphAudio

struct OnboardingView: View {
    let model: AppModel

    var body: some View {
        VStack(alignment: .leading, spacing: 22) {
            Label("Connect Lyromorph to Apple Music", systemImage: "music.note")
                .font(.system(size: 22, weight: .bold))
            Text("Lyromorph reads playback and analyzes only Music.app audio. Both permissions are optional; visuals degrade cleanly without them.")
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            PermissionRow(
                title: "Apple Music Automation",
                detail: "Synchronizes position, metadata, artwork, and transport controls.",
                status: automationText,
                granted: model.automationPermission == .granted,
                actionTitle: "Allow Automation"
            ) {
                Task { await model.requestAutomationPermission() }
            }
            Button("Open Automation Settings") {
                openSettings(anchor: "Privacy_Automation")
            }
            .font(.caption)

            PermissionRow(
                title: "System Audio Recording",
                detail: "Drives reactive glow. Skipping uses a smooth ambient breathing signal instead.",
                status: audioText,
                granted: model.audioPermission == .granted,
                actionTitle: "Check Audio Capture"
            ) {
                model.requestAudioPermission()
            }
            Button("Open Audio Recording Settings") {
                openSettings(anchor: "Privacy_AudioCapture")
            }
            .font(.caption)

            HStack {
                Spacer()
                Button("Continue") { model.completeOnboarding() }
                    .buttonStyle(.borderedProminent)
            }
        }
        .padding(28)
        .frame(width: 500)
        .task { await model.refreshPermissions() }
    }

    private var automationText: String {
        switch model.automationPermission {
        case .granted: "Allowed"
        case .denied: "Denied — enable in System Settings"
        case .notDetermined: "Not requested"
        case .unknown: "Not playing / unavailable"
        }
    }

    private var audioText: String {
        switch model.audioPermission {
        case .granted: "Capturing Music.app"
        case .denied: "Denied — ambient fallback active"
        case .unavailable: "Music output unavailable — ambient fallback"
        case .unknown: "Not checked"
        }
    }

    private func openSettings(anchor: String) {
        guard let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?\(anchor)") else { return }
        NSWorkspace.shared.open(url)
    }
}

private struct PermissionRow: View {
    let title: String
    let detail: String
    let status: String
    let granted: Bool
    let actionTitle: String
    let action: () -> Void

    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            Image(systemName: granted ? "checkmark.circle.fill" : "circle")
                .foregroundStyle(granted ? .green : .secondary)
                .font(.system(size: 22))
            VStack(alignment: .leading, spacing: 5) {
                Text(title).font(.headline)
                Text(detail).font(.caption).foregroundStyle(.secondary)
                Text(status).font(.caption).foregroundStyle(granted ? .green : .orange)
                Button(actionTitle, action: action)
            }
        }
    }
}
