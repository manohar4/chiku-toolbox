// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "ChikuToolbox",
    platforms: [.macOS(.v14)],
    targets: [
        .target(name: "ChikuCore", path: "Sources/ChikuCore"),
        .executableTarget(
            name: "ChikuToolbox",
            dependencies: ["ChikuCore"],
            path: "Sources/ChikuToolbox"
        ),
        .testTarget(
            name: "ChikuCoreTests",
            dependencies: ["ChikuCore"],
            path: "Tests/ChikuCoreTests"
        )
    ]
)
