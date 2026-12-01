import Foundation

/// Reads and writes ``Statistics`` as JSON at a file URL.
public struct StatisticsFile: Sendable {

    public let url: URL

    public init(url: URL) {
        self.url = url
    }

    /// The default location: `Application Support/Minesweeper/statistics.json` (inside the app container when sandboxed).
    public static func standard() throws -> StatisticsFile {
        let support = try FileManager.default.url(
            for: .applicationSupportDirectory,
            in: .userDomainMask,
            appropriateFor: nil,
            create: true
        )
        return StatisticsFile(url: support.appending(path: "Minesweeper/statistics.json"))
    }

    /// Loads saved statistics. A missing file means nothing has been played yet.
    public func load() throws -> Statistics {
        guard FileManager.default.fileExists(atPath: url.path) else {
            return Statistics()
        }
        let data = try Data(contentsOf: url)
        return try JSONDecoder().decode(Statistics.self, from: data)
    }

    /// Saves statistics atomically, creating the folder if needed.
    public func save(_ statistics: Statistics) throws {
        try FileManager.default.createDirectory(
            at: url.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        let data = try encoder.encode(statistics)
        try data.write(to: url, options: .atomic)
    }
}
