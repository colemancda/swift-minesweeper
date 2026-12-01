#if os(iOS)
import SpriteKit
import UIKit

/// Touch input on iOS and iPadOS.
///
/// - Tap reveals, or chords on a number. In flag mode a tap on a hidden cell flags it.
/// - Long press cycles the mark.
/// - Dragging pans a board larger than the screen; on a board that fits, it moves the press to another cell.
/// - Pinching zooms. A second finger cancels the press.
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
        isPanningTouch = false
        touchStart = touch.location(in: self)
        lastTouchLocationInView = touch.location(in: view)
        beginPress(.primary, at: touchStart)
        run(.sequence([
            .wait(forDuration: longPressDuration),
            .run { [weak self] in self?.handleLongPress() },
        ]), withKey: Self.longPressKey)
    }

    override public func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard let trackedTouch, touches.contains(trackedTouch), !longPressFired else { return }
        let viewPoint = trackedTouch.location(in: view)
        if isPanningTouch {
            // View y grows downwards; scene y grows upwards.
            pan(by: CGVector(
                dx: lastTouchLocationInView.x - viewPoint.x,
                dy: viewPoint.y - lastTouchLocationInView.y
            ))
            lastTouchLocationInView = viewPoint
            return
        }
        let point = trackedTouch.location(in: self)
        if hypot(point.x - touchStart.x, point.y - touchStart.y) > Self.longPressSlop {
            removeAction(forKey: Self.longPressKey)
            if isScrollable {
                isPanningTouch = true
                cancelPress()
                lastTouchLocationInView = viewPoint
                return
            }
        }
        movePress(to: point)
    }

    override public func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard let trackedTouch, touches.contains(trackedTouch) else { return }
        removeAction(forKey: Self.longPressKey)
        self.trackedTouch = nil
        if isPanningTouch {
            isPanningTouch = false
            return
        }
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
        isPanningTouch = false
        cancelPress()
    }

    // MARK: - Pinch

    func installPinchRecognizer(in view: SKView) {
        removePinchRecognizer(from: view)
        let recognizer = UIPinchGestureRecognizer(target: self, action: #selector(handlePinch(_:)))
        view.addGestureRecognizer(recognizer)
        pinchRecognizer = recognizer
    }

    func removePinchRecognizer(from view: SKView) {
        if let pinchRecognizer {
            view.removeGestureRecognizer(pinchRecognizer)
        }
        pinchRecognizer = nil
    }

    @objc private func handlePinch(_ recognizer: UIPinchGestureRecognizer) {
        switch recognizer.state {
        case .began:
            cancelTouch()
            updateZoomGesture(scale: recognizer.scale)
        case .changed:
            updateZoomGesture(scale: recognizer.scale)
        case .ended, .cancelled, .failed:
            endZoomGesture()
        default:
            break
        }
    }
}
#endif
