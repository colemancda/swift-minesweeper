import MinesweeperEngine
import MinesweeperSpriteKit
import Observation

/// Owns the current game and the scene that draws it.
///
/// The scene reports what the player asked for; the controller applies it to the game and shows the result.
@MainActor
@Observable
final class GameController {

    private(set) var game: Game

    /// Whether a mouse button or finger is held on the board.
    private(set) var isPressing = false

    var inputMode: BoardInputMode = .reveal {
        didSet { scene.inputMode = inputMode }
    }

    @ObservationIgnored
    let scene: BoardScene

    init(difficulty: Difficulty = .beginner) {
        let game = Game(difficulty: difficulty)
        self.game = game
        self.scene = BoardScene(game: game)
        scene.boardDelegate = self
    }

    var difficulty: Difficulty { game.difficulty }

    /// Starts a new game with a new layout, optionally at another difficulty.
    func newGame(_ difficulty: Difficulty? = nil) {
        game = Game(difficulty: difficulty ?? game.difficulty, questionMarksEnabled: game.questionMarksEnabled)
        scene.show(game)
    }

    /// Replays the current layout from the start.
    func restart() {
        game = game.restarted()
        scene.show(game)
    }
}

extension GameController: BoardSceneDelegate {

    func boardScene(_ scene: BoardScene, didRequest action: BoardAction) {
        let events = switch action {
        case let .primary(coordinate): game.primaryAction(coordinate)
        case let .secondary(coordinate): game.cycleMark(coordinate)
        case let .chord(coordinate): game.chord(coordinate)
        }
        guard !events.isEmpty else { return }
        scene.show(game)
    }

    func boardScene(_ scene: BoardScene, isPressingChanged isPressing: Bool) {
        self.isPressing = isPressing
    }
}
