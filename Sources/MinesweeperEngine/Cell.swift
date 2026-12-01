/// A single square on the board.
public struct Cell: Hashable, Sendable, Codable {

    /// A player's mark on a hidden cell.
    public enum Mark: Hashable, Sendable, Codable {
        case none
        case flag
        case question
    }

    public internal(set) var isMine = false

    /// Number of mines in the 8 surrounding cells.
    public internal(set) var adjacentMines: UInt8 = 0

    public internal(set) var isRevealed = false

    public internal(set) var mark: Mark = .none

    public init() {}
}

public extension Cell {

    var isFlagged: Bool { mark == .flag }

    var isHidden: Bool { !isRevealed }
}
