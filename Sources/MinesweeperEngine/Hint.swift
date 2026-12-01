/// A suggested cell to reveal.
public struct Hint: Hashable, Sendable {

    public let coordinate: Coordinate

    /// Whether the cell follows from the numbers on the board. When `false`, no cell could be proved
    /// safe, and the hint reveals one the player would otherwise have had to guess.
    public let isDeduced: Bool
}

public extension Game {

    /// A hidden cell that is safe to reveal, preferring one the player could have worked out.
    ///
    /// Before the first reveal this is the middle of the board, which is always safe.
    /// Returns `nil` once the game is over.
    func hint() -> Hint? {
        switch state {
        case .won, .lost:
            return nil
        case .ready:
            return Hint(coordinate: Coordinate(x: difficulty.width / 2, y: difficulty.height / 2), isDeduced: true)
        case .playing:
            break
        }
        let deduction = Solver.deduce(on: board, totalMines: difficulty.mines)
        let unflagged = deduction.safe.filter { !board[$0].isFlagged }
        if let safe = closestToRevealed(unflagged) {
            return Hint(coordinate: safe, isDeduced: true)
        }
        // Nothing follows by logic: give away a safe cell next to what is already open.
        let candidates = board.coordinates.filter {
            let cell = board[$0]
            return cell.isHidden && !cell.isMine && !cell.isFlagged
        }
        return closestToRevealed(Set(candidates)).map { Hint(coordinate: $0, isDeduced: false) }
    }

    /// The candidate with the most revealed neighbours, in reading order on ties, so hints stay near the action.
    private func closestToRevealed(_ candidates: Set<Coordinate>) -> Coordinate? {
        candidates.max { a, b in
            let revealedA = board.neighbors(of: a).count { board[$0].isRevealed }
            let revealedB = board.neighbors(of: b).count { board[$0].isRevealed }
            if revealedA != revealedB { return revealedA < revealedB }
            return board.index(of: a) > board.index(of: b)
        }
    }
}
