import MinesweeperEngine
import MinesweeperSpriteKit
import SpriteKit
import SwiftUI

/// One game window: header, board, toolbar and sheets.
struct GameView: View {

    @State private var controller = GameController()

    @Environment(\.colorScheme) private var colorScheme

    @Environment(\.scenePhase) private var scenePhase

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    #if os(macOS)
    @Environment(\.controlActiveState) private var controlActiveState
    #endif

    @AppStorage(SettingsKey.questionMarks) private var questionMarks = true

    @AppStorage(SettingsKey.timerFormat) private var timerFormat = TimerFormat.seconds

    @AppStorage(SettingsKey.autoPause) private var autoPause = true

    @AppStorage(SettingsKey.haptics) private var haptics = true

    var body: some View {
        content
            .sheet(isPresented: $controller.isShowingCustomGame) {
                CustomGameSheet { controller.newGame($0) }
            }
            #if os(iOS)
            .sheet(isPresented: $controller.isShowingSettings) {
                NavigationStack {
                    SettingsView()
                        .toolbar {
                            ToolbarItem(placement: .confirmationAction) {
                                Button("Done") { controller.isShowingSettings = false }
                            }
                        }
                }
            }
            #endif
            .sheet(isPresented: $controller.isShowingStatistics) {
                StatisticsView(
                    statistics: controller.statistics,
                    current: controller.difficulty,
                    highlight: controller.lastResult
                ) {
                    controller.resetStatistics(for: $0)
                }
            }
            .focusedSceneValue(\.gameController, controller)
            .onAppear {
                controller.scene.icons = .assetCatalog()
            }
            .onChange(of: colorScheme, initial: true) {
                controller.scene.theme = colorScheme == .dark ? .dark : .light
            }
            .onChange(of: reduceMotion, initial: true) {
                controller.scene.animatesGameOver = !reduceMotion
            }
            .onChange(of: questionMarks, initial: true) {
                controller.questionMarksEnabled = questionMarks
            }
            .onChange(of: scenePhase) {
                if scenePhase != .active { autoPauseIfNeeded() }
            }
            #if os(macOS)
            .onChange(of: controlActiveState) {
                if controlActiveState == .inactive { autoPauseIfNeeded() }
            }
            #endif
            .sensoryFeedback(trigger: controller.game.flagCount) { _, _ in
                haptics ? .selection : nil
            }
            .sensoryFeedback(trigger: controller.game.state) { _, state in
                guard haptics else { return nil }
                switch state {
                case .won: return .success
                case .lost: return .error
                case .ready, .playing: return nil
                }
            }
    }

    // MARK: - Layout

    @ViewBuilder
    private var content: some View {
        #if os(iOS)
        NavigationStack {
            board
                .toolbar { toolbar }
                .navigationTitle(controller.difficulty.title)
                .navigationBarTitleDisplayMode(.inline)
        }
        #else
        board
            .toolbar { toolbar }
            .frame(
                minWidth: CGFloat(controller.difficulty.width) * 20 + 32,
                idealWidth: CGFloat(controller.difficulty.width) * 32 + 32,
                minHeight: CGFloat(controller.difficulty.height) * 20 + 100,
                idealHeight: CGFloat(controller.difficulty.height) * 32 + 100
            )
            .navigationTitle("Minesweeper")
            .navigationSubtitle(Text(controller.difficulty.title))
        #endif
    }

    private var board: some View {
        VStack(spacing: 0) {
            HeaderView(controller: controller, timerFormat: timerFormat)
            ZStack {
                SpriteView(scene: controller.scene, options: [.ignoresSiblingOrder])
                if controller.isPaused {
                    PauseOverlay(background: Color(cgColor: controller.scene.theme.background.cgColor)) {
                        controller.resume()
                    }
                }
                if let result = controller.lastResult, !controller.isGameOverPanelDismissed {
                    VStack {
                        Spacer()
                        GameOverPanel(
                            result: result,
                            playAgain: { controller.newGame() },
                            tryAgain: { controller.restart() },
                            showStatistics: { controller.isShowingStatistics = true },
                            dismiss: { controller.isGameOverPanelDismissed = true }
                        )
                    }
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                }
            }
            // Let the game-over tiles play before the panel slides in.
            .animation(
                reduceMotion ? nil : .spring(duration: 0.4).delay(controller.lastResult == nil ? 0 : 0.9),
                value: controller.lastResult
            )
            .animation(reduceMotion ? nil : .spring(duration: 0.3), value: controller.isGameOverPanelDismissed)
            .ignoresSafeArea(edges: .bottom)
        }
        .background(Color(cgColor: controller.scene.theme.background.cgColor))
    }

    // MARK: - Toolbar

    @ToolbarContentBuilder
    private var toolbar: some ToolbarContent {
        ToolbarItem(placement: .navigation) {
            Menu {
                Picker("Difficulty", selection: difficulty) {
                    ForEach(Difficulty.presets, id: \.self) { preset in
                        Text(preset.title).tag(preset)
                    }
                }
                .pickerStyle(.inline)
                Button("Custom…") { controller.isShowingCustomGame = true }
            } label: {
                Label("Difficulty", systemImage: "square.grid.3x3")
            }
            .help("Difficulty")
        }
        #if os(iOS)
        ToolbarItem(placement: .primaryAction) {
            Button {
                controller.inputMode = controller.inputMode == .reveal ? .flag : .reveal
            } label: {
                Label(
                    controller.inputMode == .flag ? "Flag Mode On" : "Flag Mode Off",
                    systemImage: controller.inputMode == .flag ? "flag.fill" : "flag"
                )
            }
            .tint(controller.inputMode == .flag ? .red : nil)
            .accessibilityHint("When on, tapping a hidden cell flags it")
        }
        #endif
        ToolbarItem(placement: .primaryAction) {
            Button {
                controller.togglePause()
            } label: {
                Label(controller.isPaused ? "Resume" : "Pause", systemImage: controller.isPaused ? "play.fill" : "pause.fill")
            }
            .disabled(!controller.canPause && !controller.isPaused)
            .help(controller.isPaused ? "Resume" : "Pause")
        }
        ToolbarItem(placement: .primaryAction) {
            Button {
                controller.isShowingStatistics = true
            } label: {
                Label("Statistics", systemImage: "chart.bar")
            }
            .help("Statistics")
        }
        #if os(iOS)
        ToolbarItem(placement: .primaryAction) {
            Button {
                controller.isShowingSettings = true
            } label: {
                Label("Settings", systemImage: "gearshape")
            }
        }
        #endif
    }

    private var difficulty: Binding<Difficulty> {
        Binding(
            get: { controller.difficulty },
            set: { controller.newGame($0) }
        )
    }

    private func autoPauseIfNeeded() {
        if autoPause { controller.pause() }
    }
}

#Preview {
    GameView()
}
