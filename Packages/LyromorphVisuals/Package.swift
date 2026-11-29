// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "LyromorphVisuals",
    platforms: [.macOS(.v15)],
    products: [.library(name: "LyromorphVisuals", targets: ["LyromorphVisuals"])],
    dependencies: [.package(path: "../LyromorphCore")],
    targets: [
        .target(name: "LyromorphVisuals", dependencies: ["LyromorphCore"], resources: [.copy("Shaders")]),
        .testTarget(name: "LyromorphVisualsTests", dependencies: ["LyromorphVisuals"])
    ]
)
