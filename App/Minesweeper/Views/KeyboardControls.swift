import SwiftUI

/// Invisible buttons that give the board its keyboard shortcuts, so they work without keyboard focus.
///
/// Arrow keys move the cursor, Space reveals, F or Shift-Space flags, Return chords, and H shows a hint.
/// On iPad they appear in the keyboard shortcut overlay.
struct KeyboardControls: View {

    let controller: GameController

    var body: some View {
        Group {
            Button("Move Up") { controller.moveCursor(columns: 0, rows: -1) }
                .keyboardShortcut(.upArrow, modifiers: [])
            Button("Move Down") { controller.moveCursor(columns: 0, rows: 1) }
                .keyboardShortcut(.downArrow, modifiers: [])
            Button("Move Left") { controller.moveCursor(columns: -1, rows: 0) }
                .keyboardShortcut(.leftArrow, modifiers: [])
            Button("Move Right") { controller.moveCursor(columns: 1, rows: 0) }
                .keyboardShortcut(.rightArrow, modifiers: [])
            Button("Reveal") { controller.activateCursor(.primary) }
                .keyboardShortcut(.space, modifiers: [])
            Button("Flag") { controller.activateCursor(.secondary) }
                .keyboardShortcut("f", modifiers: [])
            Button("Flag") { controller.activateCursor(.secondary) }
                .keyboardShortcut(.space, modifiers: .shift)
            Button("Chord") { controller.activateCursor(.chord) }
                .keyboardShortcut(.return, modifiers: [])
            Button("Hint") { controller.showHint() }
                .keyboardShortcut("h", modifiers: [])
        }
        // Return and Space belong to the game-over panel and pause screen while they are showing.
        .disabled(controller.game.isOver || controller.isPaused)
        .frame(width: 0, height: 0)
        .opacity(0)
        .accessibilityHidden(true)
    }
}
