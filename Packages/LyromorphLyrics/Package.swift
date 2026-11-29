// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "LyromorphLyrics",
    platforms: [.macOS(.v15)],
    products: [.library(name: "LyromorphLyrics", targets: ["LyromorphLyrics"])],
    dependencies: [.package(path: "../LyromorphCore")],
    targets: [
        .target(name: "LyromorphLyrics", dependencies: ["LyromorphCore"]),
        .testTarget(name: "LyromorphLyricsTests", dependencies: ["LyromorphLyrics"])
    ]
)
