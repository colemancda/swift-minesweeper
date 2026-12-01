import CoreGraphics
import Foundation
import ImageIO
import MinesweeperEngine
import SpriteKit
import UniformTypeIdentifiers
@testable import MinesweeperSpriteKit

/// Renders tiles and boards to images without an `SKView`, using the factory's tile sheet.
@MainActor
enum SnapshotRenderer {

    /// Crops one texture out of the sheet it was cut from.
    static func image(of texture: SKTexture, in sheet: CGImage) -> CGImage? {
        let unit = texture.textureRect()
        let width = CGFloat(sheet.width)
        let height = CGFloat(sheet.height)
        // Unit rects start at the bottom left; image pixel rows start at the top.
        // Round rather than take the integral rect, which can grow by a pixel from floating-point error.
        let rect = CGRect(
            x: (unit.minX * width).rounded(),
            y: ((1 - unit.maxY) * height).rounded(),
            width: (unit.width * width).rounded(),
            height: (unit.height * height).rounded()
        )
        return sheet.cropping(to: rect)
    }

    /// Draws every cell of the scene's board at its current cell size.
    static func render(_ scene: BoardScene) -> CGImage? {
        let scale = scene.displayScale
        let factory = TileTextureFactory(theme: scene.theme, pointSize: scene.cellSize, scale: scale)
        let tile = Int((scene.cellSize * scale).rounded(.up))
        let inset = Int(scene.boardInset * scale)
        let game = scene.game
        let width = game.difficulty.width * tile + inset * 2
        let height = game.difficulty.height * tile + inset * 2
        guard let context = CGContext(
            data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpace(name: CGColorSpace.sRGB)!,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else { return nil }
        context.setFillColor(scene.theme.background.cgColor)
        context.fill(CGRect(x: 0, y: 0, width: width, height: height))
        for coordinate in game.board.coordinates {
            guard let shown = scene.tile(at: coordinate),
                  let image = image(of: factory.texture(for: shown), in: factory.sheet) else { continue }
            let rect = CGRect(
                x: inset + coordinate.x * tile,
                y: height - inset - (coordinate.y + 1) * tile,
                width: tile,
                height: tile
            )
            context.draw(image, in: rect)
        }
        return context.makeImage()
    }

    static func writePNG(_ image: CGImage, to url: URL) throws {
        guard let destination = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil) else {
            throw CocoaError(.fileWriteUnknown)
        }
        CGImageDestinationAddImage(destination, image, nil)
        guard CGImageDestinationFinalize(destination) else {
            throw CocoaError(.fileWriteUnknown)
        }
    }

    /// The image's pixels as RGBA bytes.
    static func pixelData(_ image: CGImage) -> Data {
        let width = image.width
        let height = image.height
        var data = Data(count: width * height * 4)
        data.withUnsafeMutableBytes { buffer in
            let context = CGContext(
                data: buffer.baseAddress, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4,
                space: CGColorSpace(name: CGColorSpace.sRGB)!,
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
            )
            context?.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
        }
        return data
    }

    /// One RGBA pixel, with `y` counted from the top.
    static func pixel(_ image: CGImage, x: Int, y: Int) -> [UInt8] {
        let data = pixelData(image)
        let offset = (y * image.width + x) * 4
        return Array(data[offset ..< offset + 4])
    }

    static func distinctColorCount(_ image: CGImage) -> Int {
        let data = pixelData(image)
        var colors = Set<UInt32>()
        for offset in stride(from: 0, to: data.count, by: 4) {
            colors.insert(data[offset ..< offset + 4].reduce(0) { $0 << 8 | UInt32($1) })
        }
        return colors.count
    }

    /// An opaque square, used as a stand-in icon.
    static func solidImage(size: CGSize) -> CGImage? {
        let context = CGContext(
            data: nil, width: Int(size.width), height: Int(size.height), bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpace(name: CGColorSpace.sRGB)!,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        )
        context?.setFillColor(CGColor(gray: 0, alpha: 1))
        context?.fill(CGRect(origin: .zero, size: size))
        return context?.makeImage()
    }
}

private extension CGRect {

    init(x: Int, y: Int, width: Int, height: Int) {
        self.init(x: CGFloat(x), y: CGFloat(y), width: CGFloat(width), height: CGFloat(height))
    }
}
