import Foundation
import CoreGraphics
import Testing
@testable import MinesweeperSpriteKit

@MainActor
@Suite struct TileTextureFactoryTests {

    @Test(arguments: [(CGFloat(16), CGFloat(1)), (24, 2), (37, 3)])
    func everyTileHasATextureOfTheRightSize(pointSize: CGFloat, scale: CGFloat) {
        let factory = TileTextureFactory(theme: .light, pointSize: pointSize, scale: scale)
        let pixels = (pointSize * scale).rounded(.up)
        for tile in Tile.allCases {
            let texture = factory.texture(for: tile)
            let rect = texture.textureRect()
            #expect(abs(rect.width * CGFloat(factory.sheet.width) - pixels) < 0.5, "\(tile)")
            #expect(abs(rect.height * CGFloat(factory.sheet.height) - pixels) < 0.5, "\(tile)")
        }
    }

    @Test func texturesDoNotOverlap() {
        let factory = TileTextureFactory(theme: .dark, pointSize: 20, scale: 2)
        let rects = Tile.allCases.map { factory.texture(for: $0).textureRect() }
        for (i, a) in rects.enumerated() {
            for b in rects[(i + 1)...] {
                #expect(!a.intersects(b))
            }
        }
    }

    @Test func tilesAreNotBlank() throws {
        let factory = TileTextureFactory(theme: .light, pointSize: 24, scale: 2)
        for tile in Tile.allCases {
            let image = try #require(SnapshotRenderer.image(of: factory.texture(for: tile), in: factory.sheet))
            #expect(SnapshotRenderer.distinctColorCount(image) > 1, "\(tile) should have more than one colour")
        }
    }

    @Test func numbersLookDifferentFromEachOther() throws {
        let factory = TileTextureFactory(theme: .light, pointSize: 24, scale: 2)
        let images = try (0 ... 8).map { number in
            try #require(SnapshotRenderer.image(of: factory.texture(for: .revealed(UInt8(number))), in: factory.sheet))
        }
        let data = images.map(SnapshotRenderer.pixelData)
        #expect(Set(data).count == 9)
    }

    @Test func iconSourceReplacesBuiltInArtwork() throws {
        var requested = [TileIcon]()
        let square = IconSource { icon, size in
            requested.append(icon)
            return SnapshotRenderer.solidImage(size: size)
        }
        let builtIn = TileTextureFactory(theme: .light, pointSize: 24, scale: 2)
        let custom = TileTextureFactory(theme: .light, pointSize: 24, scale: 2, icons: square)
        #expect(Set(requested) == Set(TileIcon.allCases))
        let a = try #require(SnapshotRenderer.image(of: builtIn.texture(for: .mine), in: builtIn.sheet))
        let b = try #require(SnapshotRenderer.image(of: custom.texture(for: .mine), in: custom.sheet))
        #expect(SnapshotRenderer.pixelData(a) != SnapshotRenderer.pixelData(b))
    }
}

@MainActor
@Suite struct TileBackgroundTests {

    /// Marked tiles sit on the same raised background as plain hidden tiles, at every size.
    @Test(arguments: [CGFloat(16), 17, 18, 20, 24, 32, 48])
    func markedTilesKeepTheHiddenBackground(pointSize: CGFloat) throws {
        let factory = TileTextureFactory(theme: .light, pointSize: pointSize, scale: 3)
        let hidden = try #require(SnapshotRenderer.image(of: factory.texture(for: .hidden), in: factory.sheet))
        let hiddenCorner = SnapshotRenderer.pixel(hidden, x: 4, y: hidden.height - 5)
        for tile in [Tile.flag, .question] {
            let image = try #require(SnapshotRenderer.image(of: factory.texture(for: tile), in: factory.sheet))
            let corner = SnapshotRenderer.pixel(image, x: 4, y: image.height - 5)
            // Allow for anti-aliasing noise of a unit or two per channel.
            #expect(zip(corner, hiddenCorner).allSatisfy { abs(Int($0) - Int($1)) <= 2 }, "\(tile) at \(pointSize)pt: \(corner) vs \(hiddenCorner)")
        }
        if let path = ProcessInfo.processInfo.environment["MINESWEEPER_SNAPSHOT_DIR"] {
            try SnapshotRenderer.writePNG(factory.sheet, to: URL(fileURLWithPath: path).appending(path: "sheet-\(Int(pointSize))pt@3x.png"))
        }
    }
}
