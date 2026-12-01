import Foundation
import Testing
@testable import MinesweeperEngine

@Suite struct SavedGameTests {

    private let file = SavedGameFile(
        url: FileManager.default.temporaryDirectory.appending(path: "SavedGameTests-\(UUID().uuidString)/saved-game.json")
    )

    @Test func nothingSavedLoadsNil() throws {
        #expect(try file.load() == nil)
    }

    @Test func gameInProgressRoundTrips() throws {
        var game = Game(difficulty: .intermediate, seed: 3, noGuess: true)
        _ = game.reveal(Coordinate(x: 8, y: 8))
        _ = game.cycleMark(Coordinate(x: 0, y: 0))
        let saved = SavedGame(game: game, elapsed: .milliseconds(73_250), isReplay: true, hintsUsed: 2)
        try file.save(saved)
        let loaded = try #require(try file.load())
        #expect(loaded == saved)
        #expect(loaded.game.isNoGuess)
        #expect(loaded.game.board.mineCoordinates == game.board.mineCoordinates)
    }

    @Test func deleteRemovesTheSave() throws {
        try file.save(SavedGame(game: Game(difficulty: .beginner), elapsed: .zero))
        try file.delete()
        #expect(try file.load() == nil)
        try file.delete()
    }

    @Test func penaltyAddsWithoutRunning() {
        var clock = GameClock()
        clock.add(.seconds(10))
        #expect(!clock.isRunning)
        #expect(clock.elapsed() == .seconds(10))
        let start = ContinuousClock.now
        clock.start(at: start)
        clock.add(.seconds(5))
        #expect(clock.elapsed(at: start.advanced(by: .seconds(1))) == .seconds(16))
    }
}
