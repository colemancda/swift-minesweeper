@testable import MinesweeperEngine

extension Game {

    /// Builds a game from a text map: `*` is a mine, any other character is a safe cell.
    static func fixture(_ map: String, questionMarksEnabled: Bool = true) throws -> Game {
        let rows = map
            .split(separator: "\n")
            .map { $0.filter { !$0.isWhitespace } }
            .filter { !$0.isEmpty }
        var mines = [Coordinate]()
        for (y, row) in rows.enumerated() {
            for (x, character) in row.enumerated() where character == "*" {
                mines.append(Coordinate(x: x, y: y))
            }
        }
        let difficulty = try Difficulty.custom(width: rows[0].count, height: rows.count, mines: mines.count)
        return Game(difficulty: difficulty, mines: mines, questionMarksEnabled: questionMarksEnabled)
    }

    /// Coordinates of every revealed cell.
    var revealedCoordinates: Set<Coordinate> {
        Set(board.coordinates.filter { board[$0].isRevealed })
    }
}

extension Coordinate {

    static func at(_ x: Int, _ y: Int) -> Coordinate {
        Coordinate(x: x, y: y)
    }
}

extension Board {

    /// Recounts adjacent mines without using the stored value.
    func bruteForceAdjacentMines(_ coordinate: Coordinate) -> Int {
        var count = 0
        for y in (coordinate.y - 1) ... (coordinate.y + 1) {
            for x in (coordinate.x - 1) ... (coordinate.x + 1) {
                let other = Coordinate(x: x, y: y)
                if other != coordinate, contains(other), self[other].isMine {
                    count += 1
                }
            }
        }
        return count
    }

    /// Recursive reference flood fill: the cells revealing `start` should open.
    func referenceFloodFill(from start: Coordinate) -> Set<Coordinate> {
        var result = Set<Coordinate>()
        func visit(_ coordinate: Coordinate) {
            guard contains(coordinate), !self[coordinate].isMine, !result.contains(coordinate) else { return }
            result.insert(coordinate)
            guard bruteForceAdjacentMines(coordinate) == 0 else { return }
            for dy in -1 ... 1 {
                for dx in -1 ... 1 where dx != 0 || dy != 0 {
                    visit(Coordinate(x: coordinate.x + dx, y: coordinate.y + dy))
                }
            }
        }
        visit(start)
        return result
    }
}
