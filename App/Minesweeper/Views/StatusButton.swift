import MinesweeperEngine
import SwiftUI

/// The new-game button. Its face shows how the game is going.
struct StatusButton: View {

    let state: GameState

    let isPressing: Bool

    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 24, weight: .semibold))
                .symbolRenderingMode(.hierarchical)
                .foregroundStyle(tint)
                .frame(width: 44, height: 44)
                .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                .contentTransition(.symbolEffect(.replace))
        }
        .buttonStyle(.plain)
        .help("New Game")
        .accessibilityLabel("New Game")
        .accessibilityValue(accessibilityState)
    }

    private var symbol: String {
        switch state {
        case .won: "trophy.fill"
        case .lost: "xmark.circle.fill"
        case .ready, .playing: isPressing ? "eyes" : "face.smiling"
        }
    }

    private var tint: Color {
        switch state {
        case .won: .yellow
        case .lost: .red
        case .ready, .playing: .primary
        }
    }

    private var accessibilityState: Text {
        switch state {
        case .won: Text("Won")
        case .lost: Text("Lost")
        case .ready: Text("Ready")
        case .playing: Text("Playing")
        }
    }
}
