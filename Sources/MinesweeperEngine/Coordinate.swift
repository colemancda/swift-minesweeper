/// A cell position on the board. `x` is the column, `y` is the row, both zero-based.
public struct Coordinate: Hashable, Sendable, Codable {

    public var x: Int

    public var y: Int

    public init(x: Int, y: Int) {
        self.x = x
        self.y = y
    }
}

extension Coordinate: CustomStringConvertible {

    public var description: String { "(\(x), \(y))" }
}
