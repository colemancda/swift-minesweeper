import CoreGraphics
import Foundation
import MinesweeperEngine
import Testing
@testable import MinesweeperSpriteKit

@MainActor
@Suite struct BoardSceneTests {

    private func scene(_ difficulty: Difficulty, size: CGSize = CGSize(width: 800, height: 600)) -> BoardScene {
        let scene = BoardScene(game: Game(difficulty: difficulty, seed: 1))
        scene.size = size
        return scene
    }

    @Test(arguments: Difficulty.presets)
    func buildsOneNodePerCell(difficulty: Difficulty) {
        #expect(scene(difficulty).cellNodeCount == difficulty.cellCount)
    }

    @Test(arguments: Difficulty.presets)
    func pointAndCoordinateRoundTrip(difficulty: Difficulty) {
        let scene = scene(difficulty)
        for coordinate in Game(difficulty: difficulty).board.coordinates {
            #expect(scene.coordinate(at: scene.position(of: coordinate)) == coordinate)
        }
    }

    @Test func rowZeroIsAtTheTop() {
        let scene = scene(.beginner)
        let top = scene.position(of: Coordinate(x: 0, y: 0))
        let bottom = scene.position(of: Coordinate(x: 0, y: 8))
        let right = scene.position(of: Coordinate(x: 8, y: 0))
        #expect(top.y > bottom.y)
        #expect(right.x > top.x)
    }

    @Test func pointsOffTheBoardHaveNoCoordinate() {
        let scene = scene(.beginner)
        let board = scene.boardSize
        #expect(scene.coordinate(at: CGPoint(x: board.width, y: 0)) == nil)
        #expect(scene.coordinate(at: CGPoint(x: 0, y: -board.height)) == nil)
        #expect(scene.coordinate(at: CGPoint(x: -board.width / 2 - 1, y: 0)) == nil)
    }

    @Test func boardFitsInsideTheView() {
        for difficulty in Difficulty.presets {
            for size in [CGSize(width: 1024, height: 768), CGSize(width: 600, height: 900), CGSize(width: 1400, height: 500)] {
                let scene = scene(difficulty, size: size)
                #expect(scene.boardSize.width <= size.width - scene.boardInset * 2 || scene.cellSize == scene.minimumCellSize)
                #expect(scene.boardSize.height <= size.height - scene.boardInset * 2 || scene.cellSize == scene.minimumCellSize)
                #expect(scene.cellSize <= scene.maximumCellSize)
            }
        }
    }

    @Test func cellSizeIsClampedAndWholePoints() {
        let small = scene(.beginner, size: CGSize(width: 2000, height: 2000))
        #expect(small.cellSize == small.maximumCellSize)
        let tiny = scene(.expert, size: CGSize(width: 200, height: 200))
        #expect(tiny.cellSize == tiny.minimumCellSize)
        let fitted = scene(.expert, size: CGSize(width: 700, height: 500))
        #expect(fitted.cellSize == fitted.cellSize.rounded(.down))
    }

    @Test func showUpdatesTiles() {
        var game = Game(difficulty: .beginner, seed: 3)
        let scene = BoardScene(game: game)
        scene.size = CGSize(width: 400, height: 400)
        #expect(scene.tile(at: Coordinate(x: 4, y: 4)) == .hidden)
        _ = game.reveal(Coordinate(x: 4, y: 4))
        _ = game.cycleMark(Coordinate(x: 0, y: 0))
        scene.show(game)
        #expect(scene.tile(at: Coordinate(x: 4, y: 4)) == .revealed(0))
        if game.board[Coordinate(x: 0, y: 0)].isHidden {
            #expect(scene.tile(at: Coordinate(x: 0, y: 0)) == .flag)
        }
    }

    @Test func showingANewSizeRebuildsNodes() {
        let scene = scene(.beginner)
        scene.show(Game(difficulty: .expert, seed: 2))
        #expect(scene.cellNodeCount == Difficulty.expert.cellCount)
        #expect(scene.coordinate(at: scene.position(of: Coordinate(x: 29, y: 15))) == Coordinate(x: 29, y: 15))
    }

    @Test func themeChangeKeepsTiles() {
        let scene = scene(.beginner)
        scene.theme = .dark
        #expect(scene.tile(at: Coordinate(x: 0, y: 0)) == .hidden)
        let red = scene.backgroundColor.cgColor.converted(to: CGColorSpace(name: CGColorSpace.sRGB)!, intent: .defaultIntent, options: nil)?.components?.first
        #expect(abs((red ?? 0) - Theme.dark.background.red) < 0.01)
    }

    /// Writes PNGs of the tile sheets and some boards when `MINESWEEPER_SNAPSHOT_DIR` is set, for checking by eye.
    @Test func writeSnapshots() throws {
        guard let path = ProcessInfo.processInfo.environment["MINESWEEPER_SNAPSHOT_DIR"] else { return }
        let directory = URL(fileURLWithPath: path)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)

        for (name, theme) in [("light", Theme.light), ("dark", Theme.dark)] {
            let factory = TileTextureFactory(theme: theme, pointSize: 32, scale: 2)
            try SnapshotRenderer.writePNG(factory.sheet, to: directory.appending(path: "sheet-\(name).png"))

            for difficulty in Difficulty.presets {
                var game = Game(difficulty: difficulty, seed: 7)
                _ = game.reveal(Coordinate(x: difficulty.width / 2, y: difficulty.height / 2))
                let hidden = game.board.coordinates.filter { game.board[$0].isHidden }
                _ = game.cycleMark(hidden[0])
                _ = game.cycleMark(hidden[1])
                _ = game.cycleMark(hidden[1])
                var lost = game
                _ = lost.reveal(lost.board.mineCoordinates.last!)

                for (state, snapshot) in [("playing", game), ("lost", lost)] {
                    let scene = BoardScene(game: snapshot, theme: theme)
                    scene.size = CGSize(width: 1000, height: 640)
                    let image = try #require(SnapshotRenderer.render(scene))
                    try SnapshotRenderer.writePNG(image, to: directory.appending(path: "board-\(difficulty.width)x\(difficulty.height)-\(state)-\(name).png"))
                }
            }
        }
    }
}

@MainActor
@Suite struct GameOverSequenceTests {

    /// A started game and a scene showing it.
    private func setUp(animates: Bool = true) -> (Game, BoardScene) {
        var game = Game(difficulty: .intermediate, seed: 12)
        _ = game.reveal(Coordinate(x: 8, y: 8))
        let scene = BoardScene(game: game)
        scene.size = CGSize(width: 600, height: 600)
        scene.animatesGameOver = animates
        scene.show(game)
        return (game, scene)
    }

    @Test func lossRevealsMinesInRingsFromTheDetonation() throws {
        var (game, scene) = setUp()
        let mines = game.board.mineCoordinates
        let detonated = try #require(mines.first)
        _ = game.reveal(detonated)
        scene.show(game)

        #expect(scene.tile(at: detonated) == .detonated)
        #expect(!scene.hasPendingTexture(at: detonated), "the mine that went off shows at once")
        for mine in mines.dropFirst() {
            #expect(scene.tile(at: mine) == .mine, "tiles report the final state straight away")
            #expect(scene.hasPendingTexture(at: mine), "but the picture waits for its ring")
        }
    }

    @Test func winFlagsAppearInRings() {
        var (game, scene) = setUp()
        for coordinate in game.board.coordinates where !game.board[coordinate].isMine {
            _ = game.reveal(coordinate)
        }
        scene.show(game)
        #expect(game.state == .won)
        let pending = game.board.mineCoordinates.filter { scene.hasPendingTexture(at: $0) }
        #expect(!pending.isEmpty)
        #expect(game.board.mineCoordinates.allSatisfy { scene.tile(at: $0) == .flag })
    }

    @Test func noSequenceWhenAnimationIsOff() throws {
        var (game, scene) = setUp(animates: false)
        let mine = try #require(game.board.mineCoordinates.first)
        _ = game.reveal(mine)
        scene.show(game)
        #expect(game.board.coordinates.allSatisfy { !scene.hasPendingTexture(at: $0) })
    }

    @Test func newGameCancelsAPendingSequence() throws {
        var (game, scene) = setUp()
        let mines = game.board.mineCoordinates
        _ = game.reveal(try #require(mines.first))
        scene.show(game)
        scene.show(game.restarted())
        #expect(mines.allSatisfy { !scene.hasPendingTexture(at: $0) })
        #expect(mines.allSatisfy { scene.tile(at: $0) == .hidden })
    }
}
