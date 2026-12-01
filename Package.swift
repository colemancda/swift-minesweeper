// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "MinesweeperKit",
    platforms: [
        .iOS(.v18),
        .macOS(.v15),
    ],
    products: [
        .library(name: "MinesweeperEngine", targets: ["MinesweeperEngine"]),
    ],
    targets: [
        .target(name: "MinesweeperEngine"),
        .testTarget(
            name: "MinesweeperEngineTests",
            dependencies: ["MinesweeperEngine"]
        ),
    ]
)
