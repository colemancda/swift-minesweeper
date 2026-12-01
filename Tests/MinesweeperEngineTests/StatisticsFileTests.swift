import Foundation
import Testing
@testable import MinesweeperEngine

@Suite struct StatisticsFileTests {

    private let file: StatisticsFile

    init() {
        let folder = FileManager.default.temporaryDirectory.appending(path: "StatisticsFileTests-\(UUID().uuidString)")
        file = StatisticsFile(url: folder.appending(path: "nested/statistics.json"))
    }

    @Test func missingFileLoadsEmpty() throws {
        #expect(try file.load() == Statistics())
    }

    @Test func saveThenLoadRoundTrips() throws {
        var stats = Statistics()
        stats.record(.beginner, won: true, duration: .milliseconds(31_415), date: .now)
        stats.record(.beginner, won: false, duration: .seconds(3))
        stats.record(try Difficulty.custom(width: 12, height: 10, mines: 20), won: true, duration: .seconds(77))
        try file.save(stats)
        #expect(try file.load() == stats, "dates keep sub-second precision")
    }

    @Test func savingReplacesEarlierContents() throws {
        var stats = Statistics()
        stats.record(.expert, won: false, duration: .seconds(1))
        try file.save(stats)
        stats.resetAll()
        try file.save(stats)
        #expect(try file.load().byDifficulty.isEmpty)
    }

    @Test func corruptFileThrows() throws {
        try FileManager.default.createDirectory(at: file.url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data("not json".utf8).write(to: file.url)
        #expect(throws: (any Error).self) { try file.load() }
    }
}
