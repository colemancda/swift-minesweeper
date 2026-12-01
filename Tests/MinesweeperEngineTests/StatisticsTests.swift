import Foundation
import Testing
@testable import MinesweeperEngine

@Suite struct StatisticsTests {

    @Test func streaksAndWinRate() {
        var stats = DifficultyStatistics()
        #expect(stats.winRate == 0)
        stats.record(won: true, duration: .seconds(30))
        stats.record(won: true, duration: .seconds(40))
        stats.record(won: false, duration: .seconds(5))
        stats.record(won: true, duration: .seconds(50))
        #expect(stats.played == 4)
        #expect(stats.won == 3)
        #expect(stats.winRate == 0.75)
        #expect(stats.currentStreak == 1)
        #expect(stats.bestStreak == 2)
    }

    @Test func bestTimesAreSortedAndRanked() {
        var stats = DifficultyStatistics()
        #expect(stats.record(won: true, duration: .seconds(50)) == 0)
        #expect(stats.record(won: true, duration: .seconds(30)) == 0)
        #expect(stats.record(won: true, duration: .seconds(40)) == 1)
        #expect(stats.record(won: false, duration: .seconds(1)) == nil)
        #expect(stats.bestTimes.map(\.duration) == [.seconds(30), .seconds(40), .seconds(50)])
    }

    @Test func tiesRankAfterEarlierTimes() {
        var stats = DifficultyStatistics()
        let first = Date(timeIntervalSince1970: 0)
        let second = Date(timeIntervalSince1970: 100)
        stats.record(won: true, duration: .seconds(20), date: first)
        #expect(stats.record(won: true, duration: .seconds(20), date: second) == 1)
        #expect(stats.bestTimes.map(\.date) == [first, second])
    }

    @Test func bestTimesKeepTopTen() {
        var stats = DifficultyStatistics()
        for second in 1 ... 10 {
            stats.record(won: true, duration: .seconds(second * 10))
        }
        #expect(stats.record(won: true, duration: .seconds(200)) == nil, "slower than all ten")
        #expect(stats.record(won: true, duration: .seconds(5)) == 0)
        #expect(stats.bestTimes.count == DifficultyStatistics.maxBestTimes)
        #expect(stats.bestTimes.first?.duration == .seconds(5))
        #expect(stats.bestTimes.last?.duration == .seconds(90))
    }

    @Test func replayedWinsCountButStayOutOfBestTimes() {
        var stats = DifficultyStatistics()
        stats.record(won: true, duration: .seconds(50))
        #expect(stats.record(won: true, duration: .seconds(10), countsForBestTimes: false) == nil)
        #expect(stats.played == 2)
        #expect(stats.won == 2)
        #expect(stats.currentStreak == 2)
        #expect(stats.bestTimes.map(\.duration) == [.seconds(50)])
    }

    @Test func statisticsAreKeptPerDifficulty() {
        var stats = Statistics()
        stats.record(.beginner, won: true, duration: .seconds(10))
        stats.record(.expert, won: false, duration: .seconds(10))
        #expect(stats[.beginner].won == 1)
        #expect(stats[.expert].played == 1)
        #expect(stats[.intermediate].played == 0)
        stats.reset(.beginner)
        #expect(stats[.beginner].played == 0)
        stats.resetAll()
        #expect(stats.byDifficulty.isEmpty)
    }

    @Test func codableRoundTrip() throws {
        var stats = Statistics()
        stats.record(.beginner, won: true, duration: .milliseconds(12_345), date: Date(timeIntervalSince1970: 1_000))
        stats.record(.expert, won: false, duration: .seconds(3))
        let custom = try Difficulty.custom(width: 20, height: 20, mines: 60)
        stats.record(custom, won: true, duration: .seconds(99))
        let data = try JSONEncoder().encode(stats)
        #expect(try JSONDecoder().decode(Statistics.self, from: data) == stats)
    }
}
