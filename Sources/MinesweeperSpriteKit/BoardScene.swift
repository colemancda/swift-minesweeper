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
            layoutCursor()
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

    /// Whether reveals cascade, mines explode and wins throw confetti.
    /// Turn off to respect Reduce Motion: every change then shows at once.
    public var animatesEffects = true

    /// Delay between flood-fill waves when cells open.
    public var revealWaveDelay: TimeInterval = 0.012

    /// Longest time a reveal cascade may take, in seconds.
    public var revealDuration: TimeInterval = 0.45

    /// Longest time the game-over sequence may take, in seconds.
    public var gameOverDuration: TimeInterval = 1.2

    /// Margin around the board, in points.
    public var boardInset: CGFloat = 12 {
        didSet { layoutBoard() }
    }

    /// Whether a wide board may be shown on its side in a tall view (and the other way round)
    /// when that gives bigger cells. Columns then run down the screen.
    public var allowsTransposition = false {
        didSet { layoutBoard() }
    }

    /// Whether the board is currently shown on its side.
    public private(set) var isTransposed = false

    /// Zoom relative to the fitted size: 1 fits the board in the view.
    public private(set) var zoom: CGFloat = 1

    public var maximumZoom: CGFloat = 4

    /// Largest cell size zooming can reach, in points.
    public var maximumZoomedCellSize: CGFloat = 96

    /// Current cell edge length, in points.
    public private(set) var cellSize: CGFloat = 0

    /// Pixels per point of the view the scene is shown in.
    public private(set) var displayScale: CGFloat = 2

    private let boardNode = SKNode()

    private let cameraNode = SKCameraNode()

    /// Camera scale applied during a pinch, before the zoom is baked into the cell size.
    private var gestureScale: CGFloat = 1

    private var cellNodes: [CellNode] = []

    private var factory: TileTextureFactory?

    /// The keyboard and accessibility cursor, if it has been used. See `BoardScene+Cursor.swift`.
    public internal(set) var cursor: Coordinate?

    let cursorNode = SKShapeNode()

    /// The press in progress, if any. See `BoardScene+Press.swift`.
    var press: Press?

    /// Cells drawn sunken because of the current press.
    private var pressedCells: Set<Coordinate> = []

    #if os(macOS)
    var isLeftMouseDown = false
    var isRightMouseDown = false
    var isControlClick = false
    var eventMonitor: Any?
    #endif

    #if os(iOS)
    var trackedTouch: UITouch?
    var touchStart: CGPoint = .zero
    var longPressFired = false
    /// Whether the tracked finger is panning a board larger than the screen.
    var isPanningTouch = false
    var lastTouchLocationInView: CGPoint = .zero
    var pinchRecognizer: UIPinchGestureRecognizer?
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
        cameraNode.name = "camera"
        addChild(cameraNode)
        cursorNode.name = "cursor"
        cursorNode.zPosition = 10
        cursorNode.isHidden = true
        addChild(cursorNode)
        camera = cameraNode
        buildCellNodes()
    }

    @available(*, unavailable)
    required init?(coder aDecoder: NSCoder) {
        fatalError("init(coder:) is not supported")
    }

    // MARK: - Showing a game

    /// Shows a new state of the game, updating only the cells whose tile changed.
    ///
    /// Pass the events that led to it to animate them: revealed cells cascade, an explosion goes off,
    /// or confetti falls.
    public func show(_ game: Game, events: [GameEvent] = []) {
        let resized = game.difficulty.width != self.game.difficulty.width
            || game.difficulty.height != self.game.difficulty.height
        let justEnded = !self.game.isOver && game.isOver
        self.game = game
        if game.isOver {
            cancelPress()
        }
        if resized {
            buildCellNodes()
            cursor = nil
            zoom = 1
            cameraNode.position = .zero
            layoutBoard()
        } else {
            refreshTiles(
                revealDelays: animatesEffects ? revealDelays(for: events) : [:],
                gameOverOrigin: justEnded && animatesEffects ? gameOverOrigin : nil
            )
            if animatesEffects {
                playEffects(for: events)
            }
        }
    }

    /// When each newly revealed cell should appear: one wave after another, fitting in ``revealDuration``.
    private func revealDelays(for events: [GameEvent]) -> [Coordinate: TimeInterval] {
        var delays: [Coordinate: TimeInterval] = [:]
        for case let .revealed(waves) in events where waves.count > 1 {
            let step = min(revealWaveDelay, revealDuration / Double(waves.count))
            for (index, wave) in waves.enumerated() {
                for coordinate in wave {
                    delays[coordinate] = Double(index) * step
                }
            }
        }
        return delays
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

    /// Columns and rows as shown on screen, after any transposition.
    public var displayColumns: Int { isTransposed ? game.difficulty.height : game.difficulty.width }

    public var displayRows: Int { isTransposed ? game.difficulty.width : game.difficulty.height }

    /// The board's size in points at the current cell size, as shown on screen.
    public var boardSize: CGSize {
        CGSize(width: CGFloat(displayColumns) * cellSize, height: CGFloat(displayRows) * cellSize)
    }

    /// Where a cell is drawn: its column and row on screen.
    public func displayPosition(of coordinate: Coordinate) -> (column: Int, row: Int) {
        isTransposed ? (coordinate.y, coordinate.x) : (coordinate.x, coordinate.y)
    }

    /// The cell drawn at a screen column and row.
    public func coordinate(column: Int, row: Int) -> Coordinate {
        isTransposed ? Coordinate(x: row, y: column) : Coordinate(x: column, y: row)
    }

    /// Centre of a cell in scene coordinates. Row 0 is at the top.
    public func position(of coordinate: Coordinate) -> CGPoint {
        let (column, row) = displayPosition(of: coordinate)
        return localPosition(column: column, row: row)
    }

    /// The cell under a point in scene coordinates, or `nil` if the point is off the board.
    public func coordinate(at point: CGPoint) -> Coordinate? {
        guard cellSize > 0 else { return nil }
        let local = convert(point, to: boardNode)
        let board = boardSize
        let column = Int(((local.x + board.width / 2) / cellSize).rounded(.down))
        let row = Int(((board.height / 2 - local.y) / cellSize).rounded(.down))
        guard (0 ..< displayColumns).contains(column), (0 ..< displayRows).contains(row) else { return nil }
        return coordinate(column: column, row: row)
    }

    private func localPosition(column: Int, row: Int) -> CGPoint {
        let board = boardSize
        return CGPoint(
            x: -board.width / 2 + (CGFloat(column) + 0.5) * cellSize,
            y: board.height / 2 - (CGFloat(row) + 0.5) * cellSize
        )
    }

    // MARK: - Zoom and pan

    /// Whether the board is larger than the view, so it can be panned.
    public var isScrollable: Bool {
        let board = boardSize
        return board.width + boardInset * 2 > size.width + 0.5 || board.height + boardInset * 2 > size.height + 0.5
    }

    /// The centre of the visible area, in board coordinates. `.zero` is the board's centre.
    public var visibleCenter: CGPoint { cameraNode.position }

    /// Moves the view over the board by `delta`, in view points. Positive x shows more of the right side.
    public func pan(by delta: CGVector) {
        cameraNode.position.x += delta.dx * cameraNode.xScale
        cameraNode.position.y += delta.dy * cameraNode.yScale
        clampCamera()
    }

    /// Multiplies the zoom by `factor`, keeping `anchor` (a scene point) still when given.
    public func zoom(by factor: CGFloat, anchor: CGPoint? = nil) {
        setZoom(zoom * factor, anchor: anchor)
    }

    /// Returns to the fitted size, centred.
    public func resetZoom() {
        cameraNode.position = .zero
        setZoom(1, anchor: nil)
    }

    /// Shows a pinch in progress by scaling the camera. Call ``endZoomGesture()`` to make it sharp.
    public func updateZoomGesture(scale: CGFloat) {
        let minimum = 1 / zoom
        let maximum = maximumZoom / zoom
        gestureScale = min(max(scale, minimum), maximum)
        cameraNode.setScale(1 / gestureScale)
    }

    /// Bakes the pinch into the cell size, so tiles are redrawn at full resolution.
    public func endZoomGesture() {
        let scale = gestureScale
        gestureScale = 1
        cameraNode.setScale(1)
        setZoom(zoom * scale, anchor: nil)
    }

    /// Pans as little as needed for a cell to be fully visible.
    public func scrollToVisible(_ coordinate: Coordinate) {
        guard isScrollable else { return }
        let point = position(of: coordinate)
        let halfWidth = size.width / 2 - cellSize
        let halfHeight = size.height / 2 - cellSize
        var center = cameraNode.position
        center.x = min(max(center.x, point.x - halfWidth), point.x + halfWidth)
        center.y = min(max(center.y, point.y - halfHeight), point.y + halfHeight)
        cameraNode.position = center
        clampCamera()
    }

    private func setZoom(_ newZoom: CGFloat, anchor: CGPoint?) {
        let clamped = min(max(newZoom, 1), maximumZoom)
        let oldCellSize = cellSize
        zoom = clamped
        layoutBoard()
        guard oldCellSize > 0, cellSize != oldCellSize else { return }
        // Keep the anchor (or the view centre) over the same part of the board.
        let ratio = cellSize / oldCellSize
        let fixed = anchor ?? cameraNode.position
        cameraNode.position = CGPoint(
            x: fixed.x * ratio - (fixed.x - cameraNode.position.x),
            y: fixed.y * ratio - (fixed.y - cameraNode.position.y)
        )
        clampCamera()
    }

    /// Keeps the board covering the view where it is larger, and centred where it is smaller.
    private func clampCamera() {
        let board = boardSize
        let scale = cameraNode.xScale
        let visible = CGSize(width: size.width * scale, height: size.height * scale)
        let slackX = max(0, (board.width + boardInset * 2 - visible.width) / 2)
        let slackY = max(0, (board.height + boardInset * 2 - visible.height) / 2)
        cameraNode.position = CGPoint(
            x: min(max(cameraNode.position.x, -slackX), slackX),
            y: min(max(cameraNode.position.y, -slackY), slackY)
        )
    }

    // MARK: - Scene lifecycle

    override public func didMove(to view: SKView) {
        super.didMove(to: view)
        #if canImport(UIKit)
        displayScale = view.traitCollection.displayScale
        installPinchRecognizer(in: view)
        #elseif canImport(AppKit)
        displayScale = view.window?.backingScaleFactor ?? NSScreen.main?.backingScaleFactor ?? 2
        startMonitoringEvents(in: view)
        #endif
        rebuildTextures()
    }

    override public func willMove(from view: SKView) {
        super.willMove(from: view)
        cancelPress()
        #if os(macOS)
        stopMonitoringEvents()
        #elseif os(iOS)
        removePinchRecognizer(from: view)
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

    /// The largest whole-point cell size that fits a board of `columns` × `rows` in the view.
    private func fittedCellSize(columns: Int, rows: Int) -> CGFloat {
        let available = CGSize(
            width: max(0, size.width - boardInset * 2),
            height: max(0, size.height - boardInset * 2)
        )
        return min(available.width / CGFloat(columns), available.height / CGFloat(rows)).rounded(.down)
    }

    /// Picks the orientation and cell size, then places every cell.
    private func layoutBoard() {
        guard size.width > 0, size.height > 0 else { return }
        let width = game.difficulty.width
        let height = game.difficulty.height
        if allowsTransposition, width != height {
            let normal = fittedCellSize(columns: width, rows: height)
            let sideways = fittedCellSize(columns: height, rows: width)
            // Only turn the board when it clearly helps, so it doesn't flip back and forth.
            isTransposed = isTransposed ? sideways >= normal : sideways > normal * 1.15
        } else {
            isTransposed = false
        }
        let fit = max(minimumCellSize, min(maximumCellSize, fittedCellSize(columns: displayColumns, rows: displayRows)))
        let newCellSize = min(max((fit * zoom).rounded(.down), minimumCellSize), max(fit, maximumZoomedCellSize))
        if newCellSize != cellSize || factory == nil {
            cellSize = newCellSize
            rebuildTextures()
        }
        let tileSize = CGSize(width: cellSize, height: cellSize)
        for node in cellNodes {
            let (column, row) = displayPosition(of: node.coordinate)
            node.size = tileSize
            node.position = localPosition(column: column, row: row)
        }
        clampCamera()
        layoutCursor()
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
    private func refreshTiles(
        force: Bool = false,
        revealDelays: [Coordinate: TimeInterval] = [:],
        gameOverOrigin origin: Coordinate? = nil
    ) {
        guard let factory else { return }
        let step = origin.map { gameOverStep(from: $0) } ?? 0
        for node in cellNodes {
            var tile = Tile(cell: game.board[node.coordinate], at: node.coordinate, state: game.state)
            if pressedCells.contains(node.coordinate), tile == .hidden || tile == .question {
                tile = .pressed
            }
            guard force || tile != node.tile || node.texture == nil else { continue }
            var delay: TimeInterval = 0
            var pop = false
            if let revealDelay = revealDelays[node.coordinate] {
                delay = revealDelay
                pop = true
            }
            if let origin, [.mine, .wrongFlag, .flag].contains(tile) {
                delay = TimeInterval(Self.ringDistance(origin, node.coordinate)) * step
            }
            node.show(tile, using: factory, after: delay, pop: pop)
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
