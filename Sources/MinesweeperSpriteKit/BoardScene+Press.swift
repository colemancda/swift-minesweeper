import MinesweeperEngine
import SpriteKit

/// Platform-independent press handling. Mouse and touch handlers turn their events into these calls.
///
/// A press sinks the cells it would act on while held and reports its action on release, like Windows
/// and GNOME Mines. Dragging moves the press to another cell; releasing off the board does nothing.
extension BoardScene {

    struct Press: Hashable {

        enum Kind: Hashable {
            /// Reveal a hidden cell or chord on a number.
            case primary
            /// Both buttons or the middle button.
            case chord
        }

        var kind: Kind

        /// The cell under the pointer, or `nil` while it is off the board.
        var coordinate: Coordinate?
    }

    var acceptsInput: Bool { !game.isOver }

    func beginPress(_ kind: Press.Kind, at point: CGPoint) {
        guard acceptsInput else { return }
        hideCursor()
        let wasPressing = press != nil
        press = Press(kind: kind, coordinate: coordinate(at: point))
        updatePressedCells()
        if !wasPressing {
            boardDelegate?.boardScene(self, isPressingChanged: true)
        }
    }

    func movePress(to point: CGPoint) {
        guard press != nil else { return }
        press?.coordinate = coordinate(at: point)
        updatePressedCells()
    }

    /// Turns a primary press into a chord when the second button goes down.
    func changePressKind(to kind: Press.Kind) {
        guard press != nil else { return }
        press?.kind = kind
        updatePressedCells()
    }

    /// Ends the press and reports its action if the pointer is still on the board.
    func endPress(at point: CGPoint) {
        guard var finished = press else { return }
        finished.coordinate = coordinate(at: point)
        finishPress()
        guard let coordinate = finished.coordinate else { return }
        boardDelegate?.boardScene(self, didRequest: action(for: finished.kind, at: coordinate))
    }

    /// Ends the press without an action, for example when a gesture is cancelled.
    func cancelPress() {
        guard press != nil else { return }
        finishPress()
    }

    /// Reports a secondary action at once, as right-click and long-press do.
    func requestSecondary(at point: CGPoint) {
        guard acceptsInput, let coordinate = coordinate(at: point) else { return }
        boardDelegate?.boardScene(self, didRequest: .secondary(coordinate))
    }

    // MARK: - Private

    private func finishPress() {
        press = nil
        setPressedCells([])
        boardDelegate?.boardScene(self, isPressingChanged: false)
    }

    private func action(for kind: Press.Kind, at coordinate: Coordinate) -> BoardAction {
        switch kind {
        case .chord:
            return .chord(coordinate)
        case .primary:
            if inputMode == .flag, game.board[coordinate].isHidden {
                return .secondary(coordinate)
            }
            return .primary(coordinate)
        }
    }

    private func updatePressedCells() {
        guard let press, let coordinate = press.coordinate else {
            setPressedCells([])
            return
        }
        setPressedCells(cellsAffected(by: press.kind, at: coordinate))
    }

    /// The cells a press would act on: the cell itself, or the hidden neighbours of a number or chord.
    private func cellsAffected(by kind: Press.Kind, at coordinate: Coordinate) -> Set<Coordinate> {
        let board = game.board
        let cell = board[coordinate]
        let isOpenable = { (c: Coordinate) in board[c].isHidden && !board[c].isFlagged }
        if cell.isRevealed || kind == .chord {
            var cells = Set(board.neighbors(of: coordinate).filter(isOpenable))
            if isOpenable(coordinate) {
                cells.insert(coordinate)
            }
            return cells
        }
        if inputMode == .flag {
            return []
        }
        return isOpenable(coordinate) ? [coordinate] : []
    }
}
