import MinesweeperEngine
import SwiftUI

/// Shown at the bottom of the board when a game ends: the result, any new best time, and what to do next.
struct GameOverPanel: View {

    let result: GameResult

    let playAgain: () -> Void

    let tryAgain: () -> Void

    let showStatistics: () -> Void

    let dismiss: () -> Void

    var body: some View {
        VStack(spacing: 12) {
            HStack(alignment: .firstTextBaseline) {
                Label {
                    Text(result.won ? "You Win!" : "Game Over")
                } icon: {
                    Image(systemName: result.won ? "trophy.fill" : "xmark.circle.fill")
                        .symbolRenderingMode(.hierarchical)
                        .foregroundStyle(result.won ? Color.yellow : Color.red)
                }
                .font(.title2.bold())
                Spacer()
                Button(action: dismiss) {
                    Image(systemName: "xmark")
                        .font(.body.weight(.semibold))
                        .foregroundStyle(.secondary)
                        .padding(6)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Show Board")
                .help("Show Board")
            }

            HStack {
                Text(result.won ? "Time" : "Played for")
                    .foregroundStyle(.secondary)
                Text(result.duration.resultText)
                    .monospacedDigit()
                    .fontWeight(.semibold)
                Spacer()
            }

            if result.hintsUsed > 0 {
                Text(result.hintsUsed == 1 ? "1 hint used" : "\(result.hintsUsed) hints used")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }

            if let rank = result.bestTimeRank {
                Label(rank == 0 ? "New best time!" : "Best time #\(rank + 1)", systemImage: "star.fill")
                    .font(.headline)
                    .foregroundStyle(.orange)
                    .frame(maxWidth: .infinity, alignment: .leading)
            } else if result.won, result.isReplay {
                Text("Replayed boards don't count towards best times.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }

            HStack {
                Button("Statistics", action: showStatistics)
                Spacer()
                if !result.won {
                    Button("Try Again", action: tryAgain)
                        .help("Replay this board")
                }
                Button("Play Again", action: playAgain)
                    .buttonStyle(.borderedProminent)
                    .keyboardShortcut(.defaultAction)
            }
        }
        .padding()
        .frame(maxWidth: 380)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .shadow(color: .black.opacity(0.2), radius: 16, y: 6)
        .padding()
        .accessibilityElement(children: .contain)
    }
}

#Preview {
    VStack {
        GameOverPanel(
            result: GameResult(difficulty: .beginner, won: true, duration: .milliseconds(42_300), date: .now, bestTimeRank: 0, isReplay: false, hintsUsed: 1),
            playAgain: {}, tryAgain: {}, showStatistics: {}, dismiss: {}
        )
        GameOverPanel(
            result: GameResult(difficulty: .expert, won: false, duration: .seconds(135), date: .now, bestTimeRank: nil, isReplay: false, hintsUsed: 0),
            playAgain: {}, tryAgain: {}, showStatistics: {}, dismiss: {}
        )
    }
}
