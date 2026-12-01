import MinesweeperEngine
import SpriteKit
#if os(macOS)
import AppKit
#elseif os(iOS)
import UIKit
#endif

/// Draws a ``Game``'s board, centred and sized to fit the view.
///
/// The scene makes no game decisions: it shows whatever game it is given.
@MainActor
public final class BoardScene: SKScene {

    public private(set) var game: Game

    public weak var boardDelegate: (any BoardSceneDelegate)?

    /// What a plain click or tap does.
    public var inputMode: BoardInputMode = .reveal

    /// How long a touch must be held to flag a cell.
    public var longPressDuration: TimeInterval = 0.35

    public var theme: Theme {
        didSet {
            guard theme != oldValue else { return }
            backgroundColor = theme.background.skColor
            rebuildTextures()
        }
    }

    public var icons: IconSource = .builtIn {
        didSet { rebuildTextures() }
    }

    /// Cells never get smaller than this. Larger boards will need to scroll.
    public var minimumCellSize: CGFloat = 16 {
        didSet { layoutBoard() }
    }

    /// Cells never get larger than this, so small boards don't fill the screen with huge tiles.
    public var maximumCellSize: CGFloat = 48 {
        didSet { layoutBoard() }
    }

    /// Whether game-over tiles appear one ring at a time instead of all at once.
    /// Turn off to respect Reduce Motion.
    public var animatesGameOver = true

    /// Longest time the game-over sequence may take, in seconds.
    public var gameOverDuration: TimeInterval = 1.2

    /// Margin around the board, in points.
    public var boardInset: CGFloat = 12 {
        didSet { layoutBoard() }
    }

    /// Current cell edge length, in points.
    public private(set) var cellSize: CGFloat = 0

    /// Pixels per point of the view the scene is shown in.
    public private(set) var displayScale: CGFloat = 2

    private let boardNode = SKNode()

    private var cellNodes: [CellNode] = []

    private var factory: TileTextureFactory?

    /// The press in progress, if any. See `BoardScene+Press.swift`.
    var press: Press?

    /// Cells drawn sunken because of the current press.
    private var pressedCells: Set<Coordinate> = []

    #if os(macOS)
    var isLeftMouseDown = false
    var isRightMouseDown = false
    var isControlClick = false
    var otherMouseMonitor: Any?
    #endif

    #if os(iOS)
    var trackedTouch: UITouch?
    var touchStart: CGPoint = .zero
    var longPressFired = false
    #endif

    public init(game: Game, theme: Theme = .light) {
        self.game = game
        self.theme = theme
        super.init(size: CGSize(width: 1, height: 1))
        scaleMode = .resizeFill
        anchorPoint = CGPoint(x: 0.5, y: 0.5)
        backgroundColor = theme.background.skColor
        boardNode.name = "board"
        addChild(boardNode)
        buildCellNodes()
    }

    @available(*, unavailable)
    required init?(coder aDecoder: NSCoder) {
        fatalError("init(coder:) is not supported")
    }

    // MARK: - Showing a game

    /// Shows a new state of the game, updating only the cells whose tile changed.
    public func show(_ game: Game) {
        let resized = game.difficulty.width != self.game.difficulty.width
            || game.difficulty.height != self.game.difficulty.height
        let justEnded = !self.game.isOver && game.isOver
        self.game = game
        if game.isOver {
            cancelPress()
        }
        if resized {
            buildCellNodes()
            layoutBoard()
        } else {
            refreshTiles(gameOverOrigin: justEnded && animatesGameOver ? gameOverOrigin : nil)
        }
    }

    /// Where the game-over sequence spreads from: the mine that went off, or the board's centre on a win.
    private var gameOverOrigin: Coordinate {
        if case let .lost(detonated) = game.state {
            return detonated
        }
        return Coordinate(x: game.difficulty.width / 2, y: game.difficulty.height / 2)
    }

    /// Whether a cell is still waiting to show its game-over tile.
    func hasPendingTexture(at coordinate: Coordinate) -> Bool {
        guard game.board.contains(coordinate) else { return false }
        return cellNodes[game.board.index(of: coordinate)].hasPendingTexture
    }

    /// The tile currently shown for a cell.
    public func tile(at coordinate: Coordinate) -> Tile? {
        guard game.board.contains(coordinate) else { return nil }
        return cellNodes[game.board.index(of: coordinate)].tile
    }

    public var cellNodeCount: Int { cellNodes.count }

    // MARK: - Geometry

    /// The board's size in points at the current cell size.
    public var boardSize: CGSize {
        CGSize(
            width: CGFloat(game.difficulty.width) * cellSize,
            height: CGFloat(game.difficulty.height) * cellSize
        )
    }

    /// Centre of a cell in scene coordinates. Row 0 is at the top.
    public func position(of coordinate: Coordinate) -> CGPoint {
        let board = boardSize
        let local = CGPoint(
            x: -board.width / 2 + (CGFloat(coordinate.x) + 0.5) * cellSize,
            y: board.height / 2 - (CGFloat(coordinate.y) + 0.5) * cellSize
        )
        return convert(local, from: boardNode)
    }

    /// The cell under a point in scene coordinates, or `nil` if the point is off the board.
    public func coordinate(at point: CGPoint) -> Coordinate? {
        guard cellSize > 0 else { return nil }
        let local = convert(point, to: boardNode)
        let board = boardSize
        let x = Int(((local.x + board.width / 2) / cellSize).rounded(.down))
        let y = Int(((board.height / 2 - local.y) / cellSize).rounded(.down))
        let coordinate = Coordinate(x: x, y: y)
        return game.board.contains(coordinate) ? coordinate : nil
    }

    // MARK: - Scene lifecycle

    override public func didMove(to view: SKView) {
        super.didMove(to: view)
        #if canImport(UIKit)
        displayScale = view.traitCollection.displayScale
        #elseif canImport(AppKit)
        displayScale = view.window?.backingScaleFactor ?? NSScreen.main?.backingScaleFactor ?? 2
        startMonitoringOtherMouse(in: view)
        #endif
        rebuildTextures()
    }

    override public func willMove(from view: SKView) {
        super.willMove(from: view)
        cancelPress()
        #if os(macOS)
        stopMonitoringOtherMouse()
        #endif
    }

    override public func didChangeSize(_ oldSize: CGSize) {
        super.didChangeSize(oldSize)
        layoutBoard()
    }

    // MARK: - Layout

    private func buildCellNodes() {
        boardNode.removeAllChildren()
        cellNodes = game.board.coordinates.map { coordinate in
            let node = CellNode(coordinate: coordinate, tile: Tile(cell: game.board[coordinate], at: coordinate, state: game.state))
            boardNode.addChild(node)
            return node
        }
    }

    /// Picks a cell size that fits the view and places every cell.
    private func layoutBoard() {
        guard size.width > 0, size.height > 0 else { return }
        let available = CGSize(
            width: max(0, size.width - boardInset * 2),
            height: max(0, size.height - boardInset * 2)
        )
        let fit = min(
            available.width / CGFloat(game.difficulty.width),
            available.height / CGFloat(game.difficulty.height)
        )
        let newCellSize = max(minimumCellSize, min(maximumCellSize, fit.rounded(.down)))
        if newCellSize != cellSize || factory == nil {
            cellSize = newCellSize
            rebuildTextures()
        }
        let board = boardSize
        let tileSize = CGSize(width: cellSize, height: cellSize)
        for node in cellNodes {
            node.size = tileSize
            node.position = CGPoint(
                x: -board.width / 2 + (CGFloat(node.coordinate.x) + 0.5) * cellSize,
                y: board.height / 2 - (CGFloat(node.coordinate.y) + 0.5) * cellSize
            )
        }
    }

    private func rebuildTextures() {
        guard cellSize > 0 else { return }
        factory = TileTextureFactory(theme: theme, pointSize: cellSize, scale: displayScale, icons: icons)
        refreshTiles(force: true)
    }

    /// Sinks `cells` to show what the current press will act on.
    func setPressedCells(_ cells: Set<Coordinate>) {
        guard cells != pressedCells else { return }
        pressedCells = cells
        refreshTiles()
    }

    /// Updates every cell whose tile changed.
    ///
    /// With a `gameOverOrigin`, mines, wrong flags and automatic flags appear in rings spreading from it.
    private func refreshTiles(force: Bool = false, gameOverOrigin origin: Coordinate? = nil) {
        guard let factory else { return }
        let step = origin.map { gameOverStep(from: $0) } ?? 0
        for node in cellNodes {
            var tile = Tile(cell: game.board[node.coordinate], at: node.coordinate, state: game.state)
            if pressedCells.contains(node.coordinate), tile == .hidden || tile == .question {
                tile = .pressed
            }
            guard force || tile != node.tile || node.texture == nil else { continue }
            var delay: TimeInterval = 0
            if let origin, [.mine, .wrongFlag, .flag].contains(tile) {
                delay = TimeInterval(Self.ringDistance(origin, node.coordinate)) * step
            }
            node.show(tile, using: factory, after: delay)
        }
    }

    /// Delay between rings, so the whole sequence fits in ``gameOverDuration``.
    private func gameOverStep(from origin: Coordinate) -> TimeInterval {
        let corners = [
            Coordinate(x: 0, y: 0),
            Coordinate(x: game.difficulty.width - 1, y: 0),
            Coordinate(x: 0, y: game.difficulty.height - 1),
            Coordinate(x: game.difficulty.width - 1, y: game.difficulty.height - 1),
        ]
        let farthest = corners.map { Self.ringDistance(origin, $0) }.max() ?? 1
        return min(0.04, gameOverDuration / Double(max(farthest, 1)))
    }

    /// Number of rings between two cells: the larger of the column and row distances.
    private static func ringDistance(_ a: Coordinate, _ b: Coordinate) -> Int {
        max(abs(a.x - b.x), abs(a.y - b.y))
    }
}
