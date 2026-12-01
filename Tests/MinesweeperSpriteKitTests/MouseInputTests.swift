#if os(macOS)
import AppKit
import MinesweeperEngine
import SpriteKit
import Testing
@testable import MinesweeperSpriteKit

/// Sends real mouse events through an `SKView` in an off-screen window, to check the view forwards them to the scene.
@MainActor
@Suite struct MouseInputTests {

    private final class Recorder: BoardSceneDelegate {
        var actions: [BoardAction] = []
        func boardScene(_ scene: BoardScene, didRequest action: BoardAction) {
            actions.append(action)
        }
    }

    private let window: NSWindow

    private let view: SKView

    private let scene: BoardScene

    private let recorder = Recorder()

    init() {
        window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 400, height: 400), styleMask: [.titled], backing: .buffered, defer: true)
        view = SKView(frame: NSRect(x: 0, y: 0, width: 400, height: 400))
        window.contentView = view
        var game = Game(difficulty: .beginner, seed: 9)
        _ = game.reveal(Coordinate(x: 4, y: 4))
        scene = BoardScene(game: game)
        scene.size = view.bounds.size
        scene.boardDelegate = recorder
        view.presentScene(scene)
    }

    private func event(_ type: NSEvent.EventType, at coordinate: Coordinate, modifiers: NSEvent.ModifierFlags = []) -> NSEvent {
        let point = view.convert(scene.convertPoint(toView: scene.position(of: coordinate)), to: nil)
        return NSEvent.mouseEvent(
            with: type, location: point, modifierFlags: modifiers, timestamp: 0,
            windowNumber: window.windowNumber, context: nil, eventNumber: 0, clickCount: 1, pressure: 1
        )!
    }

    private var hiddenCell: Coordinate {
        scene.game.board.coordinates.first { scene.game.board[$0].isHidden }!
    }

    @Test func leftClickReportsPrimaryOnRelease() {
        let cell = hiddenCell
        view.mouseDown(with: event(.leftMouseDown, at: cell))
        #expect(scene.tile(at: cell) == .pressed)
        #expect(recorder.actions.isEmpty)
        view.mouseUp(with: event(.leftMouseUp, at: cell))
        #expect(recorder.actions == [.primary(cell)])
    }

    @Test func rightClickReportsSecondaryOnPress() {
        let cell = hiddenCell
        view.rightMouseDown(with: event(.rightMouseDown, at: cell))
        #expect(recorder.actions == [.secondary(cell)])
        view.rightMouseUp(with: event(.rightMouseUp, at: cell))
        #expect(recorder.actions == [.secondary(cell)])
    }

    @Test func controlClickReportsSecondary() {
        let cell = hiddenCell
        view.mouseDown(with: event(.leftMouseDown, at: cell, modifiers: .control))
        view.mouseUp(with: event(.leftMouseUp, at: cell, modifiers: .control))
        #expect(recorder.actions == [.secondary(cell)])
    }

    @Test func bothButtonsChord() {
        let cell = Coordinate(x: 4, y: 4)
        view.mouseDown(with: event(.leftMouseDown, at: cell))
        view.rightMouseDown(with: event(.rightMouseDown, at: cell))
        view.rightMouseUp(with: event(.rightMouseUp, at: cell))
        view.mouseUp(with: event(.leftMouseUp, at: cell))
        #expect(recorder.actions == [.chord(cell)])
    }

    @Test func middleButtonChords() {
        let cell = Coordinate(x: 4, y: 4)
        // Local monitors don't see events sent from code, so call the monitor's handler directly.
        #expect(scene.handleMonitoredEvent(event(.otherMouseDown, at: cell), in: view))
        #expect(scene.handleMonitoredEvent(event(.otherMouseUp, at: cell), in: view))
        #expect(recorder.actions == [.chord(cell)])
    }
}
#endif

#if os(macOS)
@MainActor
@Suite struct ScrollInputTests {

    /// Scroll events reach the scene through the same event monitor as the middle button,
    /// which `MouseInputTests` covers; this checks what the scene does with them.
    @Test func scrollingPansWithTheFingers() throws {
        let scene = BoardScene(game: Game(difficulty: .expert, seed: 1))
        scene.size = CGSize(width: 400, height: 400)
        scene.zoom(by: 3)
        let before = scene.visibleCenter
        // Fingers moving left and up (natural scrolling) reveal more of the right and bottom.
        let cgEvent = try #require(CGEvent(scrollWheelEvent2Source: nil, units: .pixel, wheelCount: 2, wheel1: -60, wheel2: -40, wheel3: 0))
        let event = try #require(NSEvent(cgEvent: cgEvent))
        scene.scrollWheel(with: event)
        #expect(scene.visibleCenter.x > before.x)
        #expect(scene.visibleCenter.y < before.y)
    }
}
#endif
