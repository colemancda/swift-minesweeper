import CoreGraphics
import MinesweeperEngine
import SpriteKit

/// Explosions, camera shake and confetti. Only played while ``BoardScene/animatesEffects`` is on.
extension BoardScene {

    static let explosionName = "explosion"

    static let confettiName = "confetti"

    func playEffects(for events: [GameEvent]) {
        for event in events {
            switch event {
            case let .exploded(coordinate):
                explode(at: coordinate)
            case .gameOver(won: true, _, _):
                throwConfetti()
            default:
                break
            }
        }
    }

    // MARK: - Explosion

    private func explode(at coordinate: Coordinate) {
        let emitter = SKEmitterNode()
        emitter.name = Self.explosionName
        emitter.particleTexture = Self.dotTexture
        emitter.position = position(of: coordinate)
        emitter.zPosition = 20
        emitter.numParticlesToEmit = 70
        emitter.particleBirthRate = 2000
        emitter.particleLifetime = 0.55
        emitter.particleLifetimeRange = 0.25
        emitter.emissionAngleRange = .pi * 2
        emitter.particleSpeed = cellSize * 7
        emitter.particleSpeedRange = cellSize * 4
        emitter.particleAlphaSpeed = -1.6
        emitter.particleScale = max(0.2, cellSize / 80)
        emitter.particleScaleRange = emitter.particleScale * 0.6
        emitter.particleScaleSpeed = -emitter.particleScale
        emitter.particleColorBlendFactor = 1
        emitter.particleColorSequence = SKKeyframeSequence(
            keyframeValues: [SKColor.white, SKColor.yellow, SKColor.orange, SKColor.red.withAlphaComponent(0.6)],
            times: [0, 0.15, 0.45, 1]
        )
        addChild(emitter)
        emitter.run(.sequence([.wait(forDuration: 1.2), .removeFromParent()]))
        shakeCamera()
    }

    private func shakeCamera() {
        guard let camera, camera.action(forKey: "shake") == nil else { return }
        let amount = max(3, cellSize * 0.18)
        let offsets: [CGVector] = [
            CGVector(dx: amount, dy: -amount * 0.6),
            CGVector(dx: -amount * 1.6, dy: amount),
            CGVector(dx: amount * 1.2, dy: amount * 0.4),
            CGVector(dx: -amount * 0.6, dy: -amount * 0.8),
        ]
        var steps = offsets.map { SKAction.move(by: $0, duration: 0.04) }
        // Return exactly to where the camera started.
        let total = offsets.reduce(CGVector.zero) { CGVector(dx: $0.dx + $1.dx, dy: $0.dy + $1.dy) }
        steps.append(.move(by: CGVector(dx: -total.dx, dy: -total.dy), duration: 0.06))
        camera.run(.sequence(steps), withKey: "shake")
    }

    // MARK: - Confetti

    private func throwConfetti() {
        let visibleTop = (camera?.position.y ?? 0) + size.height / 2
        let emitter = SKEmitterNode()
        emitter.name = Self.confettiName
        emitter.particleTexture = Self.confettiTexture
        emitter.position = CGPoint(x: camera?.position.x ?? 0, y: visibleTop + 10)
        emitter.particlePositionRange = CGVector(dx: size.width, dy: 0)
        emitter.zPosition = 20
        emitter.particleBirthRate = 160
        emitter.numParticlesToEmit = 220
        emitter.particleLifetime = 3.2
        emitter.emissionAngle = -.pi / 2
        emitter.emissionAngleRange = .pi / 5
        emitter.particleSpeed = 220
        emitter.particleSpeedRange = 120
        emitter.yAcceleration = -180
        emitter.particleRotationRange = .pi * 2
        emitter.particleRotationSpeed = 4
        emitter.particleScale = 0.9
        emitter.particleScaleRange = 0.5
        emitter.particleColorBlendFactor = 1
        emitter.particleColorSequence = nil
        emitter.particleColorRedRange = 1
        emitter.particleColorGreenRange = 1
        emitter.particleColorBlueRange = 1
        emitter.particleColor = SKColor(red: 0.5, green: 0.5, blue: 0.5, alpha: 1)
        emitter.particleAlphaSpeed = -0.25
        addChild(emitter)
        emitter.run(.sequence([.wait(forDuration: 5), .removeFromParent()]))
    }

    // MARK: - Particle textures

    private static let dotTexture = SKTexture(cgImage: particleImage(size: CGSize(width: 16, height: 16)) { context, rect in
        context.fillEllipse(in: rect)
    })

    private static let confettiTexture = SKTexture(cgImage: particleImage(size: CGSize(width: 10, height: 16)) { context, rect in
        context.fill(rect)
    })

    /// A white shape on a transparent background, tinted per particle by the emitter.
    private static func particleImage(size: CGSize, draw: (CGContext, CGRect) -> Void) -> CGImage {
        let context = CGContext(
            data: nil, width: Int(size.width), height: Int(size.height), bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpace(name: CGColorSpace.sRGB)!,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        )!
        context.setFillColor(CGColor(gray: 1, alpha: 1))
        draw(context, CGRect(origin: .zero, size: size))
        return context.makeImage()!
    }
}
