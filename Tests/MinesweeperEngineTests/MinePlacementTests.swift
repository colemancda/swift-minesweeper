import Testing
@testable import MinesweeperEngine

@Suite struct MinePlacementTests {

    /// A first click chosen from the seed, so every run covers the same spread of positions.
    private func firstClick(for difficulty: Difficulty, seed: UInt64) -> Coordinate {
        var generator = SeededRandom(seed: ~seed)
        return Coordinate(
            x: Int(generator.next(upperBound: UInt(difficulty.width))),
            y: Int(generator.next(upperBound: UInt(difficulty.height)))
        )
    }

    @Test(arguments: Difficulty.presets)
    func firstClickIsAlwaysSafe(difficulty: Difficulty) {
        for seed in UInt64(0) ..< 1000 {
            var game = Game(difficulty: difficulty, seed: seed)
            let click = firstClick(for: difficulty, seed: seed)
            _ = game.reveal(click)
            #expect(game.state == .playing || game.state == .won, "seed \(seed)")
            #expect(!game.board[click].isMine, "seed \(seed)")
            #expect(game.board[click].adjacentMines == 0, "seed \(seed)")
            #expect(game.board.mineCoordinates.count == difficulty.mines, "seed \(seed)")
            #expect(game.firstReveal == click)
        }
    }

    @Test(arguments: Difficulty.presets)
    func adjacencyMatchesRecount(difficulty: Difficulty) {
        for seed in UInt64(0) ..< 50 {
            var game = Game(difficulty: difficulty, seed: seed)
            _ = game.reveal(firstClick(for: difficulty, seed: seed))
            for coordinate in game.board.coordinates {
                #expect(Int(game.board[coordinate].adjacentMines) == game.board.bruteForceAdjacentMines(coordinate))
            }
        }
    }

    @Test func sameSeedAndClickGiveSameLayout() {
        var a = Game(difficulty: .expert, seed: 99)
        var b = Game(difficulty: .expert, seed: 99)
        _ = a.reveal(.at(10, 5))
        _ = b.reveal(.at(10, 5))
        #expect(a.board == b.board)
    }

    @Test func differentSeedsGiveDifferentLayouts() {
        let layouts = Set((UInt64(0) ..< 20).map { seed in
            var game = Game(difficulty: .intermediate, seed: seed)
            _ = game.reveal(.at(8, 8))
            return game.board.mineCoordinates
        })
        #expect(layouts.count == 20)
    }

    @Test func densestCustomBoardStillOpensThreeByThree() throws {
        let difficulty = try Difficulty.custom(width: 8, height: 8, mines: 55)
        for seed in UInt64(0) ..< 100 {
            var game = Game(difficulty: difficulty, seed: seed)
            _ = game.reveal(.at(4, 4))
            #expect(game.state == .won, "only the 3×3 opening is safe, so it opens and wins")
        }
    }

    @Test func minesArePlacedOnFirstRevealOnly() {
        var game = Game(difficulty: .beginner, seed: 5)
        #expect(!game.board.hasMines)
        _ = game.cycleMark(.at(0, 0))
        #expect(!game.board.hasMines, "flagging does not place mines")
        #expect(game.state == .ready)
        _ = game.reveal(.at(4, 4))
        #expect(game.board.hasMines)
    }
}
