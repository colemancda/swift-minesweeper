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
