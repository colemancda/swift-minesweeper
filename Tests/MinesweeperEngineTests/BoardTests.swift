import Testing
@testable import MinesweeperEngine

@Suite struct BoardTests {

    @Test func indexAndCoordinateRoundTrip() {
        let board = Board(width: 7, height: 5)
        for index in 0 ..< board.cellCount {
            #expect(board.index(of: board.coordinate(at: index)) == index)
        }
        #expect(board.coordinates.count == 35)
        #expect(board.coordinate(at: 8) == .at(1, 1))
    }

    @Test func containsChecksBounds() {
        let board = Board(width: 3, height: 2)
        #expect(board.contains(.at(0, 0)))
        #expect(board.contains(.at(2, 1)))
        #expect(!board.contains(.at(3, 0)))
        #expect(!board.contains(.at(0, 2)))
        #expect(!board.contains(.at(-1, 0)))
    }

    @Test func neighborCounts() {
        let board = Board(width: 4, height: 4)
        #expect(board.neighbors(of: .at(0, 0)).count == 3)
        #expect(board.neighbors(of: .at(1, 0)).count == 5)
        #expect(board.neighbors(of: .at(1, 1)).count == 8)
        #expect(Set(board.neighbors(of: .at(3, 3))) == [.at(2, 2), .at(3, 2), .at(2, 3)])
    }

    @Test func placingMinesAtPositionsComputesAdjacency() {
        var board = Board(width: 3, height: 3)
        board.placeMines(at: [.at(0, 0), .at(2, 2)])
        #expect(board.hasMines)
        #expect(board.mineCoordinates == [.at(0, 0), .at(2, 2)])
        #expect(board[.at(1, 1)].adjacentMines == 2)
        #expect(board[.at(1, 0)].adjacentMines == 1)
        #expect(board[.at(2, 0)].adjacentMines == 0)
    }

    @Test func randomPlacementKeepsOpeningSafe() {
        var generator = SeededRandom(seed: 7)
        var board = Board(width: 8, height: 8)
        board.placeMines(count: 55, avoiding: .at(3, 3), using: &generator)
        #expect(board.mineCoordinates.count == 55)
        #expect(!board[.at(3, 3)].isMine)
        #expect(board.neighbors(of: .at(3, 3)).allSatisfy { !board[$0].isMine })
        for coordinate in board.coordinates {
            #expect(Int(board[coordinate].adjacentMines) == board.bruteForceAdjacentMines(coordinate))
        }
    }

    @Test func tooDenseForOpeningKeepsOnlyClickedCellSafe() {
        var generator = SeededRandom(seed: 1)
        var board = Board(width: 8, height: 8)
        board.placeMines(count: 63, avoiding: .at(0, 0), using: &generator)
        #expect(board.mineCoordinates.count == 63)
        #expect(!board[.at(0, 0)].isMine)
    }

    @Test func seededRandomIsDeterministic() {
        var a = SeededRandom(seed: 123)
        var b = SeededRandom(seed: 123)
        var c = SeededRandom(seed: 124)
        let first = (0 ..< 16).map { _ in a.next() }
        #expect(first == (0 ..< 16).map { _ in b.next() })
        #expect(first != (0 ..< 16).map { _ in c.next() })
    }
}
