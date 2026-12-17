import MapKit
import SwiftUI
import LyromorphCore

struct LandmarkSceneCard: View {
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
