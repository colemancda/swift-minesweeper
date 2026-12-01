import CoreGraphics
import CoreText
import Foundation
import SpriteKit

/// Draws every ``Tile`` into one texture sheet, so all cells share a texture and SpriteKit can batch them.
///
/// Tiles are drawn at `pointSize × scale` pixels, so they stay sharp at the board's current size.
/// Make a new factory when the theme, cell size or display scale changes.
@MainActor
public final class TileTextureFactory {

    public let theme: Theme

    /// Tile edge length in points.
    public let pointSize: CGFloat

    /// Pixels per point.
    public let scale: CGFloat

    /// The whole sheet, for debugging and tests.
    public let sheet: CGImage

    private var textures: [Tile: SKTexture] = [:]

    /// Transparent pixels between tiles so linear filtering never samples a neighbour.
    private static let padding = 2

    private static let columns = 4

    public init(theme: Theme, pointSize: CGFloat, scale: CGFloat, icons: IconSource = .builtIn) {
        precondition(pointSize > 0 && scale > 0)
        self.theme = theme
        self.pointSize = pointSize
        self.scale = scale

        let tiles = Tile.allCases
        let tilePixels = Int((pointSize * scale).rounded(.up))
        let stride = tilePixels + 2 * Self.padding
        let rows = (tiles.count + Self.columns - 1) / Self.columns
        let width = Self.columns * stride
        let height = rows * stride

        guard let context = CGContext(
            data: nil,
            width: width,
            height: height,
            bitsPerComponent: 8,
            bytesPerRow: 0,
            space: CGColorSpace(name: CGColorSpace.sRGB)!,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else {
            fatalError("Unable to create tile sheet context \(width)×\(height)")
        }

        var painter = TilePainter(theme: theme, scale: scale, icons: icons)
        var rects = [Tile: CGRect]()
        for (index, tile) in tiles.enumerated() {
            let column = index % Self.columns
            let row = index / Self.columns
            // Core Graphics has its origin at the bottom left, like SKTexture's unit rects.
            let origin = CGPoint(
                x: column * stride + Self.padding,
                y: (rows - 1 - row) * stride + Self.padding
            )
            context.saveGState()
            context.translateBy(x: origin.x, y: origin.y)
            context.scaleBy(x: scale, y: scale)
            painter.draw(tile, in: CGRect(x: 0, y: 0, width: pointSize, height: pointSize), context: context)
            context.restoreGState()
            rects[tile] = CGRect(
                x: origin.x / CGFloat(width),
                y: origin.y / CGFloat(height),
                width: CGFloat(tilePixels) / CGFloat(width),
                height: CGFloat(tilePixels) / CGFloat(height)
            )
        }

        guard let sheet = context.makeImage() else {
            fatalError("Unable to create tile sheet image")
        }
        self.sheet = sheet
        let sheetTexture = SKTexture(cgImage: sheet)
        sheetTexture.filteringMode = .linear
        for (tile, rect) in rects {
            textures[tile] = SKTexture(rect: rect, in: sheetTexture)
        }
    }

    public func texture(for tile: Tile) -> SKTexture {
        guard let texture = textures[tile] else {
            preconditionFailure("No texture for \(tile)")
        }
        return texture
    }
}

private extension CGPoint {

    init(x: Int, y: Int) {
        self.init(x: CGFloat(x), y: CGFloat(y))
    }
}

// MARK: - Drawing

/// Draws single tiles with Core Graphics, in points.
@MainActor
private struct TilePainter {

    let theme: Theme

    let scale: CGFloat

    let icons: IconSource

    private var iconCache: [TileIcon: CGImage?] = [:]

    init(theme: Theme, scale: CGFloat, icons: IconSource) {
        self.theme = theme
        self.scale = scale
        self.icons = icons
    }

    mutating func draw(_ tile: Tile, in rect: CGRect, context: CGContext) {
        let iconRect = rect.insetBy(dx: rect.width * 0.2, dy: rect.height * 0.2)
        switch tile {
        case .hidden:
            drawHidden(in: rect, context: context)
        case .pressed:
            drawPressed(in: rect, context: context)
        case .flag:
            drawHidden(in: rect, context: context)
            drawIcon(.flag, in: iconRect, context: context)
        case .question:
            drawHidden(in: rect, context: context)
            drawIcon(.question, in: iconRect, context: context)
        case let .revealed(number):
            drawRevealed(in: rect, fill: theme.revealed, context: context)
            if number > 0 {
                drawText("\(number)", in: rect, size: rect.height * 0.62, color: theme.numberColor(Int(number)), context: context)
            }
        case .mine:
            drawRevealed(in: rect, fill: theme.revealed, context: context)
            drawIcon(.mine, in: iconRect, context: context)
        case .detonated:
            drawRevealed(in: rect, fill: theme.detonatedBackground, context: context)
            drawIcon(.mine, in: iconRect, context: context)
        case .wrongFlag:
            drawRevealed(in: rect, fill: theme.revealed, context: context)
            context.setAlpha(0.55)
            drawIcon(.flag, in: iconRect, context: context)
            context.setAlpha(1)
            drawCross(in: rect.insetBy(dx: rect.width * 0.22, dy: rect.height * 0.22), context: context)
        }
    }

    // MARK: Backgrounds

    private var pixel: CGFloat { 1 / scale }

    private func roundedPath(_ rect: CGRect, radius: CGFloat) -> CGPath {
        CGPath(roundedRect: rect, cornerWidth: radius, cornerHeight: radius, transform: nil)
    }

    /// A raised tile: highlight on the top-left bevel, shadow on the bottom-right, gradient face.
    private func drawHidden(in rect: CGRect, context: CGContext) {
        let size = rect.width
        let base = rect.insetBy(dx: max(pixel, size * 0.03), dy: max(pixel, size * 0.03))
        let radius = size * 0.14
        let bevel = max(pixel, (size * 0.07 * scale).rounded() / scale)

        context.saveGState()
        context.addPath(roundedPath(base, radius: radius))
        context.clip()
        context.setFillColor(theme.hiddenShadow.cgColor)
        context.fill(base)
        // Top-left triangle carries the highlight.
        context.setFillColor(theme.hiddenHighlight.cgColor)
        context.beginPath()
        context.move(to: CGPoint(x: base.minX, y: base.minY))
        context.addLine(to: CGPoint(x: base.minX, y: base.maxY))
        context.addLine(to: CGPoint(x: base.maxX, y: base.maxY))
        context.closePath()
        context.fillPath()
        context.restoreGState()

        let face = base.insetBy(dx: bevel, dy: bevel)
        context.saveGState()
        context.addPath(roundedPath(face, radius: max(0, radius - bevel * 0.5)))
        context.clip()
        let gradient = CGGradient(
            colorsSpace: CGColorSpace(name: CGColorSpace.sRGB),
            colors: [theme.hiddenTop.cgColor, theme.hiddenBottom.cgColor] as CFArray,
            locations: [0, 1]
        )!
        context.drawLinearGradient(
            gradient,
            start: CGPoint(x: face.midX, y: face.maxY),
            end: CGPoint(x: face.midX, y: face.minY),
            options: []
        )
        context.restoreGState()
    }

    private func drawPressed(in rect: CGRect, context: CGContext) {
        let size = rect.width
        let base = rect.insetBy(dx: max(pixel, size * 0.03), dy: max(pixel, size * 0.03))
        context.addPath(roundedPath(base, radius: size * 0.14))
        context.setFillColor(theme.pressed.cgColor)
        context.fillPath()
    }

    private func drawRevealed(in rect: CGRect, fill: ThemeColor, context: CGContext) {
        context.setFillColor(theme.revealedBorder.cgColor)
        context.fill(rect)
        let border = max(pixel, (rect.width * 0.03 * scale).rounded() / scale)
        context.setFillColor(fill.cgColor)
        context.fill(rect.insetBy(dx: border / 2, dy: border / 2))
    }

    // MARK: Icons

    private mutating func drawIcon(_ icon: TileIcon, in rect: CGRect, context: CGContext) {
        let pixelSize = CGSize(width: (rect.width * scale).rounded(), height: (rect.height * scale).rounded())
        let image: CGImage?
        if let cached = iconCache[icon] {
            image = cached
        } else {
            image = icons.image(icon, pixelSize)
            iconCache[icon] = image
        }
        if let image {
            drawTemplate(image, in: rect, color: tint(for: icon), context: context)
            return
        }
        switch icon {
        case .flag: drawFlag(in: rect, context: context)
        case .mine: drawMine(in: rect, context: context)
        case .question: drawText("?", in: rect, size: rect.height * 0.95, color: theme.question, context: context)
        }
    }

    private func tint(for icon: TileIcon) -> ThemeColor {
        switch icon {
        case .flag: theme.flag
        case .mine: theme.mine
        case .question: theme.question
        }
    }

    /// Draws only the image's alpha, filled with `color`.
    private func drawTemplate(_ image: CGImage, in rect: CGRect, color: ThemeColor, context: CGContext) {
        context.saveGState()
        context.beginTransparencyLayer(in: rect, auxiliaryInfo: nil)
        context.draw(image, in: rect)
        context.setBlendMode(.sourceIn)
        context.setFillColor(color.cgColor)
        context.fill(rect)
        context.endTransparencyLayer()
        context.restoreGState()
    }

    private func drawFlag(in rect: CGRect, context: CGContext) {
        let w = rect.width
        let h = rect.height
        let poleX = rect.minX + w * 0.58
        let poleWidth = max(pixel, w * 0.09)

        // Base
        context.setFillColor(theme.flagPole.cgColor)
        let foot = CGRect(x: rect.minX + w * 0.2, y: rect.minY, width: w * 0.76, height: h * 0.11)
        context.addPath(roundedPath(foot, radius: foot.height * 0.4))
        context.fillPath()
        let step = CGRect(x: rect.minX + w * 0.38, y: foot.maxY, width: w * 0.4, height: h * 0.09)
        context.addPath(roundedPath(step, radius: step.height * 0.4))
        context.fillPath()
        // Pole
        context.fill(CGRect(x: poleX - poleWidth / 2, y: step.maxY, width: poleWidth, height: rect.maxY - step.maxY))
        // Pennant pointing left
        context.setFillColor(theme.flag.cgColor)
        context.beginPath()
        context.move(to: CGPoint(x: poleX + poleWidth / 2, y: rect.maxY))
        context.addLine(to: CGPoint(x: poleX + poleWidth / 2, y: rect.maxY - h * 0.5))
        context.addLine(to: CGPoint(x: rect.minX + w * 0.04, y: rect.maxY - h * 0.25))
        context.closePath()
        context.fillPath()
    }

    private func drawMine(in rect: CGRect, context: CGContext) {
        let center = CGPoint(x: rect.midX, y: rect.midY)
        let radius = rect.width * 0.32
        let spike = rect.width * 0.48

        context.saveGState()
        context.setStrokeColor(theme.mine.cgColor)
        context.setLineWidth(max(pixel, rect.width * 0.09))
        context.setLineCap(.round)
        for step in 0 ..< 8 {
            let angle = CGFloat(step) * .pi / 4
            let length = step.isMultiple(of: 2) ? spike : spike * 0.86
            context.move(to: CGPoint(x: center.x - cos(angle) * length, y: center.y - sin(angle) * length))
            context.addLine(to: CGPoint(x: center.x + cos(angle) * length, y: center.y + sin(angle) * length))
        }
        context.strokePath()
        context.restoreGState()

        context.setFillColor(theme.mine.cgColor)
        context.fillEllipse(in: CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2))

        let glint = radius * 0.32
        context.setFillColor(theme.mineHighlight.cgColor)
        context.fillEllipse(in: CGRect(
            x: center.x - radius * 0.42 - glint / 2,
            y: center.y + radius * 0.42 - glint / 2,
            width: glint,
            height: glint
        ))
    }

    private func drawCross(in rect: CGRect, context: CGContext) {
        context.saveGState()
        context.setStrokeColor(theme.wrongMark.cgColor)
        context.setLineWidth(max(pixel, rect.width * 0.14))
        context.setLineCap(.round)
        context.move(to: CGPoint(x: rect.minX, y: rect.minY))
        context.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        context.move(to: CGPoint(x: rect.minX, y: rect.maxY))
        context.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
        context.strokePath()
        context.restoreGState()
    }

    // MARK: Text

    /// Draws bold text centred on its glyph bounds, so digits sit in the middle of the tile.
    private func drawText(_ text: String, in rect: CGRect, size: CGFloat, color: ThemeColor, context: CGContext) {
        guard let font = CTFontCreateUIFontForLanguage(.emphasizedSystem, size, nil) else { return }
        let attributes: [NSAttributedString.Key: Any] = [
            NSAttributedString.Key(kCTFontAttributeName as String): font,
            NSAttributedString.Key(kCTForegroundColorAttributeName as String): color.cgColor,
        ]
        let line = CTLineCreateWithAttributedString(NSAttributedString(string: text, attributes: attributes))
        let bounds = CTLineGetBoundsWithOptions(line, .useGlyphPathBounds)
        context.saveGState()
        context.textMatrix = .identity
        context.textPosition = CGPoint(x: rect.midX - bounds.midX, y: rect.midY - bounds.midY)
        CTLineDraw(line, context)
        context.restoreGState()
    }
}
