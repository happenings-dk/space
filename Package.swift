// swift-tools-version: 6.0

import PackageDescription

let package = Package(
    name: "Space",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .executable(name: "Space", targets: ["Space"])
    ],
    targets: [
        .executableTarget(
            name: "Space",
            path: "Sources/Space"
        ),
        .testTarget(
            name: "SpaceTests",
            dependencies: ["Space"],
            path: "Tests/SpaceTests"
        )
    ]
)
