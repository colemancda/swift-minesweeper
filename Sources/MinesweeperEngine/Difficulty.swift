/// Board dimensions and mine count.
public struct Difficulty: Hashable, Sendable {

    public let width: Int

    public let height: Int

    public let mines: Int

    private init(unchecked width: Int, height: Int, mines: Int) {
        self.width = width
        self.height = height
        self.mines = mines
    }

    /// Creates a custom difficulty, validating its size and mine count.
    public static func custom(width: Int, height: Int, mines: Int) throws(DifficultyError) -> Difficulty {
        guard widthRange.contains(width) else { throw .widthOutOfRange(width) }
        guard heightRange.contains(height) else { throw .heightOutOfRange(height) }
        guard minesRange(width: width, height: height).contains(mines) else { throw .minesOutOfRange(mines) }
        return Difficulty(unchecked: width, height: height, mines: mines)
    }
}

// MARK: - Presets

public extension Difficulty {

    static let beginner = Difficulty(unchecked: 9, height: 9, mines: 10)

    static let intermediate = Difficulty(unchecked: 16, height: 16, mines: 40)

    static let expert = Difficulty(unchecked: 30, height: 16, mines: 99)

    static let presets: [Difficulty] = [.beginner, .intermediate, .expert]

    /// Whether this difficulty is one of the built-in presets.
    var isPreset: Bool { Self.presets.contains(self) }
}

// MARK: - Limits

public extension Difficulty {

    static let widthRange = 8 ... 50

    static let heightRange = 8 ... 50

    /// Valid mine counts for a board, leaving room for a mine-free 3×3 first click.
    static func minesRange(width: Int, height: Int) -> ClosedRange<Int> {
        1 ... max(1, width * height - 9)
    }

    var cellCount: Int { width * height }

    var safeCellCount: Int { cellCount - mines }

    /// Fraction of cells that hold a mine.
    var density: Double { Double(mines) / Double(cellCount) }
}

// MARK: - Codable

extension Difficulty: Codable {

    private enum CodingKeys: String, CodingKey {
        case width, height, mines
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let width = try container.decode(Int.self, forKey: .width)
        let height = try container.decode(Int.self, forKey: .height)
        let mines = try container.decode(Int.self, forKey: .mines)
        self = try Difficulty.custom(width: width, height: height, mines: mines)
    }
}

// MARK: - Error

public enum DifficultyError: Error, Hashable, Sendable {
    case widthOutOfRange(Int)
    case heightOutOfRange(Int)
    case minesOutOfRange(Int)
}
