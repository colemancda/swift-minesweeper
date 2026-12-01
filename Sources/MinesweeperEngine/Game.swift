/// Where a game is in its lifecycle.
public enum GameState: Hashable, Sendable, Codable {

    /// Nothing revealed yet; the timer has not started.
    case ready

    case playing

    case won

    case lost(detonated: Coordinate)

    public var isOver: Bool {
        switch self {
        case .ready, .playing: false
        case .won, .lost: true
        }
    }
}

/// The rules of Minesweeper, applied to one board.
///
/// Every action returns the events it caused, so a view can animate them.
/// Actions that do nothing return an empty array.
public struct Game: Hashable, Sendable, Codable {

    public let difficulty: Difficulty

    /// Seed for mine placement. The same seed and first reveal always give the same board.
    public let seed: UInt64

    public private(set) var board: Board

    public private(set) var state: GameState = .ready

    /// The cell the mines were placed around.
    public private(set) var firstReveal: Coordinate?

    /// Whether secondary actions cycle through a question mark after the flag.
    public var questionMarksEnabled: Bool

    public private(set) var flagCount = 0

    public private(set) var revealedCount = 0

    /// Whether the mines are placed so the board can be solved from the first click without guessing.
    public let isNoGuess: Bool

    /// - Parameter noGuess: Place mines so the whole board follows by logic from the first click.
    public init(difficulty: Difficulty, seed: UInt64? = nil, questionMarksEnabled: Bool = true, noGuess: Bool = false) {
        self.difficulty = difficulty
        self.seed = seed ?? UInt64.random(in: .min ... .max)
        self.board = Board(width: difficulty.width, height: difficulty.height)
        self.questionMarksEnabled = questionMarksEnabled
        self.isNoGuess = noGuess
    }

    /// Creates a game with mines at fixed positions.
    init(difficulty: Difficulty, mines: some Sequence<Coordinate>, questionMarksEnabled: Bool = true) {
        self.init(difficulty: difficulty, seed: 0, questionMarksEnabled: questionMarksEnabled)
        board.placeMines(at: mines)
    }
}

// MARK: - Queries

public extension Game {

    /// Mines minus flags. Can be negative when the player places too many flags.
    var minesRemaining: Int { difficulty.mines - flagCount }

    var isOver: Bool { state.isOver }

    /// The same mine layout with a fresh state, for "restart this board".
    ///
    /// If no cell has been revealed yet, the new game also has no mines placed yet.
    func restarted() -> Game {
        var game = Game(difficulty: difficulty, seed: seed, questionMarksEnabled: questionMarksEnabled, noGuess: isNoGuess)
        if board.hasMines {
            game.board.placeMines(at: board.mineCoordinates)
            game.firstReveal = firstReveal
        }
        return game
    }
}

// MARK: - Actions

public extension Game {

    /// The primary action: reveal a hidden cell, or chord on a revealed number.
    mutating func primaryAction(_ coordinate: Coordinate) -> [GameEvent] {
        guard board.contains(coordinate) else { return [] }
        return board[coordinate].isRevealed ? chord(coordinate) : reveal(coordinate)
    }

    /// Reveals a hidden, unflagged cell. If it has no adjacent mines, its whole empty region opens.
    mutating func reveal(_ coordinate: Coordinate) -> [GameEvent] {
        guard !isOver, board.contains(coordinate) else { return [] }
        let cell = board[coordinate]
        guard cell.isHidden, !cell.isFlagged else { return [] }
        start(at: coordinate)
        if board[coordinate].isMine {
            return lose(at: coordinate)
        }
        let waves = floodReveal(from: [coordinate])
        return [.revealed(waves: waves)] + checkForWin()
    }

    /// Cycles a hidden cell's mark: none → flag → question (if enabled) → none.
    mutating func cycleMark(_ coordinate: Coordinate) -> [GameEvent] {
        guard !isOver, board.contains(coordinate) else { return [] }
        let index = board.index(of: coordinate)
        guard board.cells[index].isHidden else { return [] }
        let newMark: Cell.Mark = switch board.cells[index].mark {
        case .none: .flag
        case .flag: questionMarksEnabled ? .question : .none
        case .question: .none
        }
        setMark(newMark, at: index)
        return [.marked(coordinate, newMark)]
    }

    /// On a revealed number whose flag count matches it, reveals all other hidden neighbours.
    ///
    /// If a flag is in the wrong place, this reveals a mine and the game is lost.
    mutating func chord(_ coordinate: Coordinate) -> [GameEvent] {
        guard state == .playing, board.contains(coordinate) else { return [] }
        let cell = board[coordinate]
        guard cell.isRevealed, cell.adjacentMines > 0 else { return [] }
        let neighbors = board.neighbors(of: coordinate)
        let flagged = neighbors.count { board[$0].isFlagged }
        guard flagged == Int(cell.adjacentMines) else { return [] }
        let targets = neighbors.filter { board[$0].isHidden && !board[$0].isFlagged }
        guard !targets.isEmpty else { return [] }
        if let mine = targets.first(where: { board[$0].isMine }) {
            return lose(at: mine)
        }
        let waves = floodReveal(from: targets)
        return [.revealed(waves: waves)] + checkForWin()
    }
}

// MARK: - Rules

private extension Game {

    mutating func start(at coordinate: Coordinate) {
        if !board.hasMines {
            board = isNoGuess
                ? Self.noGuessBoard(difficulty: difficulty, seed: seed, firstReveal: coordinate)
                : Self.randomBoard(difficulty: difficulty, seed: seed, firstReveal: coordinate)
            firstReveal = coordinate
        }
        if state == .ready {
            state = .playing
        }
    }

    mutating func setMark(_ mark: Cell.Mark, at index: Int) {
        let wasFlag = board.cells[index].isFlagged
        board.cells[index].mark = mark
        flagCount += (mark == .flag ? 1 : 0) - (wasFlag ? 1 : 0)
    }

    /// Breadth-first reveal from `starts`, returning one array of coordinates per BFS layer.
    ///
    /// Callers pass only hidden, unflagged, safe cells.
    mutating func floodReveal(from starts: [Coordinate]) -> [[Coordinate]] {
        var waves = [[Coordinate]]()
        var frontier = [Coordinate]()
        for start in starts where markRevealed(start) {
            frontier.append(start)
        }
        while !frontier.isEmpty {
            waves.append(frontier)
            var next = [Coordinate]()
            for coordinate in frontier where board[coordinate].adjacentMines == 0 {
                for neighbor in board.neighbors(of: coordinate) {
                    let cell = board[neighbor]
                    guard cell.isHidden, !cell.isFlagged, !cell.isMine else { continue }
                    if markRevealed(neighbor) {
                        next.append(neighbor)
                    }
                }
            }
            frontier = next
        }
        return waves
    }

    /// Reveals one cell, clearing any question mark. Returns false if it was already revealed.
    mutating func markRevealed(_ coordinate: Coordinate) -> Bool {
        let index = board.index(of: coordinate)
        guard board.cells[index].isHidden else { return false }
        board.cells[index].isRevealed = true
        board.cells[index].mark = .none
        revealedCount += 1
        return true
    }

    mutating func lose(at coordinate: Coordinate) -> [GameEvent] {
        let index = board.index(of: coordinate)
        board.cells[index].isRevealed = true
        board.cells[index].mark = .none
        state = .lost(detonated: coordinate)
        var mines = [Coordinate]()
        var wrongFlags = [Coordinate]()
        for (index, cell) in board.cells.enumerated() {
            let position = board.coordinate(at: index)
            if cell.isMine, !cell.isFlagged, position != coordinate {
                mines.append(position)
            } else if !cell.isMine, cell.isFlagged {
                wrongFlags.append(position)
            }
        }
        return [
            .exploded(coordinate),
            .gameOver(won: false, mines: mines, wrongFlags: wrongFlags),
        ]
    }

    mutating func checkForWin() -> [GameEvent] {
        guard revealedCount == difficulty.safeCellCount else { return [] }
        state = .won
        var flagged = [Coordinate]()
        for index in board.cells.indices where board.cells[index].isMine && !board.cells[index].isFlagged {
            setMark(.flag, at: index)
            flagged.append(board.coordinate(at: index))
        }
        return [.gameOver(won: true, mines: flagged, wrongFlags: [])]
    }
}

// MARK: - Mine placement

extension Game {

    /// How many layouts to try for a no-guess board before settling for the last one.
    static let noGuessAttempts = 500

    static func randomBoard(difficulty: Difficulty, seed: UInt64, firstReveal: Coordinate) -> Board {
        var board = Board(width: difficulty.width, height: difficulty.height)
        var generator = SeededRandom(seed: seed)
        board.placeMines(count: difficulty.mines, avoiding: firstReveal, using: &generator)
        return board
    }

    /// Tries layouts from a sequence of seeds until one can be solved by logic from `firstReveal`.
    ///
    /// The same seed and first reveal always give the same board. Very dense boards may have no
    /// solvable layout; then the last one tried is used.
    static func noGuessBoard(difficulty: Difficulty, seed: UInt64, firstReveal: Coordinate) -> Board {
        var board = randomBoard(difficulty: difficulty, seed: seed, firstReveal: firstReveal)
        for attempt in 0 ..< noGuessAttempts {
            if attempt > 0 {
                let attemptSeed = seed &+ UInt64(attempt) &* 0x9E37_79B9_7F4A_7C15
                board = randomBoard(difficulty: difficulty, seed: attemptSeed, firstReveal: firstReveal)
            }
            var trial = Game(difficulty: difficulty, mines: board.mineCoordinates)
            _ = trial.reveal(firstReveal)
            if Solver.isSolvableWithoutGuessing(trial) {
                return board
            }
        }
        return board
    }
}
