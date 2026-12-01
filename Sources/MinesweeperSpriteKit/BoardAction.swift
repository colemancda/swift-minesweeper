import MinesweeperEngine

/// What the player asked to do to a cell. The scene reports it; the game decides what happens.
public enum BoardAction: Hashable, Sendable {

    /// Reveal a hidden cell, or chord on a revealed number.
    case primary(Coordinate)

    /// Cycle a hidden cell's mark.
    case secondary(Coordinate)

    /// Chord on a revealed number: both mouse buttons, or the middle button.
    case chord(Coordinate)
}

/// What a plain click or tap does.
public enum BoardInputMode: Hashable, Sendable {

    /// Tapping reveals; long-pressing or right-clicking flags.
    case reveal

    /// Tapping flags. Tapping a revealed number still chords.
    case flag
}

/// Receives the player's actions from a ``BoardScene``.
@MainActor
public protocol BoardSceneDelegate: AnyObject {

    func boardScene(_ scene: BoardScene, didRequest action: BoardAction)

    /// Called when a press starts or ends, so the UI can show an anxious face while a button is held down.
    func boardScene(_ scene: BoardScene, isPressingChanged isPressing: Bool)
}

public extension BoardSceneDelegate {

    func boardScene(_ scene: BoardScene, isPressingChanged isPressing: Bool) {}
}
