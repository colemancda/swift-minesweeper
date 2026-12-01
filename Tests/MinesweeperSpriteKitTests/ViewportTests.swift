import CoreGraphics
import MinesweeperEngine
import Testing
@testable import MinesweeperSpriteKit

@MainActor
@Suite struct ViewportTests {

    private func scene(_ difficulty: Difficulty, size: CGSize, transposes: Bool = false) -> BoardScene {
        let scene = BoardScene(game: Game(difficulty: difficulty, seed: 1))
        scene.allowsTransposition = transposes
        scene.size = size
        return scene
    }

    // MARK: Transposition

    @Test func wideBoardTurnsInATallView() {
        let phone = scene(.expert, size: CGSize(width: 390, height: 700), transposes: true)
        #expect(phone.isTransposed)
        #expect(phone.displayColumns == 16)
        #expect(phone.displayRows == 30)
        let upright = scene(.expert, size: CGSize(width: 390, height: 700))
        #expect(phone.cellSize > upright.cellSize)
    }

    @Test func squareBoardsAndWideViewsStayUpright() {
        #expect(!scene(.intermediate, size: CGSize(width: 390, height: 700), transposes: true).isTransposed)
        #expect(!scene(.expert, size: CGSize(width: 1000, height: 600), transposes: true).isTransposed)
    }

    @Test func transposedPointsRoundTrip() {
        let phone = scene(.expert, size: CGSize(width: 390, height: 700), transposes: true)
        for coordinate in Game(difficulty: .expert).board.coordinates {
            #expect(phone.coordinate(at: phone.position(of: coordinate)) == coordinate)
        }
        // Column 29 of the model is the bottom row on screen.
        #expect(phone.position(of: Coordinate(x: 29, y: 0)).y < phone.position(of: Coordinate(x: 0, y: 0)).y)
    }

    @Test func rotatingTheViewTurnsTheBoardBack() {
        let phone = scene(.expert, size: CGSize(width: 390, height: 700), transposes: true)
        phone.size = CGSize(width: 700, height: 390)
        #expect(!phone.isTransposed)
    }

    // MARK: Zoom and pan

    @Test func zoomingEnlargesCellsAndMakesTheBoardScrollable() {
        let scene = scene(.intermediate, size: CGSize(width: 600, height: 600))
        let fitted = scene.cellSize
        #expect(!scene.isScrollable)
        scene.zoom(by: 2)
        #expect(scene.cellSize == fitted * 2)
        #expect(scene.isScrollable)
        scene.resetZoom()
        #expect(scene.cellSize == fitted)
        #expect(scene.visibleCenter == .zero)
    }

    @Test func zoomIsClamped() {
        let scene = scene(.beginner, size: CGSize(width: 600, height: 600))
        scene.zoom(by: 0.2)
        #expect(scene.zoom == 1)
        scene.zoom(by: 100)
        #expect(scene.zoom == scene.maximumZoom)
        #expect(scene.cellSize <= scene.maximumZoomedCellSize)
    }

    @Test func panningStopsAtTheBoardEdges() {
        let scene = scene(.intermediate, size: CGSize(width: 600, height: 600))
        scene.pan(by: CGVector(dx: 500, dy: 0))
        #expect(scene.visibleCenter == .zero, "a board that fits can't be panned")
        scene.zoom(by: 3)
        scene.pan(by: CGVector(dx: 10_000, dy: -10_000))
        let limitX = (scene.boardSize.width + scene.boardInset * 2 - scene.size.width) / 2
        let limitY = (scene.boardSize.height + scene.boardInset * 2 - scene.size.height) / 2
        #expect(abs(scene.visibleCenter.x - limitX) < 0.01)
        #expect(abs(scene.visibleCenter.y + limitY) < 0.01)
    }

    @Test func pointsMapThroughThePannedCamera() {
        let scene = scene(.intermediate, size: CGSize(width: 600, height: 600))
        scene.zoom(by: 3)
        scene.pan(by: CGVector(dx: 200, dy: 120))
        for coordinate in Game(difficulty: .intermediate).board.coordinates {
            #expect(scene.coordinate(at: scene.position(of: coordinate)) == coordinate)
        }
    }

    @Test func pinchBakesIntoCellSize() {
        let scene = scene(.intermediate, size: CGSize(width: 600, height: 600))
        let fitted = scene.cellSize
        scene.updateZoomGesture(scale: 1.5)
        #expect(scene.cellSize == fitted, "cells are redrawn only when the pinch ends")
        scene.endZoomGesture()
        #expect(scene.cellSize == (fitted * 1.5).rounded(.down))
    }

    @Test func largeBoardsScrollAtMinimumCellSize() {
        let scene = scene(try! Difficulty.custom(width: 50, height: 50, mines: 300), size: CGSize(width: 390, height: 600))
        #expect(scene.cellSize == scene.minimumCellSize)
        #expect(scene.isScrollable)
    }
}

@MainActor
@Suite struct CursorTests {

    private final class Recorder: BoardSceneDelegate {
        var actions: [BoardAction] = []
        func boardScene(_ scene: BoardScene, didRequest action: BoardAction) {
            actions.append(action)
        }
    }

    private let recorder = Recorder()

    private func scene(transposed: Bool = false) -> BoardScene {
        let scene = BoardScene(game: Game(difficulty: .expert, seed: 1))
        scene.allowsTransposition = transposed
        scene.size = transposed ? CGSize(width: 390, height: 700) : CGSize(width: 1000, height: 600)
        scene.boardDelegate = recorder
        return scene
    }

    @Test func firstMoveShowsTheCursorInTheMiddle() {
        let scene = scene()
        #expect(scene.cursor == nil)
        scene.moveCursor(columns: 1, rows: 0)
        #expect(scene.cursor == Coordinate(x: 15, y: 8))
    }

    @Test func cursorMovesAndStopsAtEdges() {
        let scene = scene()
        scene.showCursor(at: Coordinate(x: 0, y: 0))
        scene.moveCursor(columns: -1, rows: -1)
        #expect(scene.cursor == Coordinate(x: 0, y: 0))
        scene.moveCursor(columns: 3, rows: 2)
        #expect(scene.cursor == Coordinate(x: 3, y: 2))
        scene.moveCursor(columns: 100, rows: 100)
        #expect(scene.cursor == Coordinate(x: 29, y: 15))
    }

    @Test func arrowsFollowTheScreenWhenTransposed() {
        let scene = scene(transposed: true)
        #expect(scene.isTransposed)
        scene.showCursor(at: Coordinate(x: 0, y: 0))
        scene.moveCursor(columns: 0, rows: 1)
        #expect(scene.cursor == Coordinate(x: 1, y: 0), "down the screen is along the model's row when on its side")
    }

    @Test func activatingReportsTheAction() {
        let scene = scene()
        scene.activateCursor(.primary)
        #expect(recorder.actions.isEmpty, "nothing without a cursor")
        scene.showCursor(at: Coordinate(x: 4, y: 5))
        scene.activateCursor(.primary)
        scene.activateCursor(.secondary)
        scene.activateCursor(.chord)
        let c = Coordinate(x: 4, y: 5)
        #expect(recorder.actions == [.primary(c), .secondary(c), .chord(c)])
    }

    @Test func pointerInputHidesTheCursor() {
        let scene = scene()
        scene.showCursor(at: Coordinate(x: 2, y: 2))
        scene.beginPress(.primary, at: scene.position(of: Coordinate(x: 3, y: 3)))
        #expect(scene.cursor == nil)
    }

    @Test func cursorScrollsIntoView() {
        let scene = scene()
        scene.zoom(by: 3)
        scene.showCursor(at: Coordinate(x: 29, y: 15))
        let point = scene.position(of: Coordinate(x: 29, y: 15))
        #expect(abs(point.x - scene.visibleCenter.x) <= scene.size.width / 2)
        #expect(abs(point.y - scene.visibleCenter.y) <= scene.size.height / 2)
    }
}
