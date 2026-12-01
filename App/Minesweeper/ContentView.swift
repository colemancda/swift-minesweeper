import MinesweeperEngine
import MinesweeperSpriteKit
import SpriteKit
import SwiftUI

/// Shows the SpriteKit board. Input and the game controller arrive in the next milestone.
struct ContentView: View {

    @Environment(\.colorScheme) private var colorScheme

    @State private var difficulty = Difficulty.beginner

    @State private var scene = BoardScene(game: ContentView.sampleGame(.beginner))

    var body: some View {
        VStack(spacing: 0) {
            Picker("Difficulty", selection: $difficulty) {
                ForEach(Difficulty.presets, id: \.self) { preset in
                    Text(preset.title).tag(preset)
                }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .fixedSize()
            .padding()
            SpriteView(scene: scene, options: [.ignoresSiblingOrder])
                .ignoresSafeArea(edges: .bottom)
        }
        .background(Color(cgColor: theme.background.cgColor))
        .frame(minWidth: 360, minHeight: 420)
        .onAppear {
            scene.icons = .assetCatalog()
            scene.theme = theme
        }
        .onChange(of: colorScheme) {
            scene.theme = theme
        }
        .onChange(of: difficulty) {
            scene.show(Self.sampleGame(difficulty))
        }
    }

    private var theme: Theme {
        colorScheme == .dark ? .dark : .light
    }

    /// A game with its centre cell revealed, so the board has something to show before input works.
    private static func sampleGame(_ difficulty: Difficulty) -> Game {
        var game = Game(difficulty: difficulty)
        _ = game.reveal(Coordinate(x: difficulty.width / 2, y: difficulty.height / 2))
        return game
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
