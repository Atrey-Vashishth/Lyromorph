// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "LuminaMusicBridge",
    platforms: [.macOS(.v15)],
    products: [.library(name: "LuminaMusicBridge", targets: ["LuminaMusicBridge"])],
    dependencies: [.package(path: "../LuminaCore")],
    targets: [
        .target(name: "LuminaMusicBridge", dependencies: ["LuminaCore"]),
        .testTarget(name: "LuminaMusicBridgeTests", dependencies: ["LuminaMusicBridge"])
    ]
)
