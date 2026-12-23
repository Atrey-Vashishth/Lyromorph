import AppKit
import SwiftUI
import UniformTypeIdentifiers
import LyromorphCore

public struct LyricCardPayload: Equatable, Sendable {
    public var title: String
    public var artist: String
    public var album: String
    public var artworkData: Data?
    public var palette: ColorPalette
    public var selectedLines: [String]
    public var typography: TypographySettings
    public var aspectRatio: LyricCardAspectRatio

    public init(
        title: String,
        artist: String,
        album: String,
        artworkData: Data?,
        palette: ColorPalette,
        selectedLines: [String],
        typography: TypographySettings = TypographySettings(),
        aspectRatio: LyricCardAspectRatio = .square
    ) {
        self.title = title
        self.artist = artist
        self.album = album
        self.artworkData = artworkData
        self.palette = palette
        self.selectedLines = selectedLines
        self.typography = typography
        self.aspectRatio = aspectRatio
    }
}

public struct LyricCardView: View {
    public let payload: LyricCardPayload

    public init(payload: LyricCardPayload) {
        self.payload = payload
    }

    public var body: some View {
        let size = payload.aspectRatio.pixelSize
        let width = CGFloat(size.width)
        let height = CGFloat(size.height)
        let isStory = payload.aspectRatio == .story
        let quoteSize: CGFloat = isStory ? 62 : 52

        ZStack {
            LinearGradient(
                colors: [
                    payload.palette.primary.swiftUIColor.opacity(0.85),
                    payload.palette.secondary.swiftUIColor.opacity(0.75),
                    payload.palette.deepBackground.swiftUIColor
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )

            RadialGradient(
                colors: [
                    payload.palette.accent.swiftUIColor.opacity(0.28),
                    Color.black.opacity(0.45),
                    Color.black.opacity(0.78)
                ],
                center: .topTrailing,
                startRadius: 40,
                endRadius: max(width, height) * 0.9
            )

            VStack(alignment: .leading, spacing: isStory ? 44 : 32) {
                HStack(spacing: 28) {
                    artworkView
                        .frame(width: isStory ? 168 : 136, height: isStory ? 168 : 136)
                        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 24, style: .continuous)
                                .strokeBorder(.white.opacity(0.22), lineWidth: 1.5)
                        )
                        .shadow(color: .black.opacity(0.45), radius: 28, y: 12)

                    VStack(alignment: .leading, spacing: 8) {
                        Text(payload.title)
                            .font(.system(size: isStory ? 42 : 36, weight: .bold, design: .rounded))
                            .foregroundStyle(.white)
                            .lineLimit(2)
                        Text(payload.artist)
                            .font(.system(size: isStory ? 30 : 26, weight: .medium))
                            .foregroundStyle(.white.opacity(0.80))
                            .lineLimit(1)
                        if !payload.album.isEmpty, payload.album != "Unknown Album" {
                            Text(payload.album)
                                .font(.system(size: isStory ? 24 : 20, weight: .regular))
                                .foregroundStyle(.white.opacity(0.58))
                                .lineLimit(1)
                        }
                    }
                    Spacer(minLength: 0)
                }

                Spacer(minLength: 24)

                VStack(alignment: .leading, spacing: isStory ? 24 : 16) {
                    let count = min(4, payload.selectedLines.count)
                    let adaptiveSize = count >= 4 ? quoteSize * 0.78 : (count == 3 ? quoteSize * 0.88 : quoteSize)
                    ForEach(Array(payload.selectedLines.prefix(4).enumerated()), id: \.offset) { _, line in
                        Text(line)
                            .font(TypographyResolver.fittedFont(
                                points: adaptiveSize,
                                weight: .bold,
                                choice: payload.typography.font
                            ))
                            .foregroundStyle(.white)
                            .lineSpacing(6)
                            .lineLimit(3)
                            .minimumScaleFactor(0.65)
                    }
                }
                .padding(.vertical, 12)

                Spacer(minLength: 24)

                HStack {
                    HStack(spacing: 12) {
                        Image(systemName: "sparkles")
                            .font(.system(size: 26, weight: .semibold))
                            .foregroundStyle(payload.palette.highlight.swiftUIColor)
                        Text("Lyromorph")
                            .font(.system(size: 28, weight: .semibold, design: .rounded))
                            .foregroundStyle(.white.opacity(0.82))
                    }
                    Spacer()
                }
            }
            .padding(isStory ? 96 : 80)
        }
        .frame(width: width, height: height)
        .clipped()
    }

    @ViewBuilder
    private var artworkView: some View {
        if let data = payload.artworkData, let image = NSImage(data: data) {
            Image(nsImage: image)
                .resizable()
                .aspectRatio(contentMode: .fill)
        } else {
            ZStack {
                payload.palette.secondary.swiftUIColor
                Image(systemName: "music.note")
                    .font(.system(size: 56, weight: .light))
                    .foregroundStyle(.white.opacity(0.85))
            }
        }
    }
}

public enum LyricCardExporter {
    @MainActor
    public static func renderPNG(payload: LyricCardPayload) -> Data? {
        let view = LyricCardView(payload: payload)
        let renderer = ImageRenderer(content: view)
        renderer.scale = 1.0
        guard let cgImage = renderer.cgImage else { return nil }
        let rep = NSBitmapImageRep(cgImage: cgImage)
        return rep.representation(using: .png, properties: [:])
    }
}

public struct LyricCardExportSheet: View {
    public let track: TrackMetadata?
    public let lyrics: TimedTrackLyrics?
    public let palette: ColorPalette
    public let typography: TypographySettings
    public let initialSelectedLineIndex: Int?
    public let overrideLines: [String]?
    public let onDismiss: () -> Void

    @State private var selectedIndices: [Int] = []
    @State private var activeOverrideLines: [String]?
    @State private var aspectRatio: LyricCardAspectRatio = .square
    @State private var statusMessage = ""

    public init(
        track: TrackMetadata?,
        lyrics: TimedTrackLyrics?,
        palette: ColorPalette,
        typography: TypographySettings,
        initialSelectedLineIndex: Int? = nil,
        overrideLines: [String]? = nil,
        onDismiss: @escaping () -> Void
    ) {
        self.track = track
        self.lyrics = lyrics
        self.palette = palette
        self.typography = typography
        self.initialSelectedLineIndex = initialSelectedLineIndex
        self.overrideLines = overrideLines
        self.onDismiss = onDismiss
        _activeOverrideLines = State(initialValue: overrideLines)
    }

    private var lines: [TimedLine] {
        lyrics?.lines ?? []
    }

    private var currentPayload: LyricCardPayload {
        let chosenLines: [String]
        if let activeOverrideLines, !activeOverrideLines.isEmpty {
            chosenLines = activeOverrideLines
        } else if selectedIndices.isEmpty {
            chosenLines = lines.prefix(2).map(\.text)
        } else {
            chosenLines = selectedIndices.sorted().compactMap { index in
                index >= 0 && index < lines.count ? lines[index].text : nil
            }
        }
        return LyricCardPayload(
            title: track?.title ?? "Untitled",
            artist: track?.artist ?? "Unknown Artist",
            album: track?.album ?? "",
            artworkData: track?.artworkData,
            palette: palette,
            selectedLines: chosenLines.isEmpty ? [track?.title ?? "Lyromorph"] : chosenLines,
            typography: typography,
            aspectRatio: aspectRatio
        )
    }

    public var body: some View {
        VStack(spacing: 0) {
            HStack {
                Label("Export Lyric Card", systemImage: "square.and.arrow.up")
                    .font(.system(size: 15, weight: .semibold))
                Spacer()
                Picker("Aspect", selection: $aspectRatio) {
                    ForEach(LyricCardAspectRatio.allCases, id: \.self) { ratio in
                        Text(ratio.displayName).tag(ratio)
                    }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .frame(width: 210)
                Button("Close", action: onDismiss)
                    .keyboardShortcut(.cancelAction)
            }
            .padding(16)

            Divider().overlay(.white.opacity(0.1))

            HStack(spacing: 16) {
                VStack(alignment: .leading, spacing: 8) {
                    if let activeOverrideLines, !activeOverrideLines.isEmpty {
                        Text("Saved Quote")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.secondary)
                        VStack(alignment: .leading, spacing: 8) {
                            ForEach(Array(activeOverrideLines.enumerated()), id: \.offset) { _, text in
                                Text("\"\(text)\"")
                                    .font(.system(size: 13.5, weight: .semibold))
                                    .foregroundStyle(.primary)
                                    .padding(10)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .background(
                                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                                            .fill(palette.primary.swiftUIColor.opacity(0.22))
                                    )
                            }
                            if !lines.isEmpty {
                                Button("Switch to Current Track Lyrics") {
                                    self.activeOverrideLines = nil
                                }
                                .font(.caption.weight(.medium))
                                .controlSize(.small)
                            }
                        }
                        Spacer()
                    } else if lines.isEmpty {
                        Text("Pick 1–4 lines")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.secondary)
                        VStack(spacing: 8) {
                            Image(systemName: "text.quote")
                                .font(.system(size: 24, weight: .light))
                                .foregroundStyle(.secondary)
                            Text("No lyrics loaded for this track.\nThe card will feature the track title.")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .multilineTextAlignment(.center)
                        }
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                    } else {
                        Text("Pick 1–4 lines")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.secondary)
                        ScrollView {
                            LazyVStack(alignment: .leading, spacing: 4) {
                                ForEach(Array(lines.enumerated()), id: \.offset) { index, line in
                                    let isSelected = selectedIndices.contains(index)
                                    Button {
                                        toggleLine(index)
                                    } label: {
                                        HStack(spacing: 8) {
                                            Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                                                .foregroundStyle(isSelected ? palette.accent.swiftUIColor : .secondary)
                                            Text(line.text)
                                                .font(.system(size: 12.5))
                                                .foregroundStyle(.primary)
                                                .lineLimit(2)
                                                .multilineTextAlignment(.leading)
                                            Spacer()
                                        }
                                        .padding(.horizontal, 8)
                                        .padding(.vertical, 6)
                                        .background(
                                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                                .fill(isSelected ? palette.primary.swiftUIColor.opacity(0.22) : .clear)
                                        )
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                        }
                    }
                }
                .frame(width: 260)

                VStack {
                    Spacer()
                    let previewScale: CGFloat = aspectRatio == .story ? 0.19 : 0.28
                    let pixelSize = aspectRatio.pixelSize
                    LyricCardView(payload: currentPayload)
                        .scaleEffect(previewScale)
                        .frame(
                            width: CGFloat(pixelSize.width) * previewScale,
                            height: CGFloat(pixelSize.height) * previewScale
                        )
                        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                        .shadow(color: .black.opacity(0.45), radius: 18, y: 8)
                    Spacer()
                }
                .frame(maxWidth: .infinity)
            }
            .padding(16)

            Divider().overlay(.white.opacity(0.1))

            HStack(spacing: 10) {
                if !statusMessage.isEmpty {
                    Text(statusMessage)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Button("Copy Image") { copyToClipboard() }
                Button("Save PNG…") { savePNG() }
                    .buttonStyle(.borderedProminent)
            }
            .padding(14)
        }
        .frame(width: 680, height: 500)
        .environment(\.colorScheme, .dark)
        .onAppear {
            if let initialSelectedLineIndex, initialSelectedLineIndex < lines.count {
                selectedIndices = [initialSelectedLineIndex]
            } else if !lines.isEmpty {
                selectedIndices = Array(0..<min(2, lines.count))
            }
        }
    }

    private func toggleLine(_ index: Int) {
        if let existing = selectedIndices.firstIndex(of: index) {
            selectedIndices.remove(at: existing)
        } else if selectedIndices.count < 4 {
            selectedIndices.append(index)
        } else {
            selectedIndices.removeFirst()
            selectedIndices.append(index)
        }
    }

    private func copyToClipboard() {
        guard let png = LyricCardExporter.renderPNG(payload: currentPayload) else {
            statusMessage = "Failed to render card."
            return
        }
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.setData(png, forType: .png)
        statusMessage = "Copied to clipboard."
    }

    private func savePNG() {
        guard let png = LyricCardExporter.renderPNG(payload: currentPayload) else {
            statusMessage = "Failed to render card."
            return
        }
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.png]
        let safeTitle = (track?.title ?? "lyromorph-card")
            .replacingOccurrences(of: "/", with: "-")
        panel.nameFieldStringValue = "\(safeTitle) Lyric Card.png"
        if panel.runModal() == .OK, let url = panel.url {
            do {
                try png.write(to: url, options: .atomic)
                statusMessage = "Saved \(url.lastPathComponent)"
            } catch {
                statusMessage = "Save failed: \(error.localizedDescription)"
            }
        }
    }
}
