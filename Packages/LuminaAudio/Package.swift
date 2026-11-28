// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "LuminaAudio",
    platforms: [.macOS(.v15)],
    products: [.library(name: "LuminaAudio", targets: ["LuminaAudio"])],
    dependencies: [.package(path: "../LuminaCore")],
    targets: [
        .target(name: "LuminaAudioRing", publicHeadersPath: "include"),
        .target(name: "LuminaAudio", dependencies: ["LuminaCore", "LuminaAudioRing"]),
        .testTarget(name: "LuminaAudioTests", dependencies: ["LuminaAudio", "LuminaAudioRing"])
    ]
)
