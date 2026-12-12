// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "GlidingScroll",
    platforms: [.macOS(.v14)],
    targets: [
        .target(name: "GlideCore"),
        .executableTarget(name: "GlidingScroll", dependencies: ["GlideCore"]),
        .testTarget(name: "GlideCoreTests", dependencies: ["GlideCore"]),
    ]
)
