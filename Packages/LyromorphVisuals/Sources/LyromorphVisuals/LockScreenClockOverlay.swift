import SwiftUI
import LyromorphCore

public struct LockScreenClockOverlay: View {
    public var palette: ColorPalette
    public init(palette: ColorPalette = .fallback) { self.palette = palette }

    public var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in
            VStack(spacing: 4) {
                Text(context.date, format: .dateTime.hour().minute())
                    .font(.system(size: 58, weight: .medium, design: .rounded))
                    .tracking(-2)
                Text(context.date, format: .dateTime.weekday(.wide).month(.wide).day())
                    .font(.system(size: 16, weight: .medium))
                    .foregroundStyle(.white.opacity(0.68))
            }
            .foregroundStyle(.white)
            .shadow(color: palette.primary.swiftUIColor.opacity(0.35), radius: 20, y: 4)
            .shadow(color: .black.opacity(0.45), radius: 2, y: 1)
            .frame(maxWidth: .infinity)
            .padding(.top, 28)
            .frame(maxHeight: .infinity, alignment: .top)
            .allowsHitTesting(false)
            .accessibilityElement(children: .combine)
        }
    }
}

#Preview("Clock") {
    ZStack {
        Color.black
        LockScreenClockOverlay()
    }
    .frame(width: 900, height: 500)
}
