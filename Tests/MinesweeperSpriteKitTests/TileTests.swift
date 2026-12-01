import MinesweeperEngine
import Testing
@testable import MinesweeperSpriteKit

@Suite struct TileTests {

    /// A game in progress after one reveal, with at least one hidden mine.
    private func startedGame() -> Game {
        var game = Game(difficulty: .intermediate, seed: 21)
        _ = game.reveal(Coordinate(x: 8, y: 8))
        return game
    }

    private func tiles(_ game: Game) -> [Coordinate: Tile] {
        Dictionary(uniqueKeysWithValues: game.board.coordinates.map {
            ($0, Tile(cell: game.board[$0], at: $0, state: game.state))
        })
    }

    @Test func allCasesAreUnique() {
        #expect(Set(Tile.allCases).count == Tile.allCases.count)
        #expect(Tile.allCases.count == 16)
    }

    @Test func playingGameHidesMines() {
        let game = startedGame()
        for (coordinate, tile) in tiles(game) {
            let cell = game.board[coordinate]
            if cell.isRevealed {
                #expect(tile == .revealed(cell.adjacentMines))
            } else {
                #expect(tile == .hidden)
            }
        }
    }

    @Test func marksAreShown() {
        var game = startedGame()
        let hidden = game.board.coordinates.filter { game.board[$0].isHidden }
        _ = game.cycleMark(hidden[0])
        _ = game.cycleMark(hidden[1])
        _ = game.cycleMark(hidden[1])
        let shown = tiles(game)
        #expect(shown[hidden[0]] == .flag)
        #expect(shown[hidden[1]] == .question)
    }

    @Test func lossShowsMinesAndWrongFlags() throws {
        var game = startedGame()
        let safeHidden = try #require(game.board.coordinates.first { game.board[$0].isHidden && !game.board[$0].isMine })
        let mines = game.board.mineCoordinates
        _ = game.cycleMark(safeHidden)
        _ = game.cycleMark(mines[1])
        _ = game.reveal(mines[0])

        let shown = tiles(game)
        #expect(shown[mines[0]] == .detonated)
        #expect(shown[mines[1]] == .flag, "a correct flag stays a flag")
        #expect(shown[safeHidden] == .wrongFlag)
        for mine in mines.dropFirst(2) {
            #expect(shown[mine] == .mine)
        }
    }

    @Test func winShowsAllMinesFlagged() {
        var game = startedGame()
        for coordinate in game.board.coordinates where !game.board[coordinate].isMine {
            _ = game.reveal(coordinate)
        }
        #expect(game.state == .won)
        for mine in game.board.mineCoordinates {
            #expect(tiles(game)[mine] == .flag)
        }
    }
}
