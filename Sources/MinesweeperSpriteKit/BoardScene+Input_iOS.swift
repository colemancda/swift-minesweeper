#if os(iOS)
import SpriteKit
import UIKit

/// Touch input on iOS and iPadOS.
///
/// - Tap reveals, or chords on a number. In flag mode a tap on a hidden cell flags it.
/// - Long press cycles the mark.
/// - A second finger cancels the press, leaving room for pinch and pan.
extension BoardScene {

    /// How far a touch may move, in points, before it stops counting as a long press.
    private static let longPressSlop: CGFloat = 10

    private static let longPressKey = "longPress"

    override public func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard trackedTouch == nil, touches.count == 1, let touch = touches.first else {
            cancelTouch()
            return
        }
        trackedTouch = touch
        longPressFired = false
        touchStart = touch.location(in: self)
        beginPress(.primary, at: touchStart)
        run(.sequence([
            .wait(forDuration: longPressDuration),
            .run { [weak self] in self?.handleLongPress() },
        ]), withKey: Self.longPressKey)
    }

    override public func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard let trackedTouch, touches.contains(trackedTouch), !longPressFired else { return }
        let point = trackedTouch.location(in: self)
        if hypot(point.x - touchStart.x, point.y - touchStart.y) > Self.longPressSlop {
            removeAction(forKey: Self.longPressKey)
        }
        movePress(to: point)
    }

    override public func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard let trackedTouch, touches.contains(trackedTouch) else { return }
        removeAction(forKey: Self.longPressKey)
        self.trackedTouch = nil
        if longPressFired {
            longPressFired = false
            return
        }
        endPress(at: trackedTouch.location(in: self))
    }

    override public func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) {
        cancelTouch()
    }

    /// Flags the cell under the finger once it has been held long enough.
    func handleLongPress() {
        guard trackedTouch != nil, press != nil else { return }
        longPressFired = true
        cancelPress()
        requestSecondary(at: touchStart)
    }

    private func cancelTouch() {
        removeAction(forKey: Self.longPressKey)
        trackedTouch = nil
        longPressFired = false
        cancelPress()
    }
}
#endif
