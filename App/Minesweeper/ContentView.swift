import MinesweeperEngine
import SwiftUI

/// Placeholder until the SpriteKit board and game controller land.
struct ContentView: View {

    @State private var difficulty = Difficulty.beginner

    var body: some View {
        VStack(spacing: 16) {
            Image(systemName: "flag.fill")
                .font(.largeTitle)
                .foregroundStyle(.red)
            Text("Minesweeper")
                .font(.title.bold())
            Picker("Difficulty", selection: $difficulty) {
                ForEach(Difficulty.presets, id: \.self) { preset in
                    Text(preset.title).tag(preset)
                }
            }
            .pickerStyle(.segmented)
            .fixedSize()
            Text("\(difficulty.width) × \(difficulty.height) · \(difficulty.mines) mines")
                .monospacedDigit()
                .foregroundStyle(.secondary)
        }
        .padding()
        .frame(minWidth: 320, minHeight: 240)
    }
}

private extension Difficulty {

    var title: LocalizedStringKey {
        switch self {
        case .beginner: "Beginner"
        case .intermediate: "Intermediate"
        case .expert: "Expert"
        default: "Custom"
        }
    }
}

#Preview {
    ContentView()
}
