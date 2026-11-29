// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "LyromorphAudio",
    platforms: [.macOS(.v15)],
    products: [.library(name: "LyromorphAudio", targets: ["LyromorphAudio"])],
    dependencies: [.package(path: "../LyromorphCore")],
    targets: [
        .target(name: "LyromorphAudioRing", publicHeadersPath: "include"),
        .target(name: "LyromorphAudio", dependencies: ["LyromorphCore", "LyromorphAudioRing"]),
        .testTarget(name: "LyromorphAudioTests", dependencies: ["LyromorphAudio", "LyromorphAudioRing"])
    ]
)
