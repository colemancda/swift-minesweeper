import MinesweeperEngine
import SpriteKit

/// The sprite for one board cell.
@MainActor
public final class CellNode: SKSpriteNode {

    public let coordinate: Coordinate

    public private(set) var tile: Tile

    init(coordinate: Coordinate, tile: Tile) {
        self.coordinate = coordinate
        self.tile = tile
        super.init(texture: nil, color: .clear, size: .zero)
        name = "cell(\(coordinate.x),\(coordinate.y))"
    }

    @available(*, unavailable)
    required init?(coder aDecoder: NSCoder) {
        fatalError("init(coder:) is not supported")
    }

    /// Shows `tile` using a texture from `factory`.
    func show(_ tile: Tile, using factory: TileTextureFactory) {
        self.tile = tile
        texture = factory.texture(for: tile)
    }
}
