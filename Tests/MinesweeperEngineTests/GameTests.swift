import Foundation
import Testing
@testable import MinesweeperEngine

@Suite struct GameTests {

    /// Two mines at the top so (1, 0) shows a 2, and one in the far corner so the board is never won by accident.
    private let chordMap = """
        *.*.....
        ........
        ........
        ........
        ........
        ........
        ........
        .......*
        """

    // MARK: - Marks

    @Test func markCyclesWithQuestionMarks() {
        var game = Game(difficulty: .beginner, seed: 1)
        #expect(game.cycleMark(.at(2, 2)) == [.marked(.at(2, 2), .flag)])
        #expect(game.flagCount == 1)
        #expect(game.cycleMark(.at(2, 2)) == [.marked(.at(2, 2), .question)])
        #expect(game.flagCount == 0)
        #expect(game.cycleMark(.at(2, 2)) == [.marked(.at(2, 2), .none)])
        #expect(game.flagCount == 0)
    }

    @Test func markCyclesWithoutQuestionMarks() {
        var game = Game(difficulty: .beginner, seed: 1, questionMarksEnabled: false)
        #expect(game.cycleMark(.at(2, 2)) == [.marked(.at(2, 2), .flag)])
        #expect(game.cycleMark(.at(2, 2)) == [.marked(.at(2, 2), .none)])
        #expect(game.flagCount == 0)
    }

    @Test func minesRemainingCanGoNegative() {
        var game = Game(difficulty: .beginner, seed: 1)
        for x in 0 ..< 9 {
            _ = game.cycleMark(.at(x, 0))
            _ = game.cycleMark(.at(x, 1))
        }
        #expect(game.flagCount == 18)
        #expect(game.minesRemaining == -8)
    }

    @Test func revealedCellsCannotBeMarked() throws {
        var game = try Game.fixture(chordMap)
        _ = game.reveal(.at(1, 0))
        #expect(game.cycleMark(.at(1, 0)).isEmpty)
    }

    @Test func flaggedCellsCannotBeRevealed() throws {
        var game = try Game.fixture(chordMap)
        _ = game.cycleMark(.at(0, 0))
        #expect(game.reveal(.at(0, 0)).isEmpty)
        #expect(game.state == .ready)
    }

    @Test func questionMarkedCellsCanBeRevealed() throws {
        var game = try Game.fixture(chordMap)
        _ = game.cycleMark(.at(1, 0))
        _ = game.cycleMark(.at(1, 0))
        #expect(game.reveal(.at(1, 0)) == [.revealed(waves: [[.at(1, 0)]])])
        #expect(game.board[.at(1, 0)].mark == .none)
    }

    @Test func outOfBoundsActionsDoNothing() {
        var game = Game(difficulty: .beginner, seed: 1)
        #expect(game.reveal(.at(-1, 0)).isEmpty)
        #expect(game.cycleMark(.at(9, 0)).isEmpty)
        #expect(game.primaryAction(.at(0, 9)).isEmpty)
        #expect(game.chord(.at(100, 100)).isEmpty)
    }

    // MARK: - Chord

    @Test func chordNeedsMatchingFlags() throws {
        var game = try Game.fixture(chordMap)
        _ = game.reveal(.at(1, 0))
        #expect(game.chord(.at(1, 0)).isEmpty, "no flags")
        _ = game.cycleMark(.at(0, 0))
        #expect(game.chord(.at(1, 0)).isEmpty, "one flag, number is 2")
        #expect(game.revealedCount == 1)
    }

    @Test func chordRevealsRemainingNeighbors() throws {
        var game = try Game.fixture(chordMap)
        _ = game.reveal(.at(1, 0))
        _ = game.cycleMark(.at(0, 0))
        _ = game.cycleMark(.at(2, 0))
        let events = game.chord(.at(1, 0))
        guard case let .revealed(waves) = events.first else {
            Issue.record("expected a reveal, got \(events)")
            return
        }
        #expect(Set(waves.flatMap(\.self)) == [.at(0, 1), .at(1, 1), .at(2, 1)])
        #expect(game.state == .playing)
    }

    @Test func chordWithWrongFlagLoses() throws {
        var game = try Game.fixture(chordMap)
        _ = game.reveal(.at(1, 0))
        _ = game.cycleMark(.at(0, 0))
        _ = game.cycleMark(.at(1, 1))
        let events = game.chord(.at(1, 0))
        #expect(events == [
            .exploded(.at(2, 0)),
            .gameOver(won: false, mines: [.at(7, 7)], wrongFlags: [.at(1, 1)]),
        ])
        #expect(game.state == .lost(detonated: .at(2, 0)))
    }

    @Test func chordOnHiddenOrEmptyCellDoesNothing() throws {
        var game = try Game.fixture(chordMap)
        _ = game.reveal(.at(5, 3))
        #expect(game.board[.at(5, 3)].adjacentMines == 0)
        #expect(game.chord(.at(5, 3)).isEmpty)
        #expect(game.chord(.at(0, 0)).isEmpty)
    }

    @Test func primaryActionRevealsOrChords() throws {
        var game = try Game.fixture(chordMap)
        #expect(game.primaryAction(.at(1, 0)) == [.revealed(waves: [[.at(1, 0)]])])
        _ = game.cycleMark(.at(0, 0))
        _ = game.cycleMark(.at(2, 0))
        #expect(!game.primaryAction(.at(1, 0)).isEmpty, "a second click on the number chords")
        #expect(game.revealedCount == 4)
    }

    // MARK: - Win and loss

    @Test func revealingMineLoses() throws {
        var game = try Game.fixture(chordMap)
        _ = game.cycleMark(.at(3, 3))
        let events = game.reveal(.at(0, 0))
        #expect(events == [
            .exploded(.at(0, 0)),
            .gameOver(won: false, mines: [.at(2, 0), .at(7, 7)], wrongFlags: [.at(3, 3)]),
        ])
        #expect(game.state == .lost(detonated: .at(0, 0)))
        #expect(game.board[.at(0, 0)].isRevealed)
    }

    @Test func revealingLastSafeCellWins() throws {
        var game = try Game.fixture("""
            *.......
            ........
            ........
            ........
            ........
            ........
            ........
            ........
            """)
        let events = game.reveal(.at(7, 7))
        #expect(events.last == .gameOver(won: true, mines: [.at(0, 0)], wrongFlags: []))
        #expect(game.state == .won)
        #expect(game.revealedCount == 63)
        #expect(game.board[.at(0, 0)].isFlagged, "remaining mines are flagged on a win")
        #expect(game.minesRemaining == 0)
    }

    @Test func winDoesNotNeedFlags() throws {
        var game = try Game.fixture(chordMap)
        for coordinate in game.board.coordinates where !game.board[coordinate].isMine {
            _ = game.reveal(coordinate)
        }
        #expect(game.state == .won)
    }

    @Test func nothingChangesAfterGameOver() throws {
        var game = try Game.fixture(chordMap)
        _ = game.reveal(.at(0, 0))
        let snapshot = game
        #expect(game.reveal(.at(5, 5)).isEmpty)
        #expect(game.cycleMark(.at(5, 5)).isEmpty)
        #expect(game.chord(.at(1, 0)).isEmpty)
        #expect(game == snapshot)
    }

    // MARK: - Restart & persistence

    @Test func restartedKeepsLayoutWithFreshState() {
        var game = Game(difficulty: .intermediate, seed: 42)
        _ = game.reveal(.at(4, 4))
        _ = game.cycleMark(.at(0, 15))
        let restarted = game.restarted()
        #expect(restarted.board.mineCoordinates == game.board.mineCoordinates)
        #expect(restarted.state == .ready)
        #expect(restarted.revealedCount == 0)
        #expect(restarted.flagCount == 0)
        #expect(restarted.firstReveal == .at(4, 4))

        var replay = restarted
        _ = replay.reveal(.at(4, 4))
        #expect(replay.revealedCoordinates == game.revealedCoordinates)
    }

    @Test func restartedBeforeFirstRevealHasNoMines() {
        let game = Game(difficulty: .beginner, seed: 8).restarted()
        #expect(!game.board.hasMines)
        #expect(game.seed == 8)
    }

    @Test func codableRoundTrip() throws {
        var game = Game(difficulty: .beginner, seed: 11)
        _ = game.reveal(.at(4, 4))
        _ = game.cycleMark(.at(0, 0))
        let data = try JSONEncoder().encode(game)
        #expect(try JSONDecoder().decode(Game.self, from: data) == game)
    }
}
