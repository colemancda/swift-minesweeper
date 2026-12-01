import CoreGraphics
import MinesweeperEngine
import SpriteKit
import Testing
@testable import MinesweeperSpriteKit

@MainActor
@Suite struct EffectsTests {

    private func setUp(animates: Bool = true) -> (Game, BoardScene) {
        let game = Game(difficulty: .expert, seed: 5)
        let scene = BoardScene(game: game)
        scene.size = CGSize(width: 1000, height: 600)
        scene.animatesEffects = animates
        return (game, scene)
    }

    private func children(named name: String, in scene: BoardScene) -> [SKNode] {
        scene.children.filter { $0.name == name }
    }

    @Test func revealCascadesWaveByWave() throws {
        var (game, scene) = setUp()
        let events = game.reveal(Coordinate(x: 15, y: 8))
        guard case let .revealed(waves) = events.first, waves.count > 2 else {
            Issue.record("expected a multi-wave reveal")
            return
        }
        scene.show(game, events: events)
        for coordinate in waves.flatMap(\.self) {
            #expect(scene.tile(at: coordinate) == Tile(cell: game.board[coordinate], at: coordinate, state: game.state))
        }
        let last = try #require(waves.last?.first)
        #expect(scene.hasPendingTexture(at: last), "later waves wait their turn")
    }

    @Test func revealWithoutAnimationIsImmediate() {
        var (game, scene) = setUp(animates: false)
        let events = game.reveal(Coordinate(x: 15, y: 8))
        scene.show(game, events: events)
        #expect(game.board.coordinates.allSatisfy { !scene.hasPendingTexture(at: $0) })
    }

    @Test func explosionOnLoss() throws {
        var (game, scene) = setUp()
        scene.show(game, events: game.reveal(Coordinate(x: 15, y: 8)))
        let mine = try #require(game.board.mineCoordinates.first)
        scene.show(game, events: game.reveal(mine))
        #expect(children(named: BoardScene.explosionName, in: scene).count == 1)
        #expect(children(named: BoardScene.confettiName, in: scene).isEmpty)
    }

    @Test func confettiOnWin() {
        var (game, scene) = setUp()
        var events: [GameEvent] = []
        for coordinate in game.board.coordinates where !game.isOver {
            if game.board.hasMines, game.board[coordinate].isMine { continue }
            events = game.reveal(coordinate)
            if game.board.hasMines, !events.isEmpty, game.state == .playing {
                scene.show(game)
            }
        }
        #expect(game.state == .won)
        scene.show(game, events: events)
        #expect(children(named: BoardScene.confettiName, in: scene).count == 1)
    }

    @Test func noEffectsWhenAnimationIsOff() throws {
        var (game, scene) = setUp(animates: false)
        scene.show(game, events: game.reveal(Coordinate(x: 15, y: 8)))
        let mine = try #require(game.board.mineCoordinates.first)
        scene.show(game, events: game.reveal(mine))
        #expect(children(named: BoardScene.explosionName, in: scene).isEmpty)
    }
}
