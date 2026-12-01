import MinesweeperEngine
import SwiftUI

/// Mine counter, new-game button and timer above the board.
struct HeaderView: View {

    let controller: GameController

    let timerFormat: TimerFormat

    var body: some View {
        HStack {
            LEDCounter(text: mineCounterText(controller.game.minesRemaining))
                .accessibilityLabel("Mines left")
                .accessibilityValue("\(controller.game.minesRemaining)")
            Spacer(minLength: 12)
            StatusButton(state: controller.game.state, isPressing: controller.isPressing) {
                controller.newGame()
            }
            Spacer(minLength: 12)
            TimelineView(.animation(minimumInterval: 0.2, paused: !controller.clock.isRunning)) { _ in
                let elapsed = controller.clock.elapsed()
                LEDCounter(text: timerFormat.text(for: elapsed))
                    .accessibilityLabel("Time")
                    .accessibilityValue("\(Int(elapsed.components.seconds)) seconds")
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
    }
}
