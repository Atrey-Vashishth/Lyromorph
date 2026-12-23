import AppKit
import SwiftUI
import LyromorphMusicBridge
import LyromorphAudio

struct OnboardingView: View {
    let model: AppModel

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            HStack(spacing: 14) {
                ZStack {
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: [Color.accentColor.opacity(0.9), Color.purple.opacity(0.75)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .frame(width: 48, height: 48)
                    Image(systemName: "sparkles")
                        .font(.system(size: 22, weight: .semibold))
                        .foregroundStyle(.white)
                }
                VStack(alignment: .leading, spacing: 3) {
                    Text("Connect Lyromorph to Apple Music or Spotify")
                        .font(.system(size: 20, weight: .bold))
                    Text("Both permissions are optional — visuals fall back cleanly without them.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            VStack(spacing: 12) {
                PermissionCard(
                    icon: "music.note.list",
                    title: "Apple Music & Spotify Automation",
                    detail: "Syncs playback position, metadata, album artwork, and transport controls.",
                    status: automationText,
                    badgeIcon: model.automationPermission == .granted ? "checkmark.circle.fill" : "exclamationmark.circle.fill",
                    granted: model.automationPermission == .granted,
                    actionTitle: model.automationPermission == .granted ? "Recheck" : "Allow Automation",
                    action: { Task { await model.requestAutomationPermission() } },
                    settingsAction: { openSettings(anchor: "Privacy_Automation") }
                )

                PermissionCard(
                    icon: "waveform",
                    title: "System Audio Recording",
                    detail: "Drives live reactive glow using only Music.app audio. Skipping uses smooth ambient breathing.",
                    status: audioText,
                    badgeIcon: model.audioPermission == .granted ? "checkmark.circle.fill" : "info.circle.fill",
                    granted: model.audioPermission == .granted,
                    actionTitle: "Check Audio Capture",
                    action: { model.requestAudioPermission() },
                    settingsAction: { openSettings(anchor: "Privacy_AudioCapture") }
                )
            }

            Divider()

            HStack {
                Text("You can change permissions anytime in Settings.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Spacer()
                Button("Close") { model.completeOnboarding() }
                    .keyboardShortcut(.cancelAction)
                    .opacity(0)
                    .frame(width: 0, height: 0)
                    .accessibilityHidden(true)
                Button("Continue") { model.completeOnboarding() }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)
                    .keyboardShortcut(.defaultAction)
            }
        }
        .padding(24)
        .frame(width: 520)
        .task { await model.refreshPermissions() }
    }

    private var automationText: String {
        switch model.automationPermission {
        case .granted: "Allowed"
        case .denied: "Denied — enable in System Settings"
        case .notDetermined: "Not requested yet"
        case .unknown: "Not playing / unavailable"
        }
    }

    private var audioText: String {
        switch model.audioPermission {
        case .granted: "Capturing Music.app"
        case .denied: "Denied — ambient fallback active"
        case .unavailable: "Ambient fallback active"
        case .unknown: "Not checked"
        }
    }

    private func openSettings(anchor: String) {
        guard let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?\(anchor)") else { return }
        NSWorkspace.shared.open(url)
    }
}

private struct PermissionCard: View {
    let icon: String
    let title: String
    let detail: String
    let status: String
    let badgeIcon: String
    let granted: Bool
    let actionTitle: String
    let action: () -> Void
    let settingsAction: () -> Void

    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            ZStack {
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(granted ? Color.green.opacity(0.16) : Color.primary.opacity(0.08))
                    .frame(width: 40, height: 40)
                Image(systemName: icon)
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(granted ? Color.green : Color.primary.opacity(0.8))
            }

            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 8) {
                    Text(title)
                        .font(.system(size: 14, weight: .semibold))
                    Spacer(minLength: 4)
                    Label(status, systemImage: badgeIcon)
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(granted ? Color.green : Color.orange)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(
                            Capsule()
                                .fill((granted ? Color.green : Color.orange).opacity(0.14))
                        )
                        .lineLimit(1)
                }

                Text(detail)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)

                HStack(spacing: 10) {
                    Button(actionTitle, action: action)
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                    Button("Open System Settings", action: settingsAction)
                        .buttonStyle(.link)
                        .font(.caption)
                }
                .padding(.top, 2)
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(.primary.opacity(0.045))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(.primary.opacity(0.09), lineWidth: 0.75)
        )
    }
}
