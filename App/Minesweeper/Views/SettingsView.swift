import MinesweeperEngine
import SwiftUI

/// App settings: a Settings window on macOS, a sheet on iOS.
struct SettingsView: View {

    @AppStorage(SettingsKey.questionMarks) private var questionMarks = true

    @AppStorage(SettingsKey.timerFormat) private var timerFormat = TimerFormat.seconds

    @AppStorage(SettingsKey.appearance) private var appearance = AppearanceSetting.system

    @AppStorage(SettingsKey.autoPause) private var autoPause = true

    @AppStorage(SettingsKey.haptics) private var haptics = true

    @AppStorage(SettingsKey.sound) private var sound = true

    @AppStorage(SettingsKey.noGuess) private var noGuess = false

    @AppStorage(SettingsKey.iCloudStatistics) private var iCloudStatistics = true

    @AppStorage(SettingsKey.gameCenter) private var gameCenter = true

    var body: some View {
        Form {
            Section {
                Toggle("No-guess boards", isOn: $noGuess)
            } header: {
                Text("Boards")
            } footer: {
                Text("Every board can be solved by logic from the first click. Takes effect from the next game.")
            }
            Section("Gameplay") {
                Toggle("Question marks", isOn: $questionMarks)
                Toggle("Pause when inactive", isOn: $autoPause)
                Toggle("Sound effects", isOn: $sound)
                #if os(iOS)
                Toggle("Haptics", isOn: $haptics)
                #endif
            }
            Section {
                Toggle("Sync statistics with iCloud", isOn: $iCloudStatistics)
                Toggle("Post times to Game Center", isOn: $gameCenter)
            } header: {
                Text("Online")
            } footer: {
                Text("Times from replayed boards or games with hints are not posted.")
            }
            Section("Display") {
                Picker("Timer", selection: $timerFormat) {
                    ForEach(TimerFormat.allCases, id: \.self) { format in
                        Text(format.title).tag(format)
                    }
                }
                Picker("Appearance", selection: $appearance) {
                    ForEach(AppearanceSetting.allCases) { setting in
                        Text(setting.title).tag(setting)
                    }
                }
            }
        }
        .formStyle(.grouped)
        .navigationTitle("Settings")
        #if os(macOS)
        .frame(width: 380)
        .fixedSize(horizontal: false, vertical: true)
        #endif
    }
}

#Preview {
    SettingsView()
}
