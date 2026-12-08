import MapKit
import SwiftUI
import LyromorphCore

public struct MessagesMapThemeView: VisualizerTheme {
    public let id = "messages-map"
    public let displayName = "Messages + Map"
    public let state: VisualizerFrameState

    public init(state: VisualizerFrameState) { self.state = state }

    public var body: some View {
        ZStack {
            Color(red: 0.005, green: 0.005, blue: 0.008).ignoresSafeArea()
            if let lyrics = state.lyrics, !lyrics.lines.isEmpty {
                let position = state.playback.position
                let visible = lyrics.lines.indices.filter { lyrics.lines[$0].start <= position + 0.02 }.suffix(6)
                let liveMaps = MapMountBudget.liveMapIDs(for: visible.compactMap { landmarkCue(for: $0, lyrics: lyrics) != nil ? "\($0)" : nil })
                ScrollViewReader { proxy in
                    ScrollView {
                        LazyVStack(spacing: 12) {
                            ForEach(Array(visible), id: \.self) { lineIndex in
                                let line = lyrics.lines[lineIndex]
                                VStack(alignment: lineIndex.isMultiple(of: 2) ? .trailing : .leading, spacing: 8) {
                                    Text(line.text)
                                        .font(.system(size: 19, weight: .medium, design: .rounded))
                                        .foregroundStyle(.white)
                                        .padding(.horizontal, 16)
                                        .padding(.vertical, 11)
                                        .background(
                                            lineIndex.isMultiple(of: 2) ? state.palette.primary.swiftUIColor : Color(red: 0.149, green: 0.149, blue: 0.161),
                                            in: RoundedRectangle(cornerRadius: 19, style: .continuous)
                                        )
                                    if let landmark = landmarkCue(for: lineIndex, lyrics: lyrics) {
                                        if liveMaps.contains("\(lineIndex)") {
                                            LandmarkMapCard(landmark: landmark, allowsMotion: state.allowsAmbientMotion)
                                        } else {
                                            LandmarkPlaceholder(landmark: landmark)
                                        }
                                    }
                                }
                                .frame(maxWidth: 520, alignment: lineIndex.isMultiple(of: 2) ? .trailing : .leading)
                                .frame(maxWidth: .infinity, alignment: lineIndex.isMultiple(of: 2) ? .trailing : .leading)
                                .id(lineIndex)
                            }
                            if showsTypingIndicator(lyrics) {
                                TypingIndicatorBubble(allowsMotion: state.allowsAmbientMotion)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                            }
                        }
                        .padding(.horizontal, 28)
                        .padding(.top, state.showsClock ? 150 : 44)
                        .padding(.bottom, 60)
                    }
                    .onChange(of: visible.last) { _, newValue in
                        guard let newValue else { return }
                        if state.allowsAmbientMotion {
                            withAnimation(.smooth(duration: 0.45)) { proxy.scrollTo(newValue, anchor: .bottom) }
                        } else {
                            proxy.scrollTo(newValue, anchor: .bottom)
                        }
                    }
                }
            } else if state.lyrics?.quality == .instrumental,
                      let landmark = state.enrichment?.cues.compactMap(\.landmark).first {
                VStack(spacing: 24) {
                    LandmarkMapCard(landmark: landmark, allowsMotion: state.allowsAmbientMotion)
                        .frame(maxWidth: 560)
                    VisualEmptyState(quality: .instrumental, palette: state.palette)
                }
                .padding(32)
            } else {
                VisualEmptyState(quality: state.lyrics?.quality, palette: state.palette, hasTrack: state.playback.track != nil)
            }
        }
        .id(state.playback.track?.persistentID)
    }

    private func landmarkCue(for line: Int, lyrics: TimedTrackLyrics) -> LandmarkCue? {
        if let landmark = state.enrichment?.cues.first(where: { $0.lineIndex == line })?.landmark { return landmark }
        if lyrics.quality == .instrumental { return state.enrichment?.cues.first?.landmark }
        return nil
    }

    private func showsTypingIndicator(_ lyrics: TimedTrackLyrics) -> Bool {
        guard let next = LyricsTimeline.upcomingLine(in: lyrics, at: state.playback.position) else { return false }
        let delta = lyrics.lines[next].start - state.playback.position
        return delta > 0 && delta <= 1.6
    }
}

private struct LandmarkMapCard: View {
    let landmark: LandmarkCue
    let allowsMotion: Bool
    @State private var cameraPosition: MapCameraPosition

    init(landmark: LandmarkCue, allowsMotion: Bool) {
        self.landmark = landmark
        self.allowsMotion = allowsMotion
        _cameraPosition = State(initialValue: .camera(Self.camera(landmark, heading: landmark.heading)))
    }

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30.0, paused: !allowsMotion)) { context in
            Map(position: $cameraPosition) {
                Marker(landmark.name, coordinate: CLLocationCoordinate2D(latitude: landmark.coordinate.latitude, longitude: landmark.coordinate.longitude))
            }
            .mapStyle(.imagery(elevation: .realistic))
            .frame(height: 220)
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay(alignment: .bottomLeading) {
                Text(landmark.name)
                    .font(.system(size: 14, weight: .semibold))
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(.regularMaterial, in: Capsule())
                    .padding(12)
            }
            .onChange(of: context.date) { _, date in
                guard allowsMotion else { return }
                let drift = sin(date.timeIntervalSinceReferenceDate / 12) * 8
                cameraPosition = .camera(Self.camera(landmark, heading: landmark.heading + drift))
            }
        }
        .frame(height: 220)
    }

    private static func camera(_ landmark: LandmarkCue, heading: Double) -> MapCamera {
        MapCamera(
            centerCoordinate: CLLocationCoordinate2D(latitude: landmark.coordinate.latitude, longitude: landmark.coordinate.longitude),
            distance: landmark.altitude,
            heading: heading,
            pitch: landmark.pitch
        )
    }
}

private struct LandmarkPlaceholder: View {
    let landmark: LandmarkCue
    var body: some View {
        Label(landmark.name, systemImage: "map.fill")
            .font(.system(size: 15, weight: .medium))
            .foregroundStyle(.white.opacity(0.75))
            .frame(maxWidth: .infinity, minHeight: 90)
            .background(Color(red: 0.06, green: 0.07, blue: 0.09), in: RoundedRectangle(cornerRadius: 18))
    }
}

private struct TypingIndicatorBubble: View {
    let allowsMotion: Bool
    var body: some View {
        TimelineView(.animation(minimumInterval: 0.25, paused: !allowsMotion)) { context in
            let phase = allowsMotion ? Int(context.date.timeIntervalSinceReferenceDate * 4) % 3 : 0
            HStack(spacing: 5) {
                ForEach(0..<3, id: \.self) { index in
                    Circle()
                        .fill(.white.opacity(index == phase ? 0.9 : 0.35))
                        .frame(width: 7, height: 7)
                }
            }
            .padding(.horizontal, 17)
            .padding(.vertical, 15)
            .background(Color(red: 0.149, green: 0.149, blue: 0.161), in: Capsule())
        }
    }
}

#if DEBUG
#Preview("Messages + Map") {
    MessagesMapThemeView(state: .previewFastVocals)
        .frame(width: 1_000, height: 750)
}
#endif
