import Foundation
import MinesweeperEngine
import MinesweeperSpriteKit
import Observation
import os

/// How the last game ended, for the game-over panel and the statistics view.
struct GameResult: Equatable {

    let difficulty: Difficulty

    let won: Bool

    let duration: Duration

    let date: Date

    /// Zero-based place in the best times, if the win made the list.
    let bestTimeRank: Int?

    /// Whether the game replayed an earlier layout. Replays don't count towards best times.
    let isReplay: Bool
}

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

    private(set) var statistics: Statistics

    /// How the most recent game ended, until a new one starts.
    private(set) var lastResult: GameResult?

    /// Whether the player closed the game-over panel to look at the board.
    var isGameOverPanelDismissed = false

    /// Whether the current game replays an earlier layout.
    private(set) var isReplay = false

    /// Sheets the menus and toolbar can open.
    var isShowingCustomGame = false

    var isShowingSettings = false

    var isShowingStatistics = false

    var inputMode: BoardInputMode = .reveal {
        didSet { scene.inputMode = inputMode }
    }

    var questionMarksEnabled = true {
        didSet { game.questionMarksEnabled = questionMarksEnabled }
    }

    @ObservationIgnored
    let scene: BoardScene

    @ObservationIgnored
    private let statisticsFile: StatisticsFile?

    @ObservationIgnored
    private let logger = Logger(subsystem: "com.colemancda.Minesweeper", category: "Statistics")

    /// - Parameter statisticsFile: Where results are saved. `nil` keeps them in memory only, for previews.
    init(difficulty: Difficulty = .beginner, statisticsFile: StatisticsFile? = try? .standard()) {
        let game = Game(difficulty: difficulty)
        self.game = game
        self.scene = BoardScene(game: game)
        self.statisticsFile = statisticsFile
        do {
            statistics = try statisticsFile?.load() ?? Statistics()
        } catch {
            // Keep the unreadable file untouched; it is only replaced once a new result is saved.
            statistics = Statistics()
            Logger(subsystem: "com.colemancda.Minesweeper", category: "Statistics")
                .error("Could not load statistics: \(error.localizedDescription, privacy: .public)")
        }
        scene.boardDelegate = self
    }

    var difficulty: Difficulty { game.difficulty }

    /// Pausing only makes sense while the clock is running.
    var canPause: Bool { game.state == .playing }

    // MARK: - Commands

    /// Starts a new game with a new layout, optionally at another difficulty.
    func newGame(_ difficulty: Difficulty? = nil) {
        replaceGame(with: Game(difficulty: difficulty ?? game.difficulty, questionMarksEnabled: questionMarksEnabled))
        isReplay = false
    }

    /// Replays the current layout from the start. Best times aren't recorded for replays.
    func restart() {
        let replaying = game.board.hasMines
        replaceGame(with: game.restarted())
        isReplay = replaying
    }

    /// Clears the results for one difficulty.
    func resetStatistics(for difficulty: Difficulty) {
        statistics.reset(difficulty)
        if lastResult?.difficulty == difficulty {
            lastResult = nil
        }
        saveStatistics()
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
        lastResult = nil
        isGameOverPanelDismissed = false
        isPaused = false
        scene.isPaused = false
        scene.show(game)
    }

    /// Starts the clock on the first reveal, and stops it and records the result when the game ends.
    private func updateClock(from oldState: GameState) {
        if oldState == .ready, game.state != .ready {
            clock.start()
        }
        if game.isOver, !oldState.isOver {
            clock.stop()
            recordResult()
        }
    }

    private func recordResult() {
        let won = game.state == .won
        let duration = clock.elapsed()
        let date = Date.now
        let rank = statistics.record(
            game.difficulty,
            won: won,
            duration: duration,
            date: date,
            countsForBestTimes: !isReplay
        )
        lastResult = GameResult(
            difficulty: game.difficulty,
            won: won,
            duration: duration,
            date: date,
            bestTimeRank: rank,
            isReplay: isReplay
        )
        saveStatistics()
    }

    private func saveStatistics() {
        guard let statisticsFile else { return }
        do {
            try statisticsFile.save(statistics)
        } catch {
            logger.error("Could not save statistics: \(error.localizedDescription, privacy: .public)")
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
