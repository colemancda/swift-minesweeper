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

    /// How many hints were used. Each one after the first reveal added ``GameController/hintPenalty``.
    let hintsUsed: Int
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

    /// The statistics shown: this device's, combined with other devices' when iCloud sync is on.
    private(set) var statistics: Statistics

    /// This device's own results, kept in the local statistics file.
    @ObservationIgnored
    private var ownStatistics: Statistics

    /// Whether statistics are shared with the player's other devices through iCloud.
    var syncsStatistics = true {
        didSet {
            guard syncsStatistics != oldValue else { return }
            if syncsStatistics { publishStatistics() }
            refreshStatistics()
        }
    }

    /// Whether winning times are posted to Game Center leaderboards.
    var submitsScores = true

    @ObservationIgnored
    let gameCenter = GameCenter()

    @ObservationIgnored
    private let cloud: CloudStatistics?

    /// How the most recent game ended, until a new one starts.
    private(set) var lastResult: GameResult?

    /// Whether the player closed the game-over panel to look at the board.
    var isGameOverPanelDismissed = false

    /// Whether the current game replays an earlier layout.
    private(set) var isReplay = false

    /// Hints used in the current game.
    private(set) var hintsUsed = 0

    /// Time added for each hint taken after the first reveal.
    static let hintPenalty: Duration = .seconds(10)

    /// Whether new games are generated so they can be solved without guessing.
    var noGuessEnabled = false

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

    /// The keyboard and VoiceOver cursor, mirrored from the scene so views can observe it.
    private(set) var cursor: Coordinate?

    @ObservationIgnored
    let sounds = SoundEffects()

    @ObservationIgnored
    let scene: BoardScene

    @ObservationIgnored
    private let statisticsFile: StatisticsFile?

    @ObservationIgnored
    private let savedGameFile: SavedGameFile?

    @ObservationIgnored
    private let logger = Logger(subsystem: "com.colemancda.Minesweeper", category: "Statistics")

    /// - Parameters:
    ///   - statisticsFile: Where results are saved. `nil` keeps them in memory only, for previews.
    ///   - savedGameFile: Where an unfinished game is kept between launches. `nil` turns this off.
    ///   - usesCloud: Whether to share statistics through iCloud. Off for previews.
    init(
        difficulty: Difficulty = .beginner,
        statisticsFile: StatisticsFile? = try? .standard(),
        savedGameFile: SavedGameFile? = try? .standard(),
        usesCloud: Bool = true
    ) {
        // Pick up an unfinished game from the last launch, paused so the clock doesn't run unseen.
        let saved = (try? savedGameFile?.load()).flatMap { $0 }.flatMap { $0.game.state == .playing ? $0 : nil }
        let game = saved?.game ?? Game(difficulty: difficulty)
        self.game = game
        self.scene = BoardScene(game: game)
        self.statisticsFile = statisticsFile
        self.savedGameFile = savedGameFile
        self.cloud = usesCloud ? CloudStatistics() : nil
        let own: Statistics
        do {
            own = try statisticsFile?.load() ?? Statistics()
        } catch {
            // Keep the unreadable file untouched; it is only replaced once a new result is saved.
            own = Statistics()
            Logger(subsystem: "com.colemancda.Minesweeper", category: "Statistics")
                .error("Could not load statistics: \(error.localizedDescription, privacy: .public)")
        }
        ownStatistics = own
        statistics = own
        scene.boardDelegate = self
        cloud?.onChange = { [weak self] in self?.refreshStatistics() }
        refreshStatistics()
        if let saved {
            clock.add(saved.elapsed)
            isReplay = saved.isReplay
            hintsUsed = saved.hintsUsed
            questionMarksEnabled = saved.game.questionMarksEnabled
            isPaused = true
            scene.isPaused = true
        }
    }

    var difficulty: Difficulty { game.difficulty }

    /// Pausing only makes sense while the clock is running.
    var canPause: Bool { game.state == .playing }

    // MARK: - Commands

    /// Starts a new game with a new layout, optionally at another difficulty.
    func newGame(_ difficulty: Difficulty? = nil) {
        replaceGame(with: Game(
            difficulty: difficulty ?? game.difficulty,
            questionMarksEnabled: questionMarksEnabled,
            noGuess: noGuessEnabled
        ))
        isReplay = false
    }

    /// Points the cursor at a safe cell. After the first reveal each hint adds ``hintPenalty`` to the time.
    func showHint() {
        guard !isPaused, let hint = game.hint() else { return }
        scene.showCursor(at: hint.coordinate)
        cursor = scene.cursor
        hintsUsed += 1
        if game.state == .playing {
            clock.add(Self.hintPenalty)
        }
    }

    var canShowHint: Bool { !isPaused && !game.isOver }

    // MARK: - Saving

    /// Saves a game in progress so it survives the app quitting, or removes the save when there is none.
    func saveSession() {
        guard let savedGameFile else { return }
        do {
            if game.state == .playing {
                try savedGameFile.save(SavedGame(game: game, elapsed: clock.elapsed(), isReplay: isReplay, hintsUsed: hintsUsed))
                logger.debug("Saved the game in progress")
            } else {
                try savedGameFile.delete()
                logger.debug("No game in progress; removed any saved game")
            }
        } catch {
            logger.error("Could not save the game: \(error.localizedDescription, privacy: .public)")
        }
    }

    /// Replays the current layout from the start. Best times aren't recorded for replays.
    func restart() {
        let replaying = game.board.hasMines
        replaceGame(with: game.restarted())
        isReplay = replaying
    }

    /// Clears the results for one difficulty.
    /// Clears the results for one difficulty, on every device when iCloud sync is on.
    func resetStatistics(for difficulty: Difficulty) {
        ownStatistics.reset(difficulty)
        if syncsStatistics {
            cloud?.resetOtherDevices(difficulty)
        }
        if lastResult?.difficulty == difficulty {
            lastResult = nil
        }
        saveStatistics()
        publishStatistics()
        refreshStatistics()
    }

    /// Recombines the shown statistics, for example after another device shared new results.
    func refreshStatistics() {
        if syncsStatistics, let cloud {
            statistics = .combining([ownStatistics] + cloud.otherDevices())
        } else {
            statistics = ownStatistics
        }
    }

    // MARK: - Cursor and zoom

    /// Moves the cursor on screen, showing it in the middle of the board the first time.
    func moveCursor(columns: Int, rows: Int) {
        guard !isPaused else { return }
        scene.moveCursor(columns: columns, rows: rows)
        cursor = scene.cursor
    }

    /// Moves the cursor to the next or previous cell in reading order, wrapping between rows.
    func stepCursor(forward: Bool) {
        guard !isPaused else { return }
        guard let current = scene.cursor else {
            moveCursor(columns: 0, rows: 0)
            return
        }
        let (column, row) = scene.displayPosition(of: current)
        var index = row * scene.displayColumns + column + (forward ? 1 : -1)
        index = min(max(index, 0), scene.displayColumns * scene.displayRows - 1)
        scene.showCursor(at: scene.coordinate(column: index % scene.displayColumns, row: index / scene.displayColumns))
        cursor = scene.cursor
    }

    func activateCursor(_ action: CursorAction) {
        guard !isPaused else { return }
        if scene.cursor == nil {
            moveCursor(columns: 0, rows: 0)
            return
        }
        scene.activateCursor(action)
    }

    func zoomIn() { scene.zoom(by: 1.25) }

    func zoomOut() { scene.zoom(by: 0.8) }

    func resetZoom() { scene.resetZoom() }

    /// A spoken description of the cell under the cursor.
    var cursorDescription: String? {
        guard let cursor else { return nil }
        let (column, row) = scene.displayPosition(of: cursor)
        let position = String(localized: "Row \(row + 1), column \(column + 1)")
        let state: String = switch scene.tile(at: cursor) ?? .hidden {
        case .hidden, .pressed: String(localized: "hidden")
        case .flag: String(localized: "flagged")
        case .question: String(localized: "question mark")
        case .revealed(0): String(localized: "empty")
        case let .revealed(count): count == 1
            ? String(localized: "1 mine nearby")
            : String(localized: "\(Int(count)) mines nearby")
        case .mine: String(localized: "mine")
        case .detonated: String(localized: "exploded mine")
        case .wrongFlag: String(localized: "wrong flag")
        }
        return "\(position): \(state)"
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
        hintsUsed = 0
        lastResult = nil
        isGameOverPanelDismissed = false
        isPaused = false
        scene.isPaused = false
        scene.show(game)
        cursor = scene.cursor
        saveSession()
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
        ownStatistics.record(game.difficulty, won: won, duration: duration, date: date, countsForBestTimes: !isReplay)
        saveStatistics()
        publishStatistics()
        refreshStatistics()
        // The rank among all devices' times, as shown in the statistics view.
        let rank = won && !isReplay
            ? statistics[game.difficulty].bestTimes.firstIndex { $0.date == date && $0.duration == duration }
            : nil
        if won, !isReplay, hintsUsed == 0, submitsScores {
            gameCenter.submit(duration, for: game.difficulty)
        }
        lastResult = GameResult(
            difficulty: game.difficulty,
            won: won,
            duration: duration,
            date: date,
            bestTimeRank: rank,
            isReplay: isReplay,
            hintsUsed: hintsUsed
        )
        saveSession()
    }

    private func publishStatistics() {
        guard syncsStatistics else { return }
        cloud?.publish(ownStatistics)
    }

    private func saveStatistics() {
        guard let statisticsFile else { return }
        do {
            try statisticsFile.save(ownStatistics)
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
        cursor = scene.cursor
        guard !events.isEmpty else { return }
        updateClock(from: oldState)
        scene.show(game, events: events)
        sounds.play(for: events)
    }

    func boardScene(_ scene: BoardScene, isPressingChanged isPressing: Bool) {
        self.isPressing = isPressing
    }
}
