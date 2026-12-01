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

@Suite struct CombinedStatisticsTests {

    private let monday = Date(timeIntervalSince1970: 1_000_000)
    private let tuesday = Date(timeIntervalSince1970: 1_086_400)

    @Test func countsAddUpAndBestTimesMerge() {
        var phone = Statistics()
        phone.record(.beginner, won: true, duration: .seconds(30), date: monday)
        phone.record(.beginner, won: false, duration: .seconds(5), date: monday)
        var mac = Statistics()
        mac.record(.beginner, won: true, duration: .seconds(20), date: tuesday)
        mac.record(.expert, won: true, duration: .seconds(200), date: tuesday)

        let combined = Statistics.combining([phone, mac])
        #expect(combined[.beginner].played == 3)
        #expect(combined[.beginner].won == 2)
        #expect(combined[.beginner].bestTimes.map(\.duration) == [.seconds(20), .seconds(30)])
        #expect(combined[.expert].played == 1)
    }

    @Test func currentStreakComesFromTheLatestDevice() {
        var phone = DifficultyStatistics()
        for _ in 0 ..< 4 { phone.record(won: true, duration: .seconds(9), date: monday) }
        var mac = DifficultyStatistics()
        mac.record(won: false, duration: .seconds(9), date: tuesday)

        let combined = DifficultyStatistics.combining([phone, mac])
        #expect(combined.currentStreak == 0, "the Mac played last and lost")
        #expect(combined.bestStreak == 4)
        #expect(combined.lastPlayed == tuesday)
    }

    @Test func bestTimesStayCapped() {
        var a = DifficultyStatistics()
        var b = DifficultyStatistics()
        for second in 1 ... 10 {
            a.record(won: true, duration: .seconds(second * 2), date: monday)
            b.record(won: true, duration: .seconds(second * 2 + 1), date: tuesday)
        }
        let combined = DifficultyStatistics.combining([a, b])
        #expect(combined.bestTimes.count == DifficultyStatistics.maxBestTimes)
        #expect(combined.bestTimes.first?.duration == .seconds(2))
        #expect(combined.bestTimes.last?.duration == .seconds(11))
    }

    @Test func combiningOneIsItself() {
        var stats = Statistics()
        stats.record(.intermediate, won: true, duration: .seconds(77), date: monday)
        #expect(Statistics.combining([stats]) == stats)
        #expect(Statistics.combining([]) == Statistics())
    }

    @Test func olderFilesWithoutLastPlayedStillLoad() throws {
        let json = Data(#"{"played":2,"won":1,"currentStreak":1,"bestStreak":1,"bestTimes":[]}"#.utf8)
        let stats = try JSONDecoder().decode(DifficultyStatistics.self, from: json)
        #expect(stats.played == 2)
        #expect(stats.lastPlayed == nil)
    }
}
