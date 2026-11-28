// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "LuminaLyrics",
    platforms: [.macOS(.v15)],
    products: [.library(name: "LuminaLyrics", targets: ["LuminaLyrics"])],
    dependencies: [.package(path: "../LuminaCore")],
    targets: [
        .target(name: "LuminaLyrics", dependencies: ["LuminaCore"]),
        .testTarget(name: "LuminaLyricsTests", dependencies: ["LuminaLyrics"])
    ]
)
