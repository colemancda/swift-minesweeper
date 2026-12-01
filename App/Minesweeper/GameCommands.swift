import MinesweeperEngine
import SwiftUI

extension FocusedValues {

    /// The controller of the focused game window, for menu commands.
    @Entry var gameController: GameController?
}

/// The Game menu and its keyboard shortcuts. On iPad they appear in the keyboard shortcut overlay.
struct GameCommands: Commands {

    @FocusedValue(\.gameController) private var controller

    var body: some Commands {
        CommandGroup(replacing: .newItem) {
            Button("New Game") { controller?.newGame() }
                .keyboardShortcut("n")
                .disabled(controller == nil)
        }
        CommandGroup(before: .toolbar) {
            Button("Zoom In") { controller?.zoomIn() }
                .keyboardShortcut("+")
                .disabled(controller == nil)
            Button("Zoom Out") { controller?.zoomOut() }
                .keyboardShortcut("-")
                .disabled(controller == nil)
            Button("Fit Board") { controller?.resetZoom() }
                .keyboardShortcut("0")
                .disabled(controller == nil)
            Divider()
        }
        CommandMenu("Game") {
            Button("Restart This Board") { controller?.restart() }
                .keyboardShortcut("r")
                .disabled(controller?.game.board.hasMines != true)
            Divider()
            ForEach(Array(Difficulty.presets.enumerated()), id: \.offset) { index, preset in
                Toggle(isOn: Binding(
                    get: { controller?.difficulty == preset },
                    set: { _ in controller?.newGame(preset) }
                )) {
                    Text(preset.title)
                }
                .keyboardShortcut(KeyEquivalent(Character("\(index + 1)")))
                .disabled(controller == nil)
            }
            Button("Custom…") { controller?.isShowingCustomGame = true }
                .keyboardShortcut("4")
                .disabled(controller == nil)
            Divider()
            Button(controller?.isPaused == true ? "Resume" : "Pause") { controller?.togglePause() }
                .keyboardShortcut("p")
                .disabled(controller.map { !$0.canPause && !$0.isPaused } ?? true)
            Button("Hint") { controller?.showHint() }
                .keyboardShortcut("h", modifiers: [.command, .shift])
                .disabled(controller?.canShowHint != true)
            Button("Statistics") { controller?.isShowingStatistics = true }
                .keyboardShortcut("s", modifiers: [.command, .shift])
                .disabled(controller == nil)
        }
    }
}
