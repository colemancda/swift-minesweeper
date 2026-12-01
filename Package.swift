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
        .library(name: "MinesweeperSpriteKit", targets: ["MinesweeperSpriteKit"]),
    ],
    targets: [
        .target(name: "MinesweeperEngine"),
        .target(
            name: "MinesweeperSpriteKit",
            dependencies: ["MinesweeperEngine"]
        ),
        .testTarget(
            name: "MinesweeperEngineTests",
            dependencies: ["MinesweeperEngine"]
        ),
        .testTarget(
            name: "MinesweeperSpriteKitTests",
            dependencies: ["MinesweeperSpriteKit"]
        ),
    ]
)
