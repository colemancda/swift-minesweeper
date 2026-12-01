import CoreGraphics
import Foundation
#if canImport(UIKit)
import UIKit
#elseif canImport(AppKit)
import AppKit
#endif

/// Artwork that can replace the built-in drawing for some tiles.
public enum TileIcon: String, CaseIterable, Sendable {

    case flag = "TileFlag"

    case mine = "TileMine"

    case question = "TileQuestion"
}

/// Supplies icon artwork rasterised at an exact pixel size.
///
/// Icons are drawn as templates: only their alpha is used, tinted with the theme's colour.
/// When the source returns `nil`, the tile falls back to drawing the icon in code.
@MainActor
public struct IconSource {

    let image: (TileIcon, CGSize) -> CGImage?

    public init(_ image: @escaping (TileIcon, CGSize) -> CGImage?) {
        self.image = image
    }

    /// Always uses the icons drawn in code.
    public static let builtIn = IconSource { _, _ in nil }

    /// Loads vector images (PDF or SVG with "Preserve Vector Data") from an asset catalog.
    /// The asset names are the ``TileIcon`` raw values.
    public static func assetCatalog(in bundle: Bundle = .main) -> IconSource {
        IconSource { icon, pixelSize in
            #if canImport(UIKit)
            guard let image = UIImage(named: icon.rawValue, in: bundle, with: nil) else { return nil }
            let format = UIGraphicsImageRendererFormat()
            format.scale = 1
            let renderer = UIGraphicsImageRenderer(size: pixelSize, format: format)
            return renderer.image { _ in
                image.draw(in: CGRect(origin: .zero, size: pixelSize))
            }.cgImage
            #elseif canImport(AppKit)
            guard let image = bundle.image(forResource: icon.rawValue) else { return nil }
            var rect = CGRect(origin: .zero, size: pixelSize)
            return image.cgImage(forProposedRect: &rect, context: nil, hints: nil)
            #else
            return nil
            #endif
        }
    }
}
