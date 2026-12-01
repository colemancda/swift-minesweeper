import CoreGraphics
import SpriteKit

/// An sRGB colour that is `Sendable` and can be stored in a theme.
public struct ThemeColor: Hashable, Sendable {

    public var red: CGFloat

    public var green: CGFloat

    public var blue: CGFloat

    public var alpha: CGFloat

    public init(red: CGFloat, green: CGFloat, blue: CGFloat, alpha: CGFloat = 1) {
        self.red = red
        self.green = green
        self.blue = blue
        self.alpha = alpha
    }

    /// Creates a colour from a `0xRRGGBB` value.
    public init(hex: UInt32, alpha: CGFloat = 1) {
        self.init(
            red: CGFloat((hex >> 16) & 0xFF) / 255,
            green: CGFloat((hex >> 8) & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255,
            alpha: alpha
        )
    }

    public var cgColor: CGColor {
        CGColor(srgbRed: red, green: green, blue: blue, alpha: alpha)
    }

    public var skColor: SKColor {
        SKColor(red: red, green: green, blue: blue, alpha: alpha)
    }

    public func withAlpha(_ alpha: CGFloat) -> ThemeColor {
        ThemeColor(red: red, green: green, blue: blue, alpha: alpha)
    }
}

/// Colours used to draw the board.
public struct Theme: Hashable, Sendable {

    public var background: ThemeColor

    /// Gradient for hidden tiles, top to bottom.
    public var hiddenTop: ThemeColor

    public var hiddenBottom: ThemeColor

    /// Bevel highlight along the top-left edge of hidden tiles.
    public var hiddenHighlight: ThemeColor

    /// Bevel shadow along the bottom-right edge of hidden tiles.
    public var hiddenShadow: ThemeColor

    public var pressed: ThemeColor

    public var revealed: ThemeColor

    /// Thin grid line drawn around revealed tiles.
    public var revealedBorder: ThemeColor

    /// Colours for the numbers 1 to 8.
    public var numbers: [ThemeColor]

    public var flag: ThemeColor

    public var flagPole: ThemeColor

    public var mine: ThemeColor

    public var mineHighlight: ThemeColor

    public var detonatedBackground: ThemeColor

    public var wrongMark: ThemeColor

    public var question: ThemeColor

    /// The keyboard cursor ring.
    public var cursor: ThemeColor

    public func numberColor(_ number: Int) -> ThemeColor {
        numbers[(number - 1) % numbers.count]
    }
}

public extension Theme {

    static let light = Theme(
        background: ThemeColor(hex: 0xE9ECF1),
        hiddenTop: ThemeColor(hex: 0xC9D3E0),
        hiddenBottom: ThemeColor(hex: 0xB3BFCF),
        hiddenHighlight: ThemeColor(hex: 0xFFFFFF, alpha: 0.75),
        hiddenShadow: ThemeColor(hex: 0x4A5568, alpha: 0.35),
        pressed: ThemeColor(hex: 0xDCE2EA),
        revealed: ThemeColor(hex: 0xF7F8FA),
        revealedBorder: ThemeColor(hex: 0xD5DAE1),
        numbers: [
            ThemeColor(hex: 0x2563EB), // 1 blue
            ThemeColor(hex: 0x15803D), // 2 green
            ThemeColor(hex: 0xDC2626), // 3 red
            ThemeColor(hex: 0x6D28D9), // 4 violet
            ThemeColor(hex: 0xB45309), // 5 amber
            ThemeColor(hex: 0x0F766E), // 6 teal
            ThemeColor(hex: 0x1F2937), // 7 near black
            ThemeColor(hex: 0x6B7280), // 8 grey
        ],
        flag: ThemeColor(hex: 0xE11D48),
        flagPole: ThemeColor(hex: 0x374151),
        mine: ThemeColor(hex: 0x1F2937),
        mineHighlight: ThemeColor(hex: 0xFFFFFF, alpha: 0.6),
        detonatedBackground: ThemeColor(hex: 0xF87171),
        wrongMark: ThemeColor(hex: 0xDC2626),
        question: ThemeColor(hex: 0x334155),
        cursor: ThemeColor(hex: 0x0A84FF)
    )

    static let dark = Theme(
        background: ThemeColor(hex: 0x15181D),
        hiddenTop: ThemeColor(hex: 0x4A5568),
        hiddenBottom: ThemeColor(hex: 0x3A4352),
        hiddenHighlight: ThemeColor(hex: 0xFFFFFF, alpha: 0.22),
        hiddenShadow: ThemeColor(hex: 0x000000, alpha: 0.45),
        pressed: ThemeColor(hex: 0x2A303A),
        revealed: ThemeColor(hex: 0x23272E),
        revealedBorder: ThemeColor(hex: 0x1A1D22),
        numbers: [
            ThemeColor(hex: 0x60A5FA), // 1 blue
            ThemeColor(hex: 0x4ADE80), // 2 green
            ThemeColor(hex: 0xF87171), // 3 red
            ThemeColor(hex: 0xC4B5FD), // 4 violet
            ThemeColor(hex: 0xFBBF24), // 5 amber
            ThemeColor(hex: 0x2DD4BF), // 6 teal
            ThemeColor(hex: 0xE5E7EB), // 7 near white
            ThemeColor(hex: 0x9CA3AF), // 8 grey
        ],
        flag: ThemeColor(hex: 0xFB7185),
        flagPole: ThemeColor(hex: 0xD1D5DB),
        mine: ThemeColor(hex: 0xA3B1C6),
        mineHighlight: ThemeColor(hex: 0xFFFFFF, alpha: 0.85),
        detonatedBackground: ThemeColor(hex: 0xB91C1C),
        wrongMark: ThemeColor(hex: 0xF87171),
        question: ThemeColor(hex: 0xE2E8F0),
        cursor: ThemeColor(hex: 0x64D2FF)
    )
}
