import MinesweeperEngine

/// What a cell looks like on screen. One texture is drawn for each tile.
public enum Tile: Hashable, Sendable {

    case hidden

    /// A hidden cell under the finger or mouse button.
    case pressed

    case flag

    case question

    /// A revealed safe cell showing 0 to 8 adjacent mines.
    case revealed(UInt8)

    /// A mine shown after a loss.
    case mine

    /// The mine that went off.
    case detonated

    /// A flag on a safe cell, shown after a loss.
    case wrongFlag

    public static let allCases: [Tile] =
        [.hidden, .pressed, .flag, .question, .mine, .detonated, .wrongFlag]
        + (0 ... 8).map { .revealed(UInt8($0)) }
}

public extension Tile {

    /// The tile for a cell, given the game's state.
    init(cell: Cell, at coordinate: Coordinate, state: GameState) {
        let detonated: Coordinate? = if case let .lost(at) = state { at } else { nil }
        if cell.isRevealed {
            if cell.isMine {
                self = coordinate == detonated ? .detonated : .mine
            } else {
                self = .revealed(cell.adjacentMines)
            }
            return
        }
        if detonated != nil {
            if cell.isMine, !cell.isFlagged {
                self = .mine
                return
            }
            if !cell.isMine, cell.isFlagged {
                self = .wrongFlag
                return
            }
        }
        switch cell.mark {
        case .none: self = .hidden
        case .flag: self = .flag
        case .question: self = .question
        }
    }
}
