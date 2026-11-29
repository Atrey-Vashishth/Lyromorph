// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Lyromorph",
    platforms: [.macOS(.v15)],
    products: [.executable(name: "Lyromorph", targets: ["Lyromorph"])],
    dependencies: [
        .package(path: "Packages/LyromorphCore"),
        .package(path: "Packages/LyromorphMusicBridge"),
        .package(path: "Packages/LyromorphAudio"),
        .package(path: "Packages/LyromorphLyrics"),
        .package(path: "Packages/LyromorphVisuals")
    ],
    targets: [
        .executableTarget(
            name: "Lyromorph",
            dependencies: ["LyromorphCore", "LyromorphMusicBridge", "LyromorphAudio", "LyromorphLyrics", "LyromorphVisuals"],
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
