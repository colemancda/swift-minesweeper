import Foundation

/// An unfinished game, saved so it can be picked up after the app quits.
public struct SavedGame: Hashable, Sendable, Codable {

    public var game: Game

    /// Play time so far, including any hint penalties.
    public var elapsed: Duration

    /// Whether the game replays an earlier layout, which keeps it out of the best times.
    public var isReplay: Bool

    public var hintsUsed: Int

    public init(game: Game, elapsed: Duration, isReplay: Bool = false, hintsUsed: Int = 0) {
        self.game = game
        self.elapsed = elapsed
        self.isReplay = isReplay
        self.hintsUsed = hintsUsed
    }
}

/// Reads, writes and removes a ``SavedGame`` as JSON at a file URL.
public struct SavedGameFile: Sendable {

    public let url: URL

    public init(url: URL) {
        self.url = url
    }

    /// The default location: `Application Support/Minesweeper/saved-game.json`.
    public static func standard() throws -> SavedGameFile {
        let support = try FileManager.default.url(
            for: .applicationSupportDirectory,
            in: .userDomainMask,
            appropriateFor: nil,
            create: true
        )
        return SavedGameFile(url: support.appending(path: "Minesweeper/saved-game.json"))
    }

    /// The saved game, or `nil` if there is none.
    public func load() throws -> SavedGame? {
        guard FileManager.default.fileExists(atPath: url.path) else { return nil }
        return try JSONDecoder().decode(SavedGame.self, from: Data(contentsOf: url))
    }

    public func save(_ savedGame: SavedGame) throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try JSONEncoder().encode(savedGame).write(to: url, options: .atomic)
    }

    /// Removes the saved game, if any.
    public func delete() throws {
        guard FileManager.default.fileExists(atPath: url.path) else { return }
        try FileManager.default.removeItem(at: url)
    }
}
