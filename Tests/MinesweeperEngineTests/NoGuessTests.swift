import Foundation
import Testing
@testable import MinesweeperEngine

@Suite struct NoGuessTests {

    @Test(arguments: Difficulty.presets)
    func noGuessBoardsAreSolvable(difficulty: Difficulty) {
        for seed in UInt64(0) ..< 6 {
            var game = Game(difficulty: difficulty, seed: seed, noGuess: true)
            let first = Coordinate(x: Int(seed) % difficulty.width, y: Int(seed * 7) % difficulty.height)
            _ = game.reveal(first)
            #expect(!game.board[first].isMine)
            #expect(game.board.mineCoordinates.count == difficulty.mines)
            #expect(Solver.isSolvableWithoutGuessing(game), "\(difficulty.width)×\(difficulty.height) seed \(seed)")
        }
    }

    @Test func noGuessLayoutIsReproducible() {
        var a = Game(difficulty: .expert, seed: 77, noGuess: true)
        var b = Game(difficulty: .expert, seed: 77, noGuess: true)
        _ = a.reveal(Coordinate(x: 3, y: 3))
        _ = b.reveal(Coordinate(x: 3, y: 3))
        #expect(a.board == b.board)
        #expect(a.restarted().board.mineCoordinates == a.board.mineCoordinates)
        #expect(a.restarted().isNoGuess)
    }

    @Test func expertGenerationIsQuickEnough() {
        let start = ContinuousClock.now
        for seed in UInt64(100) ..< 103 {
            var game = Game(difficulty: .expert, seed: seed, noGuess: true)
            _ = game.reveal(Coordinate(x: 15, y: 8))
        }
        let average = (ContinuousClock.now - start) / 3
        // About 35 ms each in release and 2 s in debug; this only guards against runaway generation.
        #expect(average < .seconds(6), "average \(average)")
    }
}

@Suite struct HintTests {

    @Test func firstHintIsTheMiddle() {
        let game = Game(difficulty: .expert, seed: 1)
        #expect(game.hint() == Hint(coordinate: Coordinate(x: 15, y: 8), isDeduced: true))
    }

    @Test func hintsAreAlwaysSafeAndHidden() {
        for seed in UInt64(0) ..< 15 {
            var game = Game(difficulty: .intermediate, seed: seed)
            _ = game.reveal(Coordinate(x: 8, y: 8))
            var steps = 0
            while game.state == .playing, let hint = game.hint(), steps < 300 {
                #expect(!game.board[hint.coordinate].isMine, "seed \(seed)")
                #expect(game.board[hint.coordinate].isHidden)
                _ = game.reveal(hint.coordinate)
                steps += 1
            }
            #expect(game.state == .won, "following hints always wins, seed \(seed)")
        }
    }

    @Test func deducedHintsFollowFromTheNumbers() throws {
        var game = try Game.fixture("""
            *.*.....
            ........
            ........
            ........
            ........
            ........
            ........
            .......*
            """)
        _ = game.reveal(.at(4, 4))
        let hint = try #require(game.hint())
        let deduction = Solver.deduce(on: game.board, totalMines: game.difficulty.mines)
        if hint.isDeduced {
            #expect(deduction.safe.contains(hint.coordinate))
        }
    }

    @Test func noHintAfterTheGameEnds() throws {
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
        _ = game.reveal(.at(0, 0))
        #expect(game.hint() == nil)
    }
}
