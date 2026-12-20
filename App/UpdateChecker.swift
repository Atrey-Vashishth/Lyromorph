import AppKit
import Foundation
import SwiftUI

enum UpdateCheckResult: Equatable, Sendable {
    case upToDate(current: String)
    case updateAvailable(current: String, latest: String, url: URL)
    case unavailable(String)
}

struct UpdateChecker: Sendable {
    static let latestReleaseEndpoint = URL(string: "https://api.github.com/repos/Atrey-Vashishth/Lyromorph/releases/latest")!

    private let currentVersion: String
    private let session: URLSession

    init(
        currentVersion: String = UpdateChecker.bundleVersion(),
        session: URLSession = .shared
    ) {
        self.currentVersion = currentVersion
        self.session = session
    }

    static func bundleVersion(bundle: Bundle = .main) -> String {
        if let short = bundle.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String,
           !short.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
           !short.hasPrefix("$(") {
            return short.trimmingCharacters(in: .whitespacesAndNewlines)
        }
        return "1.0.0"
    }

    func checkLatestRelease() async -> UpdateCheckResult {
        guard let currentParts = Self.parseSemanticComponents(currentVersion) else {
            return .unavailable("Could not determine the installed Lyromorph version.")
        }

        var request = URLRequest(url: Self.latestReleaseEndpoint)
        request.httpMethod = "GET"
        request.timeoutInterval = 10
        request.httpShouldHandleCookies = false
        request.cachePolicy = .reloadIgnoringLocalCacheData
        request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")

        do {
            let (data, response) = try await session.data(for: request)
            guard let http = response as? HTTPURLResponse else {
                return .unavailable("Update check returned an unexpected response.")
            }
            guard (200..<300).contains(http.statusCode) else {
                return .unavailable("GitHub returned HTTP \(http.statusCode). Try again later.")
            }
            let payload: LatestReleasePayload
            do {
                payload = try JSONDecoder().decode(LatestReleasePayload.self, from: data)
            } catch {
                return .unavailable("Could not read release information from GitHub.")
            }
            guard let rawTag = payload.tagName,
                  let normalizedLatest = Self.normalizedVersionString(rawTag),
                  let latestParts = Self.parseSemanticComponents(rawTag) else {
                return .unavailable("Release information did not include a valid version tag.")
            }
            guard let rawURL = payload.htmlURL,
                  let releaseURL = Self.validatedHTTPSURL(rawURL) else {
                return .unavailable("Release information did not include a valid HTTPS release URL.")
            }
            if Self.compare(latestParts, currentParts) > 0 {
                return .updateAvailable(current: currentVersion, latest: normalizedLatest, url: releaseURL)
            }
            return .upToDate(current: currentVersion)
        } catch {
            return .unavailable("Could not reach GitHub to check for updates. Verify your internet connection and try again.")
        }
    }

    private struct LatestReleasePayload: Decodable {
        let tagName: String?
        let htmlURL: String?

        private enum CodingKeys: String, CodingKey {
            case tagName = "tag_name"
            case htmlURL = "html_url"
        }
    }

    private static func normalizedVersionString(_ raw: String) -> String? {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        if trimmed.first == "v" || trimmed.first == "V" {
            let stripped = String(trimmed.dropFirst())
            return stripped.isEmpty ? nil : stripped
        }
        return trimmed
    }

    private static func parseSemanticComponents(_ raw: String) -> [Int]? {
        guard let normalized = normalizedVersionString(raw) else { return nil }
        let parts = normalized.split(separator: ".", omittingEmptySubsequences: false)
        guard !parts.isEmpty else { return nil }
        var numbers: [Int] = []
        numbers.reserveCapacity(parts.count)
        for part in parts {
            guard !part.isEmpty, part.allSatisfy(\.isNumber), let value = Int(part) else {
                return nil
            }
            numbers.append(value)
        }
        return numbers
    }

    private static func compare(_ lhs: [Int], _ rhs: [Int]) -> Int {
        let count = max(lhs.count, rhs.count)
        for index in 0..<count {
            let left = index < lhs.count ? lhs[index] : 0
            let right = index < rhs.count ? rhs[index] : 0
            if left != right {
                return left < right ? -1 : 1
            }
        }
        return 0
    }

    private static func validatedHTTPSURL(_ raw: String) -> URL? {
        guard let url = URL(string: raw.trimmingCharacters(in: .whitespacesAndNewlines)),
              url.scheme?.lowercased() == "https",
              let host = url.host,
              !host.isEmpty else {
            return nil
        }
        return url
    }
}

enum LicenseResource {
    static func bundledText() -> String? {
        var candidates: [URL?] = [
            Bundle.main.url(forResource: "LICENSE", withExtension: "txt"),
            Bundle.main.url(forResource: "LICENSE", withExtension: "txt", subdirectory: "Resources")
        ]
        #if SWIFT_PACKAGE
        candidates.insert(Bundle.module.url(forResource: "LICENSE", withExtension: "txt"), at: 0)
        candidates.insert(Bundle.module.url(forResource: "LICENSE", withExtension: "txt", subdirectory: "Resources"), at: 0)
        #endif
        for case let url? in candidates {
            if let text = try? String(contentsOf: url, encoding: .utf8), !text.isEmpty {
                return text
            }
        }
        return nil
    }
}

struct LicenseSheetView: View {
    let onClose: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Label("Apache License 2.0", systemImage: "doc.text")
                    .font(.headline)
                Spacer()
                Button("Close", action: onClose)
                    .keyboardShortcut(.cancelAction)
            }
            ScrollView {
                Text(LicenseResource.bundledText() ?? "License text could not be loaded from the app bundle.")
                    .font(.system(size: 11, design: .monospaced))
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(12)
            }
            .background(.quaternary.opacity(0.35), in: RoundedRectangle(cornerRadius: 10))
        }
        .padding(18)
        .frame(width: 540, height: 420)
    }
}

struct UpdateCheckSheetView: View {
    let model: AppModel
    let onClose: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Label("Check for Updates", systemImage: "arrow.down.circle")
                    .font(.headline)
                Spacer()
                Button("Close", action: onClose)
                    .keyboardShortcut(.cancelAction)
            }
            if model.isCheckingForUpdates {
                HStack(spacing: 10) {
                    ProgressView().controlSize(.small)
                    Text("Checking GitHub releases…")
                }
            } else if let result = model.updateCheckResult {
                switch result {
                case let .upToDate(current):
                    Text("Lyromorph \(current) is up to date.")
                case let .updateAvailable(current, latest, url):
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Lyromorph \(latest) is available (installed: \(current)).")
                        Button("Open Releases Page") {
                            NSWorkspace.shared.open(url)
                        }
                        .buttonStyle(.borderedProminent)
                    }
                case let .unavailable(message):
                    Text(message)
                        .foregroundStyle(.secondary)
                }
            } else {
                Text("Update checks run only when you request them.")
                    .foregroundStyle(.secondary)
            }
            HStack {
                Spacer()
                Button("Check Again") {
                    Task { await model.checkForUpdates() }
                }
                .disabled(model.isCheckingForUpdates)
            }
        }
        .padding(18)
        .frame(width: 380)
    }
}
