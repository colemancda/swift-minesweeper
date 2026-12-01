// Draws the app icon masters with Core Graphics. Original artwork, no third-party assets.
//
// Usage: swift Design/AppIcon/AppIconGenerator.swift <output folder>
// Writes ios-1024.png (full bleed; iOS applies its own mask) and mac-1024.png (rounded shape with
// margin and shadow, as macOS icons are drawn). Scale the Mac master down for the smaller sizes.

import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

let size = 1024
let output = URL(fileURLWithPath: CommandLine.arguments.dropFirst().first ?? ".")

func color(_ hex: UInt32, _ alpha: CGFloat = 1) -> CGColor {
    CGColor(
        srgbRed: CGFloat((hex >> 16) & 0xFF) / 255,
        green: CGFloat((hex >> 8) & 0xFF) / 255,
        blue: CGFloat(hex & 0xFF) / 255,
        alpha: alpha
    )
}

/// - Parameter opaque: Draw without an alpha channel, as the App Store requires for iOS icons.
func makeContext(opaque: Bool = false) -> CGContext {
    CGContext(
        data: nil, width: size, height: size, bitsPerComponent: 8, bytesPerRow: 0,
        space: CGColorSpace(name: CGColorSpace.sRGB)!,
        bitmapInfo: (opaque ? CGImageAlphaInfo.noneSkipLast : CGImageAlphaInfo.premultipliedLast).rawValue
    )!
}

func gradient(_ colors: [CGColor]) -> CGGradient {
    CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB), colors: colors as CFArray, locations: nil)!
}

/// The background: deep blue with a faint grid of cells.
func drawBackground(in rect: CGRect, context: CGContext) {
    context.drawLinearGradient(
        gradient([color(0x2F6BEA), color(0x1B2F7A)]),
        start: CGPoint(x: rect.minX, y: rect.maxY),
        end: CGPoint(x: rect.maxX, y: rect.minY),
        options: []
    )
    context.setStrokeColor(color(0xFFFFFF, 0.07))
    context.setLineWidth(rect.width * 0.006)
    let step = rect.width / 6
    for index in 1 ..< 6 {
        let offset = CGFloat(index) * step
        context.move(to: CGPoint(x: rect.minX + offset, y: rect.minY))
        context.addLine(to: CGPoint(x: rect.minX + offset, y: rect.maxY))
        context.move(to: CGPoint(x: rect.minX, y: rect.minY + offset))
        context.addLine(to: CGPoint(x: rect.maxX, y: rect.minY + offset))
    }
    context.strokePath()
}

/// A raised tile, like the hidden cells on the board.
func drawTile(in rect: CGRect, context: CGContext) {
    let radius = rect.width * 0.16
    let bevel = rect.width * 0.045
    context.saveGState()
    context.setShadow(offset: CGSize(width: 0, height: -rect.width * 0.03), blur: rect.width * 0.08, color: color(0x000000, 0.35))
    context.addPath(CGPath(roundedRect: rect, cornerWidth: radius, cornerHeight: radius, transform: nil))
    context.setFillColor(color(0x8E9BB0))
    context.fillPath()
    context.restoreGState()

    context.saveGState()
    context.addPath(CGPath(roundedRect: rect, cornerWidth: radius, cornerHeight: radius, transform: nil))
    context.clip()
    context.setFillColor(color(0xFFFFFF, 0.8))
    context.beginPath()
    context.move(to: CGPoint(x: rect.minX, y: rect.minY))
    context.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
    context.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
    context.closePath()
    context.fillPath()
    context.restoreGState()

    let face = rect.insetBy(dx: bevel, dy: bevel)
    context.saveGState()
    context.addPath(CGPath(roundedRect: face, cornerWidth: radius - bevel / 2, cornerHeight: radius - bevel / 2, transform: nil))
    context.clip()
    context.drawLinearGradient(
        gradient([color(0xE4EAF3), color(0xC3CDDB)]),
        start: CGPoint(x: face.midX, y: face.maxY),
        end: CGPoint(x: face.midX, y: face.minY),
        options: []
    )
    context.restoreGState()
}

/// The mine: a dark ball with eight spikes and a glint.
func drawMine(center: CGPoint, radius: CGFloat, context: CGContext) {
    context.saveGState()
    context.setStrokeColor(color(0x111827))
    context.setLineWidth(radius * 0.3)
    context.setLineCap(.round)
    for step in 0 ..< 8 {
        let angle = CGFloat(step) * .pi / 4
        let length = radius * (step.isMultiple(of: 2) ? 1.55 : 1.35)
        context.move(to: CGPoint(x: center.x - cos(angle) * length, y: center.y - sin(angle) * length))
        context.addLine(to: CGPoint(x: center.x + cos(angle) * length, y: center.y + sin(angle) * length))
    }
    context.strokePath()

    let ball = CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2)
    context.addEllipse(in: ball)
    context.clip()
    context.drawRadialGradient(
        gradient([color(0x4B5563), color(0x111827)]),
        startCenter: CGPoint(x: center.x - radius * 0.35, y: center.y + radius * 0.35), startRadius: 0,
        endCenter: center, endRadius: radius,
        options: [.drawsAfterEndLocation]
    )
    context.restoreGState()

    let glint = radius * 0.28
    context.setFillColor(color(0xFFFFFF, 0.85))
    context.fillEllipse(in: CGRect(x: center.x - radius * 0.45 - glint / 2, y: center.y + radius * 0.4 - glint / 2, width: glint, height: glint))
}

/// A small red flag in the tile's corner.
func drawFlag(in rect: CGRect, context: CGContext) {
    let pole = CGRect(x: rect.midX - rect.width * 0.04, y: rect.minY, width: rect.width * 0.08, height: rect.height)
    context.setFillColor(color(0x1F2937))
    context.fill(pole)
    context.fill(CGRect(x: rect.minX + rect.width * 0.15, y: rect.minY, width: rect.width * 0.7, height: rect.height * 0.1))
    context.setFillColor(color(0xF43F5E))
    context.beginPath()
    context.move(to: CGPoint(x: pole.maxX, y: rect.maxY))
    context.addLine(to: CGPoint(x: pole.maxX, y: rect.maxY - rect.height * 0.5))
    context.addLine(to: CGPoint(x: rect.maxX + rect.width * 0.25, y: rect.maxY - rect.height * 0.25))
    context.closePath()
    context.fillPath()
}

func drawArtwork(in rect: CGRect, context: CGContext) {
    drawBackground(in: rect, context: context)
    let tile = rect.insetBy(dx: rect.width * 0.19, dy: rect.width * 0.19)
    drawTile(in: tile, context: context)
    drawMine(center: CGPoint(x: tile.midX, y: tile.midY - tile.height * 0.03), radius: tile.width * 0.2, context: context)
    let flag = CGRect(x: tile.maxX - tile.width * 0.36, y: tile.maxY - tile.height * 0.32, width: tile.width * 0.16, height: tile.height * 0.22)
    drawFlag(in: flag, context: context)
}

func write(_ context: CGContext, name: String) throws {
    let url = output.appending(path: name)
    let destination = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil)!
    CGImageDestinationAddImage(destination, context.makeImage()!, nil)
    guard CGImageDestinationFinalize(destination) else { throw CocoaError(.fileWriteUnknown) }
    print("Wrote \(url.path)")
}

try FileManager.default.createDirectory(at: output, withIntermediateDirectories: true)

// iOS: full bleed, opaque, with no alpha channel.
let ios = makeContext(opaque: true)
drawArtwork(in: CGRect(x: 0, y: 0, width: size, height: size), context: ios)
try write(ios, name: "ios-1024.png")

// macOS: the artwork in a rounded rectangle on the standard 824-point grid, with a soft shadow.
let mac = makeContext()
let shape = CGRect(x: 100, y: 100, width: 824, height: 824)
let shapePath = CGPath(roundedRect: shape, cornerWidth: 185, cornerHeight: 185, transform: nil)
mac.saveGState()
mac.setShadow(offset: CGSize(width: 0, height: -10), blur: 28, color: color(0x000000, 0.35))
mac.addPath(shapePath)
mac.setFillColor(color(0x1B2F7A))
mac.fillPath()
mac.restoreGState()
mac.saveGState()
mac.addPath(shapePath)
mac.clip()
drawArtwork(in: shape, context: mac)
mac.restoreGState()
try write(mac, name: "mac-1024.png")
