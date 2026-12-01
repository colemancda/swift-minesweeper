import MinesweeperEngine
import SpriteKit

/// What the keyboard (or an assistive technology) asks to do at the cursor.
public enum CursorAction: Hashable, Sendable {

    /// Reveal a hidden cell, or chord on a number.
    case primary

    /// Cycle the mark.
    case secondary

    /// Chord on a number.
    case chord
}

/// A cursor for playing without a pointer: the arrow keys move it, and keys act on the cell under it.
///
/// Movement is in screen directions, so it stays intuitive when the board is transposed.
extension BoardScene {

    /// Moves the cursor by whole cells on screen, showing it first if it was hidden.
    public func moveCursor(columns: Int, rows: Int) {
        guard let current = cursor else {
            showCursor(at: Coordinate(x: game.difficulty.width / 2, y: game.difficulty.height / 2))
            return
        }
        let (column, row) = displayPosition(of: current)
        let newColumn = min(max(column + columns, 0), displayColumns - 1)
        let newRow = min(max(row + rows, 0), displayRows - 1)
        showCursor(at: coordinate(column: newColumn, row: newRow))
    }

    /// Places the cursor on a cell and scrolls it into view.
    public func showCursor(at coordinate: Coordinate) {
        guard game.board.contains(coordinate) else { return }
        cursor = coordinate
        layoutCursor()
        scrollToVisible(coordinate)
    }

    public func hideCursor() {
        cursor = nil
        layoutCursor()
    }

    /// Reports the action for the cell under the cursor. Does nothing without a cursor or after the game ends.
    public func activateCursor(_ action: CursorAction) {
        guard acceptsInput, let cursor else { return }
        let boardAction: BoardAction = switch action {
        case .primary: .primary(cursor)
        case .secondary: .secondary(cursor)
        case .chord: .chord(cursor)
        }
        boardDelegate?.boardScene(self, didRequest: boardAction)
    }

    /// Draws the cursor ring around its cell at the current size.
    func layoutCursor() {
        guard let cursor, cellSize > 0 else {
            cursorNode.isHidden = true
            return
        }
        let inset = max(1, cellSize * 0.04)
        let rect = CGRect(x: -cellSize / 2, y: -cellSize / 2, width: cellSize, height: cellSize)
            .insetBy(dx: inset, dy: inset)
        cursorNode.path = CGPath(roundedRect: rect, cornerWidth: cellSize * 0.18, cornerHeight: cellSize * 0.18, transform: nil)
        cursorNode.strokeColor = theme.cursor.skColor
        cursorNode.lineWidth = max(2, cellSize * 0.09)
        cursorNode.fillColor = .clear
        cursorNode.position = position(of: cursor)
        cursorNode.isHidden = false
    }
}
