import SwiftUI

@main
struct MinesweeperApp: App {

    @AppStorage(SettingsKey.appearance) private var appearance = AppearanceSetting.system

    var body: some Scene {
        WindowGroup {
            GameView()
                .preferredColorScheme(appearance.colorScheme)
        }
        #if os(macOS)
        .windowResizability(.contentMinSize)
        #endif
        .commands {
            GameCommands()
        }

        #if os(macOS)
        Settings {
            SettingsView()
                .preferredColorScheme(appearance.colorScheme)
        }
        #endif
    }
}
