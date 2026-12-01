import Foundation
import MinesweeperEngine
import os

/// Shares statistics between the player's devices through the iCloud key-value store.
///
/// Each device writes only its own results, under its own key, so two devices playing at once never
/// overwrite each other. The app shows them combined with ``Statistics/combining(_:)``.
///
/// Without the iCloud key-value entitlement the store still works, but only on this device.
@MainActor
final class CloudStatistics {

    static let keyPrefix = "statistics."

    /// Called on the main actor when another device's statistics change.
    var onChange: (() -> Void)?

    /// This device's key in the store.
    let deviceKey: String

    private let store: NSUbiquitousKeyValueStore

    private let logger = Logger(subsystem: "com.colemancda.Minesweeper", category: "iCloud")

    nonisolated(unsafe) private var observer: NSObjectProtocol?

    init(store: NSUbiquitousKeyValueStore = .default, defaults: UserDefaults = .standard) {
        self.store = store
        // A random identifier kept only on this device, so each device has its own entry.
        let identifierKey = "cloudStatisticsDeviceID"
        let identifier = defaults.string(forKey: identifierKey) ?? {
            let new = UUID().uuidString
            defaults.set(new, forKey: identifierKey)
            return new
        }()
        deviceKey = Self.keyPrefix + identifier
        observer = NotificationCenter.default.addObserver(
            forName: NSUbiquitousKeyValueStore.didChangeExternallyNotification,
            object: store,
            queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.onChange?() }
        }
        store.synchronize()
    }

    deinit {
        if let observer {
            NotificationCenter.default.removeObserver(observer)
        }
    }

    /// Whether the player is signed in to iCloud. When not, results stay on this device.
    var isSignedIn: Bool {
        FileManager.default.ubiquityIdentityToken != nil
    }

    /// The statistics of every other device that has shared them.
    func otherDevices() -> [Statistics] {
        deviceKeys.filter { $0 != deviceKey }.compactMap(statistics(forKey:))
    }

    /// Shares this device's statistics.
    func publish(_ statistics: Statistics) {
        guard let data = encode(statistics) else { return }
        store.set(data, forKey: deviceKey)
    }

    /// Clears one difficulty in every other device's shared statistics, so a reset applies everywhere.
    /// This device's own entry is cleared by publishing its reset statistics.
    func resetOtherDevices(_ difficulty: Difficulty) {
        for key in deviceKeys where key != deviceKey {
            guard var statistics = statistics(forKey: key) else { continue }
            statistics.reset(difficulty)
            if let data = encode(statistics) {
                store.set(data, forKey: key)
            }
        }
    }

    // MARK: - Private

    private var deviceKeys: [String] {
        store.dictionaryRepresentation.keys.filter { $0.hasPrefix(Self.keyPrefix) }
    }

    private func statistics(forKey key: String) -> Statistics? {
        guard let data = store.data(forKey: key) else { return nil }
        do {
            return try JSONDecoder().decode(Statistics.self, from: data)
        } catch {
            logger.error("Ignoring unreadable statistics for \(key, privacy: .public): \(error.localizedDescription, privacy: .public)")
            return nil
        }
    }

    private func encode(_ statistics: Statistics) -> Data? {
        do {
            return try JSONEncoder().encode(statistics)
        } catch {
            logger.error("Could not encode statistics: \(error.localizedDescription, privacy: .public)")
            return nil
        }
    }
}
