import MinesweeperEngine
import SwiftUI

/// `@AppStorage` keys and defaults for the app's settings.
enum SettingsKey {

    static let questionMarks = "questionMarks"

    static let timerFormat = "timerFormat"

    static let appearance = "appearance"

    static let autoPause = "autoPause"

    static let haptics = "haptics"

    static let customWidth = "customWidth"

    static let customHeight = "customHeight"

    static let customMines = "customMines"
}

/// Light, dark, or following the system.
enum AppearanceSetting: String, CaseIterable, Identifiable {

    case system

    case light

    case dark

    var id: Self { self }

    /// The colour scheme to force, or `nil` to follow the system.
    var colorScheme: ColorScheme? {
        switch self {
        case .system: nil
        case .light: .light
        case .dark: .dark
        }
    }

    var title: LocalizedStringKey {
        switch self {
        case .system: "System"
        case .light: "Light"
        case .dark: "Dark"
        }
    }
}

extension TimerFormat {

    var title: LocalizedStringKey {
        switch self {
        case .seconds: "Seconds (000)"
        case .minutesSeconds: "Minutes (0:00)"
        }
    }
}

extension Difficulty {

    var title: LocalizedStringKey {
        switch self {
        case .beginner: "Beginner"
        case .intermediate: "Intermediate"
        case .expert: "Expert"
        default: "Custom"
        }
    }

    var summary: String {
        "\(width) × \(height), \(mines) mines"
    }
}
