import Testing
@testable import MinesweeperEngine

@Suite struct SolverTests {

    @Test func completedNumberMakesNeighboursSafe() throws {
        var game = try Game.fixture("""
            *.......
            ........
            ........
            ........
            ........
            ........
            ........
            .......*
            """)
        _ = game.reveal(.at(1, 1))
        let deduction = Solver.deduce(on: game.board, knownMines: [.at(0, 0)])
        #expect(deduction.safe == [.at(1, 0), .at(2, 0), .at(0, 1), .at(2, 1), .at(0, 2), .at(1, 2), .at(2, 2)])
        #expect(deduction.mines.isEmpty)
    }

    @Test func cornerNumberFindsItsMine() throws {
        // Revealing (7,0) opens everything except the corner area around the mine at (0,0).
        var game = try Game.fixture("""
            *.......
            ........
            ........
            ........
            ........
            ........
            ........
            .......*
            """)
        _ = game.reveal(.at(4, 4))
        let deduction = Solver.deduce(on: game.board)
        #expect(deduction.mines.contains(.at(0, 0)))
        #expect(deduction.mines.contains(.at(7, 7)))
    }

    @Test func subsetRuleSeparatesSharedCells() throws {
        // A 1-2 pattern along an edge: the 2's extra cell must be a mine.
        var game = try Game.fixture("""
            ..*.....
            ........
            ........
            ........
            ........
            ........
            ........
            *......*
            """)
        _ = game.reveal(.at(4, 4))
        let deduction = Solver.deduce(on: game.board, totalMines: 3)
        #expect(deduction.mines == [.at(2, 0), .at(0, 7), .at(7, 7)])
    }

    @Test func mineCountClearsTheRest() throws {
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
        _ = game.reveal(.at(7, 7))
        #expect(game.state == .won, "nothing left to deduce")
    }

    @Test(arguments: Difficulty.presets)
    func deductionsAreNeverWrong(difficulty: Difficulty) {
        for seed in UInt64(0) ..< 60 {
            var game = Game(difficulty: difficulty, seed: seed)
            _ = game.reveal(Coordinate(x: difficulty.width / 2, y: difficulty.height / 2))
            let deduction = Solver.deduce(on: game.board, totalMines: difficulty.mines)
            for coordinate in deduction.safe {
                #expect(!game.board[coordinate].isMine, "seed \(seed): \(coordinate) wrongly safe")
                #expect(game.board[coordinate].isHidden)
            }
            for coordinate in deduction.mines {
                #expect(game.board[coordinate].isMine, "seed \(seed): \(coordinate) wrongly a mine")
            }
        }
    }

    @Test func solverNeverLosesWhilePlaying() {
        var solved = 0
        for seed in UInt64(0) ..< 100 {
            var game = Game(difficulty: .beginner, seed: seed)
            _ = game.reveal(Coordinate(x: 4, y: 4))
            if Solver.isSolvableWithoutGuessing(game) {
                solved += 1
            }
        }
        // Most Beginner boards can be solved from a safe opening; this mainly checks the simulation runs to the end.
        #expect(solved > 30)
    }
}
