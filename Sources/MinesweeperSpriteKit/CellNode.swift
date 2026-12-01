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
    /// - Parameter pop: Grows the cell back from slightly smaller when the texture changes.
    func show(_ tile: Tile, using factory: TileTextureFactory, after delay: TimeInterval = 0, pop: Bool = false) {
        self.tile = tile
        removeAction(forKey: Self.delayedTextureKey)
        setScale(1)
        let texture = factory.texture(for: tile)
        guard delay > 0 || pop else {
            self.texture = texture
            return
        }
        var steps: [SKAction] = []
        if delay > 0 {
            steps.append(.wait(forDuration: delay))
        }
        steps.append(.setTexture(texture))
        if pop {
            let grow = SKAction.scale(to: 1, duration: 0.14)
            grow.timingMode = .easeOut
            steps.append(.scale(to: 0.82, duration: 0))
            steps.append(grow)
        }
        run(.sequence(steps), withKey: Self.delayedTextureKey)
    }

    /// Whether a delayed texture change is still waiting to be shown.
    var hasPendingTexture: Bool {
        action(forKey: Self.delayedTextureKey) != nil
    }
}
