/// A change to the game, reported to the view layer so it can animate it.
public enum GameEvent: Hashable, Sendable {

    /// Cells were revealed. They are grouped into waves by flood-fill distance from where the reveal started.
    case revealed(waves: [[Coordinate]])

    /// A hidden cell's mark changed.
    case marked(Coordinate, Cell.Mark)

    /// A mine was revealed.
    case exploded(Coordinate)

    /// The game ended.
    ///
    /// - `mines`: on a loss, the unflagged mines other than the one that went off.
    ///   On a win, the mines that were flagged automatically.
    /// - `wrongFlags`: flags placed on cells that are not mines.
    case gameOver(won: Bool, mines: [Coordinate], wrongFlags: [Coordinate])
}
