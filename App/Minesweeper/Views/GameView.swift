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

    @AppStorage(SettingsKey.sound) private var sound = true

    @AppStorage(SettingsKey.noGuess) private var noGuess = false

    @AppStorage(SettingsKey.iCloudStatistics) private var iCloudStatistics = true

    @AppStorage(SettingsKey.gameCenter) private var gameCenter = true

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
                    highlight: controller.lastResult,
                    isSynced: controller.syncsStatistics,
                    showLeaderboards: gameCenter && controller.gameCenter.isAuthenticated
                        ? { controller.gameCenter.showLeaderboards(for: $0) }
                        : nil
                ) {
                    controller.resetStatistics(for: $0)
                }
            }
            .focusedSceneValue(\.gameController, controller)
            .onAppear {
                controller.scene.icons = .assetCatalog()
                #if os(iOS)
                // Turn wide boards on their side in portrait, and keep cells big enough to tap.
                if UIDevice.current.userInterfaceIdiom == .phone {
                    controller.scene.allowsTransposition = true
                }
                controller.scene.minimumCellSize = 22
                #endif
            }
            .onChange(of: sound, initial: true) {
                controller.sounds.isEnabled = sound
            }
            .onChange(of: noGuess, initial: true) {
                controller.noGuessEnabled = noGuess
            }
            .onChange(of: iCloudStatistics, initial: true) {
                controller.syncsStatistics = iCloudStatistics
            }
            .onChange(of: gameCenter, initial: true) {
                controller.submitsScores = gameCenter
                if gameCenter { controller.gameCenter.authenticate() }
            }
            #if os(macOS)
            .onReceive(NotificationCenter.default.publisher(for: NSApplication.willTerminateNotification)) { _ in
                controller.saveSession()
            }
            #endif
            .onChange(of: controller.lastResult) {
                announceResult()
            }
            .onChange(of: colorScheme, initial: true) {
                controller.scene.theme = colorScheme == .dark ? .dark : .light
            }
            .onChange(of: reduceMotion, initial: true) {
                controller.scene.animatesEffects = !reduceMotion
            }
            .onChange(of: questionMarks, initial: true) {
                controller.questionMarksEnabled = questionMarks
            }
            .onChange(of: scenePhase) {
                if scenePhase != .active {
                    autoPauseIfNeeded()
                    controller.saveSession()
                }
            }
            #if os(macOS)
            .onChange(of: controlActiveState) {
                if controlActiveState == .inactive {
                    autoPauseIfNeeded()
                    controller.saveSession()
                }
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
                KeyboardControls(controller: controller)
                SpriteView(scene: controller.scene, options: [.ignoresSiblingOrder])
                    .accessibilityElement()
                    .accessibilityLabel("Board")
                    .accessibilityValue(controller.cursorDescription ?? String(localized: "Swipe up or down to move between cells"))
                    .accessibilityHint("Double-tap to reveal. Use the actions to flag or move up and down.")
                    .accessibilityAdjustableAction { direction in
                        controller.stepCursor(forward: direction == .increment)
                    }
                    .accessibilityAction { controller.activateCursor(.primary) }
                    .accessibilityAction(named: "Flag") { controller.activateCursor(.secondary) }
                    .accessibilityAction(named: "Chord") { controller.activateCursor(.chord) }
                    .accessibilityAction(named: "Move Up") { controller.moveCursor(columns: 0, rows: -1) }
                    .accessibilityAction(named: "Move Down") { controller.moveCursor(columns: 0, rows: 1) }
                    .accessibilityAction(named: "Move Left") { controller.moveCursor(columns: -1, rows: 0) }
                    .accessibilityAction(named: "Move Right") { controller.moveCursor(columns: 1, rows: 0) }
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
                controller.showHint()
            } label: {
                Label("Hint", systemImage: "lightbulb")
            }
            .disabled(!controller.canShowHint)
            .help("Show a safe cell (adds \(Int(GameController.hintPenalty.components.seconds)) seconds)")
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

    // MARK: - VoiceOver

    private func announceResult() {
        guard let result = controller.lastResult else { return }
        var message = result.won
            ? String(localized: "You win! Time \(result.duration.resultText).")
            : String(localized: "Game over. You hit a mine.")
        if let rank = result.bestTimeRank {
            message += " " + (rank == 0 ? String(localized: "New best time!") : String(localized: "Best time number \(rank + 1)."))
        }
        AccessibilityNotification.Announcement(message).post()
    }
}

#Preview {
    GameView()
}
