/// A grid of cells stored row by row in one flat array.
public struct Board: Hashable, Sendable, Codable {

    public let width: Int

    public let height: Int

    public internal(set) var cells: [Cell]

    /// Whether mines have been placed yet. They are placed when the first cell is revealed.
    public private(set) var hasMines = false

    public init(width: Int, height: Int) {
        precondition(width > 0 && height > 0, "Board must have at least one cell")
        self.width = width
        self.height = height
        self.cells = Array(repeating: Cell(), count: width * height)
    }

    public subscript(coordinate: Coordinate) -> Cell {
        get { cells[index(of: coordinate)] }
    }
}

// MARK: - Geometry

public extension Board {

    var cellCount: Int { cells.count }

    func contains(_ coordinate: Coordinate) -> Bool {
        (0 ..< width).contains(coordinate.x) && (0 ..< height).contains(coordinate.y)
    }

    func index(of coordinate: Coordinate) -> Int {
        assert(contains(coordinate), "\(coordinate) is outside the board")
        return coordinate.y * width + coordinate.x
    }

    func coordinate(at index: Int) -> Coordinate {
        Coordinate(x: index % width, y: index / width)
    }

    /// Every coordinate, row by row.
    var coordinates: [Coordinate] {
        (0 ..< cellCount).map(coordinate(at:))
    }

    /// The up to 8 cells touching `coordinate`.
    func neighbors(of coordinate: Coordinate) -> [Coordinate] {
        var result = [Coordinate]()
        result.reserveCapacity(8)
        for dy in -1 ... 1 {
            for dx in -1 ... 1 where dx != 0 || dy != 0 {
                let neighbor = Coordinate(x: coordinate.x + dx, y: coordinate.y + dy)
                if contains(neighbor) {
                    result.append(neighbor)
                }
            }
        }
        return result
    }

    /// Coordinates of every mine.
    var mineCoordinates: [Coordinate] {
        cells.indices.lazy.filter { cells[$0].isMine }.map(coordinate(at:))
    }
}

// MARK: - Mine placement

extension Board {

    /// Randomly places `count` mines, keeping `safe` and, when possible, its neighbours free of mines.
    mutating func placeMines<R: RandomNumberGenerator>(
        count: Int,
        avoiding safe: Coordinate,
        using generator: inout R
    ) {
        precondition(!hasMines, "Mines already placed")
        let safeIndex = index(of: safe)
        var excluded = Set(neighbors(of: safe).map(index(of:)))
        excluded.insert(safeIndex)
        var candidates = cells.indices.filter { !excluded.contains($0) }
        if candidates.count < count {
            // Too dense for a 3×3 opening: only keep the clicked cell safe.
            candidates = cells.indices.filter { $0 != safeIndex }
        }
        precondition(count <= candidates.count, "Too many mines for board")
        // Partial Fisher–Yates shuffle: the first `count` candidates become mines.
        for i in 0 ..< count {
            let j = i + Int(generator.next(upperBound: UInt(candidates.count - i)))
            candidates.swapAt(i, j)
            cells[candidates[i]].isMine = true
        }
        hasMines = true
        computeAdjacency()
    }

    /// Places mines at exact positions.
    mutating func placeMines(at coordinates: some Sequence<Coordinate>) {
        precondition(!hasMines, "Mines already placed")
        for coordinate in coordinates {
            cells[index(of: coordinate)].isMine = true
        }
        hasMines = true
        computeAdjacency()
    }

    private mutating func computeAdjacency() {
        for index in cells.indices {
            let count = neighbors(of: coordinate(at: index)).count { self[$0].isMine }
            cells[index].adjacentMines = UInt8(count)
        }
    }
}
