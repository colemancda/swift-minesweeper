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

    static let delayedTextureKey = "delayedTexture"

    /// Shows `tile` using a texture from `factory`, optionally after a delay.
    ///
    /// ``tile`` changes at once, so the scene's state is always current; only the picture waits.
    func show(_ tile: Tile, using factory: TileTextureFactory, after delay: TimeInterval = 0) {
        self.tile = tile
        removeAction(forKey: Self.delayedTextureKey)
        let texture = factory.texture(for: tile)
        guard delay > 0 else {
            self.texture = texture
            return
        }
        run(.sequence([.wait(forDuration: delay), .setTexture(texture)]), withKey: Self.delayedTextureKey)
    }

    /// Whether a delayed texture change is still waiting to be shown.
    var hasPendingTexture: Bool {
        action(forKey: Self.delayedTextureKey) != nil
    }
}
