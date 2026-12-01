import MinesweeperEngine
import MinesweeperSpriteKit
import SpriteKit
import SwiftUI

/// The playable board with a simple status bar. The full header, menus and toolbar come in the next milestone.
struct ContentView: View {

    @Environment(\.colorScheme) private var colorScheme

    @State private var controller = GameController()

    var body: some View {
        VStack(spacing: 0) {
            statusBar
                .padding()
            SpriteView(scene: controller.scene, options: [.ignoresSiblingOrder])
                .ignoresSafeArea(edges: .bottom)
        }
        .background(Color(cgColor: theme.background.cgColor))
        .frame(minWidth: 360, minHeight: 420)
        .onAppear {
            controller.scene.icons = .assetCatalog()
            controller.scene.theme = theme
        }
        .onChange(of: colorScheme) {
            controller.scene.theme = theme
        }
    }

    private var statusBar: some View {
        HStack(spacing: 16) {
            Picker("Difficulty", selection: difficulty) {
                ForEach(Difficulty.presets, id: \.self) { preset in
                    Text(preset.title).tag(preset)
                }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .fixedSize()

            Label("\(controller.game.minesRemaining)", systemImage: "flag.fill")
                .monospacedDigit()
                .accessibilityLabel("\(controller.game.minesRemaining) mines left")

            Button {
                controller.newGame()
            } label: {
                Image(systemName: statusSymbol)
                    .font(.title2)
                    .frame(width: 32, height: 32)
            }
            .buttonStyle(.borderless)
            .help("New Game")
            .accessibilityLabel("New Game")
        }
    }

    private var difficulty: Binding<Difficulty> {
        Binding(
            get: { controller.difficulty },
            set: { controller.newGame($0) }
        )
    }

    private var statusSymbol: String {
        switch controller.game.state {
        case .won: "trophy.fill"
        case .lost: "xmark.octagon.fill"
        case .ready, .playing: controller.isPressing ? "face.dashed" : "face.smiling"
        }
    }

    private var theme: Theme {
        colorScheme == .dark ? .dark : .light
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
