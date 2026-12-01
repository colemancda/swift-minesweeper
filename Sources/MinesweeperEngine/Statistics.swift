import Foundation

/// A finished winning game's time.
public struct BestTime: Hashable, Sendable, Codable {

    public var duration: Duration

    public var date: Date

    public init(duration: Duration, date: Date) {
        self.duration = duration
        self.date = date
    }
}

/// Results for one difficulty.
public struct DifficultyStatistics: Hashable, Sendable, Codable {

    public static let maxBestTimes = 10

    public private(set) var played = 0

    public private(set) var won = 0

    /// Wins in a row up to now.
    public private(set) var currentStreak = 0

    public private(set) var bestStreak = 0

    /// Fastest wins, fastest first. At most ``maxBestTimes`` entries.
    public private(set) var bestTimes: [BestTime] = []

    /// When the last game finished, used to tell which device's current streak is the latest.
    /// `nil` in statistics saved before this was recorded.
    public private(set) var lastPlayed: Date?

    public init() {}

    /// Share of played games that were won, from 0 to 1.
    public var winRate: Double {
        played == 0 ? 0 : Double(won) / Double(played)
    }

    /// Records a finished game.
    ///
    /// - Parameter countsForBestTimes: Pass `false` for a replayed layout: it still counts as played and won,
    ///   but its time stays out of ``bestTimes``.
    /// - Returns: The zero-based rank of a win in ``bestTimes``, or `nil` if it did not make the list or was a loss.
    @discardableResult
    public mutating func record(
        won didWin: Bool,
        duration: Duration,
        date: Date = .now,
        countsForBestTimes: Bool = true
    ) -> Int? {
        played += 1
        lastPlayed = max(lastPlayed ?? date, date)
        guard didWin else {
            currentStreak = 0
            return nil
        }
        won += 1
        currentStreak += 1
        bestStreak = max(bestStreak, currentStreak)
        guard countsForBestTimes else { return nil }
        // Ties go after existing entries, so an earlier equal time keeps its rank.
        let rank = bestTimes.firstIndex { $0.duration > duration } ?? bestTimes.count
        guard rank < Self.maxBestTimes else { return nil }
        bestTimes.insert(BestTime(duration: duration, date: date), at: rank)
        if bestTimes.count > Self.maxBestTimes {
            bestTimes.removeLast()
        }
        return rank
    }
}

public extension DifficultyStatistics {

    /// Results from several devices as one: games added up, best times merged, the best of the best
    /// streaks, and the current streak of whichever device played last.
    static func combining(_ parts: [DifficultyStatistics]) -> DifficultyStatistics {
        var combined = DifficultyStatistics()
        for part in parts {
            combined.played += part.played
            combined.won += part.won
            combined.bestStreak = max(combined.bestStreak, part.bestStreak)
        }
        let latest = parts.max { ($0.lastPlayed ?? .distantPast) < ($1.lastPlayed ?? .distantPast) }
        combined.currentStreak = latest?.currentStreak ?? 0
        combined.lastPlayed = latest?.lastPlayed
        // Earlier dates first among equal times, so ranks match the order they were set in.
        combined.bestTimes = Array(
            parts.flatMap(\.bestTimes)
                .sorted { ($0.duration, $0.date) < ($1.duration, $1.date) }
                .prefix(maxBestTimes)
        )
        return combined
    }
}

/// Results for every difficulty played.
public struct Statistics: Hashable, Sendable, Codable {

    public private(set) var byDifficulty: [Difficulty: DifficultyStatistics] = [:]

    public init() {}

    public subscript(difficulty: Difficulty) -> DifficultyStatistics {
        byDifficulty[difficulty] ?? DifficultyStatistics()
    }

    /// Records a finished game. Returns its best-time rank, as ``DifficultyStatistics/record(won:duration:date:countsForBestTimes:)`` does.
    @discardableResult
    public mutating func record(
        _ difficulty: Difficulty,
        won: Bool,
        duration: Duration,
        date: Date = .now,
        countsForBestTimes: Bool = true
    ) -> Int? {
        byDifficulty[difficulty, default: DifficultyStatistics()]
            .record(won: won, duration: duration, date: date, countsForBestTimes: countsForBestTimes)
    }

    public mutating func reset(_ difficulty: Difficulty) {
        byDifficulty[difficulty] = nil
    }

    public mutating func resetAll() {
        byDifficulty.removeAll()
    }
}

public extension Statistics {

    /// Results from several devices as one. See ``DifficultyStatistics/combining(_:)``.
    static func combining(_ parts: [Statistics]) -> Statistics {
        var combined = Statistics()
        let difficulties = Set(parts.flatMap(\.byDifficulty.keys))
        for difficulty in difficulties {
            combined.byDifficulty[difficulty] = DifficultyStatistics.combining(
                parts.compactMap { $0.byDifficulty[difficulty] }
            )
        }
        return combined
    }
}
