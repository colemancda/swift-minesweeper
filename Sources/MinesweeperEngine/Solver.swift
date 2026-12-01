/// Works out which hidden cells must be safe and which must be mines, using only what a player can see.
///
/// The solver reads revealed numbers and nothing else: it never looks at where the mines really are.
/// It applies, until nothing more follows:
/// - **Single numbers:** a number whose mines are all found makes its other hidden neighbours safe;
///   a number with exactly as many hidden neighbours as missing mines makes them all mines.
/// - **Subsets:** when one number's unknown neighbours are a subset of another's, the difference holds
///   the difference in their missing mines.
/// - **Mine count:** when the remaining mines are zero, or equal to the unknown cells, every unknown cell follows.
public enum Solver {

    public struct Deduction: Hashable, Sendable {

        /// Hidden cells that cannot be mines.
        public var safe: Set<Coordinate>

        /// Hidden cells that must be mines, beyond those already known.
        public var mines: Set<Coordinate>

        public var isEmpty: Bool { safe.isEmpty && mines.isEmpty }
    }

    /// One revealed number's view: unknown neighbours and how many of them are mines.
    private struct Constraint: Hashable {
        var cells: Set<Coordinate>
        var mines: Int
    }

    /// Everything that follows from the revealed numbers.
    ///
    /// - Parameters:
    ///   - knownMines: Cells already known to be mines, for example from earlier deductions. Flags are not
    ///     trusted, since the player may have placed them wrongly.
    ///   - totalMines: The board's mine count, which enables the mine-count rule.
    public static func deduce(on board: Board, knownMines: Set<Coordinate> = [], totalMines: Int? = nil) -> Deduction {
        var mines = knownMines
        var safe = Set<Coordinate>()

        while true {
            let constraints = makeConstraints(board: board, mines: mines, safe: safe)
            var newSafe = Set<Coordinate>()
            var newMines = Set<Coordinate>()

            // Single numbers.
            for constraint in constraints {
                if constraint.mines == 0 {
                    newSafe.formUnion(constraint.cells)
                } else if constraint.mines == constraint.cells.count {
                    newMines.formUnion(constraint.cells)
                }
            }

            // Subsets, only once the simple rule is stuck.
            if newSafe.isEmpty, newMines.isEmpty {
                applySubsetRule(constraints, safe: &newSafe, mines: &newMines)
            }

            // Mine count.
            if newSafe.isEmpty, newMines.isEmpty, let totalMines {
                let unknown = board.coordinates.filter {
                    board[$0].isHidden && !mines.contains($0) && !safe.contains($0)
                }
                let remaining = totalMines - mines.count
                if !unknown.isEmpty {
                    if remaining == 0 {
                        newSafe.formUnion(unknown)
                    } else if remaining == unknown.count {
                        newMines.formUnion(unknown)
                    }
                }
            }

            newSafe.subtract(safe)
            newMines.subtract(mines)
            guard !newSafe.isEmpty || !newMines.isEmpty else { break }
            safe.formUnion(newSafe)
            mines.formUnion(newMines)
        }
        return Deduction(safe: safe, mines: mines.subtracting(knownMines))
    }

    /// Whether a game can be finished from its current state by deduction alone.
    ///
    /// Plays a copy of the game, revealing only cells the solver proves safe.
    public static func isSolvableWithoutGuessing(_ game: Game) -> Bool {
        var game = game
        var mines = Set<Coordinate>()
        while game.state == .playing {
            let deduction = deduce(on: game.board, knownMines: mines, totalMines: game.difficulty.mines)
            guard !deduction.safe.isEmpty else { return false }
            mines.formUnion(deduction.mines)
            for coordinate in deduction.safe {
                _ = game.reveal(coordinate)
            }
        }
        return game.state == .won
    }

    // MARK: - Private

    private static func makeConstraints(board: Board, mines: Set<Coordinate>, safe: Set<Coordinate>) -> [Constraint] {
        var constraints = Set<Constraint>()
        for coordinate in board.coordinates {
            let cell = board[coordinate]
            guard cell.isRevealed, !cell.isMine else { continue }
            var unknown = Set<Coordinate>()
            var knownMineCount = 0
            for neighbor in board.neighbors(of: coordinate) where board[neighbor].isHidden {
                if mines.contains(neighbor) {
                    knownMineCount += 1
                } else if !safe.contains(neighbor) {
                    unknown.insert(neighbor)
                }
            }
            guard !unknown.isEmpty else { continue }
            constraints.insert(Constraint(cells: unknown, mines: Int(cell.adjacentMines) - knownMineCount))
        }
        return Array(constraints)
    }

    private static func applySubsetRule(_ constraints: [Constraint], safe: inout Set<Coordinate>, mines: inout Set<Coordinate>) {
        // Only constraints that share a cell can be subsets of each other.
        var byCell: [Coordinate: [Int]] = [:]
        for (index, constraint) in constraints.enumerated() {
            for cell in constraint.cells {
                byCell[cell, default: []].append(index)
            }
        }
        for (index, small) in constraints.enumerated() {
            guard let first = small.cells.first else { continue }
            for otherIndex in byCell[first] ?? [] where otherIndex != index {
                let large = constraints[otherIndex]
                guard large.cells.count > small.cells.count, small.cells.isSubset(of: large.cells) else { continue }
                let difference = large.cells.subtracting(small.cells)
                let extraMines = large.mines - small.mines
                if extraMines == 0 {
                    safe.formUnion(difference)
                } else if extraMines == difference.count {
                    mines.formUnion(difference)
                }
            }
        }
    }
}
