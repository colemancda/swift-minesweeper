import CoreGraphics
import MinesweeperEngine
import Testing
@testable import MinesweeperSpriteKit

/// Records what the scene reports and plays it into a game, like the app's controller does.
@MainActor
private final class Recorder: BoardSceneDelegate {

    var game: Game

    var actions: [BoardAction] = []

    var pressing: [Bool] = []

    init(game: Game) {
        self.game = game
    }

    func boardScene(_ scene: BoardScene, didRequest action: BoardAction) {
        actions.append(action)
        switch action {
        case let .primary(c): _ = game.primaryAction(c)
        case let .secondary(c): _ = game.cycleMark(c)
        case let .chord(c): _ = game.chord(c)
        }
        scene.show(game)
    }

    func boardScene(_ scene: BoardScene, isPressingChanged isPressing: Bool) {
        pressing.append(isPressing)
    }
}

@MainActor
@Suite struct BoardInputTests {

    private let recorder: Recorder

    private let scene: BoardScene

    init() {
        recorder = Recorder(game: Game(difficulty: .beginner, seed: 4))
        scene = BoardScene(game: recorder.game)
        scene.size = CGSize(width: 500, height: 500)
        scene.boardDelegate = recorder
    }

    private func point(_ x: Int, _ y: Int) -> CGPoint {
        scene.position(of: Coordinate(x: x, y: y))
    }

    /// Opens the board with a tap in the middle and returns a revealed number that still has hidden neighbours.
    private func openBoard() throws -> Coordinate {
        scene.beginPress(.primary, at: point(4, 4))
        scene.endPress(at: point(4, 4))
        let board = recorder.game.board
        return try #require(board.coordinates.first { c in
            board[c].isRevealed && board[c].adjacentMines > 0 && board.neighbors(of: c).contains { board[$0].isHidden }
        })
    }

    @Test func pressSinksCellAndReleaseReveals() {
        scene.beginPress(.primary, at: point(2, 3))
        #expect(scene.tile(at: Coordinate(x: 2, y: 3)) == .pressed)
        #expect(recorder.actions.isEmpty, "nothing happens until release")
        scene.endPress(at: point(2, 3))
        #expect(recorder.actions == [.primary(Coordinate(x: 2, y: 3))])
        #expect(recorder.pressing == [true, false])
        #expect(scene.tile(at: Coordinate(x: 2, y: 3)) != .pressed)
    }

    @Test func draggingMovesThePress() {
        scene.beginPress(.primary, at: point(0, 0))
        scene.movePress(to: point(1, 0))
        #expect(scene.tile(at: Coordinate(x: 0, y: 0)) == .hidden)
        #expect(scene.tile(at: Coordinate(x: 1, y: 0)) == .pressed)
        scene.endPress(at: point(1, 0))
        #expect(recorder.actions == [.primary(Coordinate(x: 1, y: 0))])
    }

    @Test func releasingOffTheBoardDoesNothing() {
        scene.beginPress(.primary, at: point(0, 0))
        let offBoard = CGPoint(x: -scene.boardSize.width, y: 0)
        scene.movePress(to: offBoard)
        #expect(scene.tile(at: Coordinate(x: 0, y: 0)) == .hidden)
        scene.endPress(at: offBoard)
        #expect(recorder.actions.isEmpty)
        #expect(recorder.pressing == [true, false])
    }

    @Test func cancelDoesNothing() {
        scene.beginPress(.primary, at: point(0, 0))
        scene.cancelPress()
        #expect(recorder.actions.isEmpty)
        #expect(scene.tile(at: Coordinate(x: 0, y: 0)) == .hidden)
    }

    @Test func secondaryActsAtOnce() {
        scene.requestSecondary(at: point(5, 5))
        #expect(recorder.actions == [.secondary(Coordinate(x: 5, y: 5))])
        #expect(scene.tile(at: Coordinate(x: 5, y: 5)) == .flag)
        #expect(recorder.pressing.isEmpty)
    }

    @Test func flaggedCellsDoNotSink() {
        scene.requestSecondary(at: point(5, 5))
        scene.beginPress(.primary, at: point(5, 5))
        #expect(scene.tile(at: Coordinate(x: 5, y: 5)) == .flag)
    }

    @Test func pressingANumberSinksItsHiddenNeighbours() throws {
        let number = try openBoard()
        scene.beginPress(.primary, at: scene.position(of: number))
        let board = recorder.game.board
        for neighbor in board.neighbors(of: number) where board[neighbor].isHidden {
            #expect(scene.tile(at: neighbor) == .pressed)
        }
        scene.cancelPress()
        for neighbor in board.neighbors(of: number) where board[neighbor].isHidden {
            #expect(scene.tile(at: neighbor) == .hidden)
        }
    }

    @Test func chordPressReportsChord() throws {
        let number = try openBoard()
        scene.beginPress(.primary, at: scene.position(of: number))
        scene.changePressKind(to: .chord)
        scene.endPress(at: scene.position(of: number))
        #expect(recorder.actions.last == .chord(number))
    }

    @Test func flagModeTapFlags() throws {
        scene.inputMode = .flag
        scene.beginPress(.primary, at: point(3, 3))
        #expect(scene.tile(at: Coordinate(x: 3, y: 3)) == .hidden, "a flag-mode press doesn't sink the cell")
        scene.endPress(at: point(3, 3))
        #expect(recorder.actions == [.secondary(Coordinate(x: 3, y: 3))])
        #expect(scene.tile(at: Coordinate(x: 3, y: 3)) == .flag)
    }

    @Test func flagModeTapOnNumberStillChords() throws {
        let number = try openBoard()
        scene.inputMode = .flag
        scene.beginPress(.primary, at: scene.position(of: number))
        scene.endPress(at: scene.position(of: number))
        #expect(recorder.actions.last == .primary(number))
    }

    @Test func noInputAfterGameOver() throws {
        _ = try openBoard()
        let mine = try #require(recorder.game.board.mineCoordinates.first)
        scene.beginPress(.primary, at: scene.position(of: mine))
        scene.endPress(at: scene.position(of: mine))
        #expect(recorder.game.isOver)
        let count = recorder.actions.count

        scene.beginPress(.primary, at: point(0, 0))
        scene.endPress(at: point(0, 0))
        scene.requestSecondary(at: point(0, 0))
        #expect(recorder.actions.count == count)
    }

    @Test func playingEveryCellThroughTheSceneWins() {
        scene.beginPress(.primary, at: point(4, 4))
        scene.endPress(at: point(4, 4))
        for coordinate in recorder.game.board.coordinates where !recorder.game.board[coordinate].isMine {
            scene.beginPress(.primary, at: scene.position(of: coordinate))
            scene.endPress(at: scene.position(of: coordinate))
        }
        #expect(recorder.game.state == .won)
        for mine in recorder.game.board.mineCoordinates {
            #expect(scene.tile(at: mine) == .flag)
        }
    }
}
