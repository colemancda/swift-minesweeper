import SwiftUI

/// A seven-segment style readout for the mine counter and timer.
///
/// Draws the digits 0–9, a minus sign, a space and a colon. Unlit segments show faintly, like a real display.
struct LEDCounter: View {

    let text: String

    var digitSize = CGSize(width: 16, height: 28)

    var segmentWidth: CGFloat = 3.5

    var spacing: CGFloat = 4

    var litColor = Color(red: 1, green: 0.27, blue: 0.23)

    var body: some View {
        Canvas { context, _ in
            var x: CGFloat = 0
            for character in text {
                let width = character == ":" ? digitSize.width * 0.4 : digitSize.width
                let frame = CGRect(x: x, y: 0, width: width, height: digitSize.height)
                if character == ":" {
                    drawColon(in: frame, context: context)
                } else {
                    drawDigit(character, in: frame, context: context)
                }
                x += width + spacing
            }
        }
        .frame(width: totalWidth, height: digitSize.height)
        .padding(.horizontal, 8)
        .padding(.vertical, 6)
        .background(.black, in: RoundedRectangle(cornerRadius: 6, style: .continuous))
        .accessibilityElement()
    }

    private var totalWidth: CGFloat {
        let widths = text.map { $0 == ":" ? digitSize.width * 0.4 : digitSize.width }
        return widths.reduce(0, +) + spacing * CGFloat(max(0, text.count - 1))
    }

    // MARK: Segments

    private enum Segment: CaseIterable {
        case top, topRight, bottomRight, bottom, bottomLeft, topLeft, middle
    }

    private static let segments: [Character: Set<Segment>] = [
        "0": [.top, .topRight, .bottomRight, .bottom, .bottomLeft, .topLeft],
        "1": [.topRight, .bottomRight],
        "2": [.top, .topRight, .middle, .bottomLeft, .bottom],
        "3": [.top, .topRight, .middle, .bottomRight, .bottom],
        "4": [.topLeft, .middle, .topRight, .bottomRight],
        "5": [.top, .topLeft, .middle, .bottomRight, .bottom],
        "6": [.top, .topLeft, .middle, .bottomLeft, .bottomRight, .bottom],
        "7": [.top, .topRight, .bottomRight],
        "8": Set(Segment.allCases),
        "9": [.top, .topLeft, .topRight, .middle, .bottomRight, .bottom],
        "-": [.middle],
    ]

    private func drawDigit(_ character: Character, in frame: CGRect, context: GraphicsContext) {
        let lit = Self.segments[character] ?? []
        for segment in Segment.allCases {
            let path = Path(roundedRect: rect(for: segment, in: frame), cornerRadius: segmentWidth / 2)
            context.fill(path, with: .color(litColor.opacity(lit.contains(segment) ? 1 : 0.12)))
        }
    }

    private func drawColon(in frame: CGRect, context: GraphicsContext) {
        let size = segmentWidth * 1.1
        for y in [frame.height * 0.32, frame.height * 0.68] {
            let dot = CGRect(x: frame.midX - size / 2, y: y - size / 2, width: size, height: size)
            context.fill(Path(ellipseIn: dot), with: .color(litColor))
        }
    }

    private func rect(for segment: Segment, in frame: CGRect) -> CGRect {
        let t = segmentWidth
        let half = frame.height / 2
        let horizontalWidth = frame.width - t * 1.1
        let verticalHeight = half - t * 1.1
        switch segment {
        case .top:
            return CGRect(x: frame.minX + t * 0.55, y: 0, width: horizontalWidth, height: t)
        case .middle:
            return CGRect(x: frame.minX + t * 0.55, y: half - t / 2, width: horizontalWidth, height: t)
        case .bottom:
            return CGRect(x: frame.minX + t * 0.55, y: frame.height - t, width: horizontalWidth, height: t)
        case .topLeft:
            return CGRect(x: frame.minX, y: t * 0.55, width: t, height: verticalHeight)
        case .topRight:
            return CGRect(x: frame.maxX - t, y: t * 0.55, width: t, height: verticalHeight)
        case .bottomLeft:
            return CGRect(x: frame.minX, y: half + t * 0.55, width: t, height: verticalHeight)
        case .bottomRight:
            return CGRect(x: frame.maxX - t, y: half + t * 0.55, width: t, height: verticalHeight)
        }
    }
}

#Preview {
    VStack {
        LEDCounter(text: "010")
        LEDCounter(text: "-07")
        LEDCounter(text: "12:34")
        LEDCounter(text: "0123456789")
    }
    .padding()
}
