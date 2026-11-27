// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "HandTrackingKit",
    platforms: [
        .iOS(.v17),
        .macOS(.v14),
        .visionOS(.v1)
    ],
    products: [
        .library(
            name: "HandTrackingKit",
            targets: ["HandTrackingKit"]
        )
    ],
    targets: [
        .target(
            name: "HandTrackingKit"
        ),
        .testTarget(
            name: "HandTrackingKitTests",
            dependencies: ["HandTrackingKit"]
        )
    ]
)
