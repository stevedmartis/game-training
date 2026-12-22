// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "GameTrainingCore",
    platforms: [
        .iOS(.v17),
        .macOS(.v14)
    ],
    products: [
        .library(
            name: "GameTrainingCore",
            targets: ["GameTrainingCore"]
        ),
    ],
    targets: [
        .target(
            name: "GameTrainingCore",
            dependencies: [],
            resources: [
                .process("Resources")
            ]
        ),
        .testTarget(
            name: "GameTrainingCoreTests",
            dependencies: ["GameTrainingCore"]
        ),
    ]
)
