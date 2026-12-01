import MinesweeperEngine
import MinesweeperSpriteKit
import Observation

/// Owns the current game, its clock, and the scene that draws it.
///
/// The scene reports what the player asked for; the controller applies it to the game and shows the result.
@MainActor
@Observable
final class GameController {

    private(set) var game: Game

    private(set) var clock = GameClock()

    /// Whether the board is hidden and the clock stopped.
    private(set) var isPaused = false

    /// Whether a mouse button or finger is held on the board.
    private(set) var isPressing = false

    /// Sheets the menus and toolbar can open.
    var isShowingCustomGame = false

    var isShowingSettings = false

    var inputMode: BoardInputMode = .reveal {
        didSet { scene.inputMode = inputMode }
    }

    var questionMarksEnabled = true {
        didSet { game.questionMarksEnabled = questionMarksEnabled }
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

    /// Pausing only makes sense while the clock is running.
    var canPause: Bool { game.state == .playing }

    // MARK: - Commands

    /// Starts a new game with a new layout, optionally at another difficulty.
    func newGame(_ difficulty: Difficulty? = nil) {
        replaceGame(with: Game(difficulty: difficulty ?? game.difficulty, questionMarksEnabled: questionMarksEnabled))
    }

    /// Replays the current layout from the start.
    func restart() {
        replaceGame(with: game.restarted())
    }

    func togglePause() {
        isPaused ? resume() : pause()
    }

    func pause() {
        guard canPause, !isPaused else { return }
        isPaused = true
        clock.stop()
        scene.isPaused = true
    }

    func resume() {
        guard isPaused else { return }
        isPaused = false
        if game.state == .playing {
            clock.start()
        }
        scene.isPaused = false
    }

    // MARK: - Private

    private func replaceGame(with newGame: Game) {
        game = newGame
        game.questionMarksEnabled = questionMarksEnabled
        clock.reset()
        isPaused = false
        scene.isPaused = false
        scene.show(game)
    }

    /// Starts the clock on the first reveal and stops it when the game ends.
    private func updateClock(from oldState: GameState) {
        if oldState == .ready, game.state != .ready {
            clock.start()
        }
        if game.isOver {
            clock.stop()
        }
    }
}

extension GameController: BoardSceneDelegate {

    func boardScene(_ scene: BoardScene, didRequest action: BoardAction) {
        guard !isPaused else { return }
        let oldState = game.state
        let events = switch action {
        case let .primary(coordinate): game.primaryAction(coordinate)
        case let .secondary(coordinate): game.cycleMark(coordinate)
        case let .chord(coordinate): game.chord(coordinate)
        }
        guard !events.isEmpty else { return }
        updateClock(from: oldState)
        scene.show(game)
    }

    func boardScene(_ scene: BoardScene, isPressingChanged isPressing: Bool) {
        self.isPressing = isPressing
    }
}
