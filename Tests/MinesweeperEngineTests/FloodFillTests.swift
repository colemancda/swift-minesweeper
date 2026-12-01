import Testing
@testable import MinesweeperEngine

@Suite struct FloodFillTests {

    @Test(arguments: Difficulty.presets)
    func matchesReferenceImplementation(difficulty: Difficulty) {
        for seed in UInt64(0) ..< 200 {
            var game = Game(difficulty: difficulty, seed: seed)
            let start = Coordinate(x: Int(seed) % difficulty.width, y: Int(seed / 3) % difficulty.height)
            let events = game.reveal(start)
            guard case let .revealed(waves) = events.first else {
                Issue.record("seed \(seed): expected a reveal event, got \(events)")
                continue
            }
            let expected = game.board.referenceFloodFill(from: start)
            let flattened = waves.flatMap(\.self)
            #expect(Set(flattened) == expected, "seed \(seed)")
            #expect(flattened.count == expected.count, "seed \(seed): no cell appears twice")
            #expect(game.revealedCoordinates == expected, "seed \(seed)")
            #expect(game.revealedCount == expected.count)
        }
    }

    @Test func wavesGrowOneStepAtATime() {
        var game = Game(difficulty: .expert, seed: 3)
        guard case let .revealed(waves) = game.reveal(.at(15, 8)).first else {
            Issue.record("expected a reveal event")
            return
        }
        #expect(waves.first == [.at(15, 8)])
        #expect(waves.allSatisfy { !$0.isEmpty })
        for (previous, wave) in zip(waves, waves.dropFirst()) {
            for coordinate in wave {
                let parent = game.board.neighbors(of: coordinate).first {
                    previous.contains($0) && game.board[$0].adjacentMines == 0
                }
                #expect(parent != nil, "\(coordinate) must touch an empty cell in the previous wave")
            }
        }
    }

    @Test func numberedCellRevealsOnlyItself() throws {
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
        let events = game.reveal(.at(1, 1))
        #expect(events == [.revealed(waves: [[.at(1, 1)]])])
        #expect(game.revealedCount == 1)
    }

    @Test func floodSkipsFlagsAndClearsQuestionMarks() throws {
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
        _ = game.cycleMark(.at(5, 5))
        _ = game.cycleMark(.at(5, 5))
        #expect(game.board[.at(5, 5)].mark == .question)
        _ = game.cycleMark(.at(6, 6))
        #expect(game.board[.at(6, 6)].isFlagged)

        _ = game.reveal(.at(7, 0))
        #expect(game.board[.at(5, 5)].isRevealed)
        #expect(game.board[.at(5, 5)].mark == .none)
        #expect(game.board[.at(6, 6)].isHidden)
        #expect(game.state == .playing, "the flagged safe cell is still hidden")
    }
}
