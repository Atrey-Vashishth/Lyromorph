// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "LuminaVisuals",
    platforms: [.macOS(.v15)],
    products: [.library(name: "LuminaVisuals", targets: ["LuminaVisuals"])],
    dependencies: [.package(path: "../LuminaCore")],
    targets: [
        .target(name: "LuminaVisuals", dependencies: ["LuminaCore"], resources: [.copy("Shaders")]),
        .testTarget(name: "LuminaVisualsTests", dependencies: ["LuminaVisuals"])
    ]
)
