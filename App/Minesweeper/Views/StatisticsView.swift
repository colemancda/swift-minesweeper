import MinesweeperEngine
import SwiftUI

/// Results and best times for each difficulty played.
struct StatisticsView: View {

    let statistics: Statistics

    /// The game that just ended, whose best time is highlighted.
    let highlight: GameResult?

    /// Whether the numbers include the player's other devices.
    let isSynced: Bool

    /// Opens Game Center's leaderboard, when signed in.
    let showLeaderboards: ((Difficulty) -> Void)?

    let reset: (Difficulty) -> Void

    @State private var selection: Difficulty

    @State private var isConfirmingReset = false

    @Environment(\.dismiss) private var dismiss

    init(
        statistics: Statistics,
        current: Difficulty,
        highlight: GameResult?,
        isSynced: Bool = false,
        showLeaderboards: ((Difficulty) -> Void)? = nil,
        reset: @escaping (Difficulty) -> Void
    ) {
        self.statistics = statistics
        self.highlight = highlight
        self.isSynced = isSynced
        self.showLeaderboards = showLeaderboards
        self.reset = reset
        _selection = State(initialValue: highlight?.difficulty ?? current)
    }

    var body: some View {
        NavigationStack {
            Form {
                Picker("Difficulty", selection: $selection) {
                    ForEach(difficulties, id: \.self) { difficulty in
                        Text(difficulty.label).tag(difficulty)
                    }
                }

                Section {
                    LabeledContent("Played", value: stats.played, format: .number)
                    LabeledContent("Won", value: stats.won, format: .number)
                    LabeledContent("Win rate", value: stats.winRate, format: .percent.precision(.fractionLength(0)))
                    LabeledContent("Current streak", value: stats.currentStreak, format: .number)
                    LabeledContent("Best streak", value: stats.bestStreak, format: .number)
                } header: {
                    Text("Results")
                } footer: {
                    if isSynced {
                        Text("Includes games on your other devices signed in to iCloud.")
                    }
                }

                Section("Best Times") {
                    if stats.bestTimes.isEmpty {
                        Text("No wins yet.")
                            .foregroundStyle(.secondary)
                    } else {
                        ForEach(Array(stats.bestTimes.enumerated()), id: \.offset) { index, best in
                            bestTimeRow(rank: index + 1, best: best)
                        }
                    }
                }

                if let showLeaderboards, selection.isPreset {
                    Section {
                        Button {
                            showLeaderboards(selection)
                        } label: {
                            Label("Game Center Leaderboard", systemImage: "trophy")
                        }
                    }
                }

                Section {
                    Button("Reset \(selection.label) Statistics…", role: .destructive) {
                        isConfirmingReset = true
                    }
                    .disabled(stats.played == 0)
                }
            }
            .formStyle(.grouped)
            .navigationTitle("Statistics")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
            .confirmationDialog(
                "Reset \(selection.label) statistics?",
                isPresented: $isConfirmingReset,
                titleVisibility: .visible
            ) {
                Button("Reset", role: .destructive) { reset(selection) }
            } message: {
                Text(isSynced
                    ? "Games played, streaks and best times for this difficulty will be deleted on all your devices. This can't be undone."
                    : "Games played, streaks and best times for this difficulty will be deleted. This can't be undone.")
            }
        }
        #if os(macOS)
        .frame(minWidth: 400, minHeight: 520)
        #endif
    }

    private var stats: DifficultyStatistics {
        statistics[selection]
    }

    /// The presets, then any custom sizes that have been played, smallest first.
    private var difficulties: [Difficulty] {
        var custom = statistics.byDifficulty.keys.filter { !$0.isPreset }
        if !selection.isPreset, !custom.contains(selection) {
            custom.append(selection)
        }
        custom.sort { ($0.cellCount, $0.mines) < ($1.cellCount, $1.mines) }
        return Difficulty.presets + custom
    }

    private func bestTimeRow(rank: Int, best: BestTime) -> some View {
        let isNew = highlight?.difficulty == selection && highlight?.date == best.date
        return HStack {
            Text("\(rank).")
                .monospacedDigit()
                .foregroundStyle(.secondary)
                .frame(width: 28, alignment: .trailing)
            Text(best.duration.resultText)
                .monospacedDigit()
                .fontWeight(isNew ? .bold : .regular)
            if isNew {
                Image(systemName: "star.fill")
                    .foregroundStyle(.orange)
                    .accessibilityLabel("New")
            }
            Spacer()
            Text(best.date, format: .dateTime.day().month().year())
                .foregroundStyle(.secondary)
        }
        .listRowBackground(isNew ? Color.orange.opacity(0.15) : nil)
    }
}

#Preview {
    var statistics = Statistics()
    statistics.record(.beginner, won: true, duration: .milliseconds(31_200))
    statistics.record(.beginner, won: true, duration: .milliseconds(48_900))
    statistics.record(.beginner, won: false, duration: .seconds(9))
    return StatisticsView(statistics: statistics, current: .beginner, highlight: nil) { _ in }
}
