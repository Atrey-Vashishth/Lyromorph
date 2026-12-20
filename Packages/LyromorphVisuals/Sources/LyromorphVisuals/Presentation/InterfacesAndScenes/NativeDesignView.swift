import SwiftUI
import LyromorphCore

struct NativeDesignView: View {
    static let maximumBubbles = 6
    let frame: PresentationFrame

    var body: some View {
        let visibleIndices = Array(max(0, frame.lineIndex - (Self.maximumBubbles - 1))...frame.lineIndex)
            .filter { frame.lyrics.lines.indices.contains($0) }
        let liveMaps = MapMountBudget.liveMapIDs(
            for: visibleIndices.compactMap { landmarkCue(for: $0) != nil ? "\($0)" : nil }
        )

        VStack(alignment: .leading, spacing: 10) {
            ForEach(visibleIndices, id: \.self) { index in
                let line = frame.lyrics.lines[index]
                let isOutgoing = index.isMultiple(of: 2)
                let symbol = NativeExpressiveBadge.symbolName(for: line.text)
                VStack(alignment: isOutgoing ? .trailing : .leading, spacing: 8) {
                    NativeMessageBubble(
                        text: line.text,
                        isOutgoing: isOutgoing,
                        accentColor: frame.palette.primary.swiftUIColor,
                        typography: frame.typography,
                        symbolName: symbol
                    )
                    .opacity(index == frame.lineIndex ? 1 : 0.72)

                    if let landmark = landmarkCue(for: index) {
                        NativeLandmarkSlot(
                            landmark: landmark,
                            isLive: liveMaps.contains("\(index)"),
                            allowsMotion: frame.allowsAmbientMotion
                        )
                    }
                }
                .frame(maxWidth: min(520, frame.viewport.width * 0.78), alignment: isOutgoing ? .trailing : .leading)
                .frame(maxWidth: .infinity, alignment: isOutgoing ? .trailing : .leading)
            }
        }
        .padding(.horizontal, 28)
        .padding(.vertical, 24)
        .frame(maxWidth: frame.viewport.width * 0.94, maxHeight: frame.viewport.height * 0.88, alignment: .bottom)
        .clipped()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(frame.lineText)
    }

    private func landmarkCue(for lineIndex: Int) -> LandmarkCue? {
        frame.enrichment?.cues.first(where: { $0.lineIndex == lineIndex })?.landmark
    }
}
