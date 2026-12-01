import GameKit
import MinesweeperEngine
import Observation
import os

/// Signs in to Game Center and posts winning times to a leaderboard for each preset difficulty.
///
/// Needs the Game Center capability and these leaderboards in App Store Connect, each with a
/// "Elapsed Time – To the Hundredth of a Second" format, sorted low to high:
/// `com.colemancda.Minesweeper.beginner`, `.intermediate` and `.expert`.
/// Until then sign-in fails quietly and nothing is posted.
@MainActor
@Observable
final class GameCenter {

    /// Whether the local player is signed in.
    private(set) var isAuthenticated = false

    @ObservationIgnored
    private let logger = Logger(subsystem: "com.colemancda.Minesweeper", category: "GameCenter")

    @ObservationIgnored
    private var hasStarted = false

    /// The leaderboard for a difficulty. Custom sizes have none.
    static func leaderboardID(for difficulty: Difficulty) -> String? {
        switch difficulty {
        case .beginner: "com.colemancda.Minesweeper.beginner"
        case .intermediate: "com.colemancda.Minesweeper.intermediate"
        case .expert: "com.colemancda.Minesweeper.expert"
        default: nil
        }
    }

    /// A time as a leaderboard score, in hundredths of a second.
    static func score(for duration: Duration) -> Int {
        let (seconds, attoseconds) = duration.components
        return Int(seconds) * 100 + Int(attoseconds / 10_000_000_000_000_000)
    }

    /// Starts signing in. Game Center shows its own sign-in screen or welcome banner when needed.
    func authenticate() {
        guard !hasStarted else { return }
        hasStarted = true
        GKLocalPlayer.local.authenticateHandler = { [weak self] viewController, error in
            MainActor.assumeIsolated {
                guard let self else { return }
                if let viewController {
                    Self.present(viewController)
                }
                if let error {
                    self.logger.notice("Game Center unavailable: \(error.localizedDescription, privacy: .public)")
                }
                self.isAuthenticated = GKLocalPlayer.local.isAuthenticated
                GKAccessPoint.shared.isActive = false
            }
        }
    }

    /// Posts a winning time if the difficulty has a leaderboard and the player is signed in.
    func submit(_ duration: Duration, for difficulty: Difficulty) {
        guard isAuthenticated, let leaderboardID = Self.leaderboardID(for: difficulty) else { return }
        let score = Self.score(for: duration)
        let logger = logger
        Task {
            do {
                try await GKLeaderboard.submitScore(
                    score,
                    context: 0,
                    player: GKLocalPlayer.local,
                    leaderboardIDs: [leaderboardID]
                )
            } catch {
                logger.error("Could not post score: \(error.localizedDescription, privacy: .public)")
            }
        }
    }

    /// Opens Game Center's leaderboard for a difficulty, or the list of leaderboards.
    func showLeaderboards(for difficulty: Difficulty?) {
        guard isAuthenticated else { return }
        if let difficulty, let leaderboardID = Self.leaderboardID(for: difficulty) {
            GKAccessPoint.shared.trigger(leaderboardID: leaderboardID, playerScope: .global, timeScope: .allTime) {}
        } else {
            GKAccessPoint.shared.trigger(state: .leaderboards) {}
        }
    }

    // MARK: - Presenting sign-in

    #if os(iOS)
    private static func present(_ viewController: UIViewController) {
        let scene = UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .first { $0.activationState == .foregroundActive }
        var top = scene?.keyWindow?.rootViewController
        while let presented = top?.presentedViewController {
            top = presented
        }
        top?.present(viewController, animated: true)
    }
    #elseif os(macOS)
    private static func present(_ viewController: NSViewController) {
        guard let window = NSApplication.shared.keyWindow ?? NSApplication.shared.windows.first else { return }
        window.contentViewController?.presentAsSheet(viewController)
    }
    #endif
}
