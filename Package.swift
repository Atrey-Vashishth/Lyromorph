// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Lyromorph",
    platforms: [.macOS(.v15)],
    products: [.executable(name: "Lyromorph", targets: ["Lyromorph"])],
    dependencies: [
        .package(path: "Packages/LuminaCore"),
        .package(path: "Packages/LuminaMusicBridge"),
        .package(path: "Packages/LuminaAudio"),
        .package(path: "Packages/LuminaLyrics"),
        .package(path: "Packages/LuminaVisuals")
    ],
    targets: [
        .executableTarget(
            name: "Lyromorph",
            dependencies: ["LuminaCore", "LuminaMusicBridge", "LuminaAudio", "LuminaLyrics", "LuminaVisuals"],
            path: "App",
            exclude: ["Info.plist", "Lyromorph.entitlements"],
            resources: [.copy("Resources")]
        ),
        .testTarget(
            name: "LyromorphAppTests",
            dependencies: ["Lyromorph"],
            path: "Tests/LyromorphAppTests"
        )
    ]
)
