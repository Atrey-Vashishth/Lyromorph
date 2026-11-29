// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "LyromorphMusicBridge",
    platforms: [.macOS(.v15)],
    products: [.library(name: "LyromorphMusicBridge", targets: ["LyromorphMusicBridge"])],
    dependencies: [.package(path: "../LyromorphCore")],
    targets: [
        .target(name: "LyromorphMusicBridge", dependencies: ["LyromorphCore"]),
        .testTarget(name: "LyromorphMusicBridgeTests", dependencies: ["LyromorphMusicBridge"])
    ]
)
