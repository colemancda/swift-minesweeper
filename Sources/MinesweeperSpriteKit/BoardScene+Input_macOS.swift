#if os(macOS)
import AppKit
import SpriteKit

/// Mouse input on macOS.
///
/// - Left click reveals on release, or chords on a number.
/// - Right click or Control-click cycles the mark at once.
/// - Left and right together, or the middle button, chord on release.
extension BoardScene {

    override public func mouseDown(with event: NSEvent) {
        let point = event.location(in: self)
        if event.modifierFlags.contains(.control) {
            isControlClick = true
            requestSecondary(at: point)
            return
        }
        isLeftMouseDown = true
        beginPress(isRightMouseDown ? .chord : .primary, at: point)
    }

    override public func mouseDragged(with event: NSEvent) {
        guard !isControlClick else { return }
        movePress(to: event.location(in: self))
    }

    override public func mouseUp(with event: NSEvent) {
        isLeftMouseDown = false
        if isControlClick {
            isControlClick = false
            return
        }
        endPress(at: event.location(in: self))
    }

    override public func rightMouseDown(with event: NSEvent) {
        isRightMouseDown = true
        let point = event.location(in: self)
        if isLeftMouseDown {
            changePressKind(to: .chord)
        } else {
            requestSecondary(at: point)
        }
    }

    override public func rightMouseDragged(with event: NSEvent) {
        movePress(to: event.location(in: self))
    }

    override public func rightMouseUp(with event: NSEvent) {
        isRightMouseDown = false
        if press?.kind == .chord {
            endPress(at: event.location(in: self))
        }
    }

    // MARK: - Scrolling and zooming

    /// Two-finger scrolling or the scroll wheel pans a board larger than the window.
    override public func scrollWheel(with event: NSEvent) {
        let multiplier: CGFloat = event.hasPreciseScrollingDeltas ? 1 : 10
        pan(by: CGVector(dx: -event.scrollingDeltaX * multiplier, dy: event.scrollingDeltaY * multiplier))
    }

    /// Pinching on a trackpad zooms around the pointer.
    override public func magnify(with event: NSEvent) {
        zoom(by: 1 + event.magnification, anchor: event.location(in: self))
    }

    // MARK: - Event monitor

    // SKView does not forward middle-button, scroll or magnify events to its scene, so a local
    // event monitor picks them up while the scene is in a view.

    /// Starts watching for middle-button, scroll and magnify events in `view`'s window.
    func startMonitoringEvents(in view: SKView) {
        stopMonitoringEvents()
        eventMonitor = NSEvent.addLocalMonitorForEvents(
            matching: [.otherMouseDown, .otherMouseDragged, .otherMouseUp, .scrollWheel, .magnify]
        ) { [weak self, weak view] event in
            // Local monitors run on the main thread.
            nonisolated(unsafe) let event = event
            let handled = MainActor.assumeIsolated {
                guard let self, let view else { return false }
                return self.handleMonitoredEvent(event, in: view)
            }
            return handled ? nil : event
        }
    }

    func stopMonitoringEvents() {
        if let eventMonitor {
            NSEvent.removeMonitor(eventMonitor)
        }
        eventMonitor = nil
    }

    /// Handles a monitored event aimed at `view`. Returns whether the event was used.
    func handleMonitoredEvent(_ event: NSEvent, in view: SKView) -> Bool {
        guard let window = view.window, event.windowNumber == window.windowNumber else { return false }
        let point = convertPoint(fromView: view.convert(event.locationInWindow, from: nil))
        let isInView = view.bounds.contains(view.convert(event.locationInWindow, from: nil))
        switch event.type {
        case .scrollWheel:
            guard isInView else { return false }
            scrollWheel(with: event)
            return true
        case .magnify:
            guard isInView else { return false }
            magnify(with: event)
            return true
        case .otherMouseDown:
            guard isInView else { return false }
            beginPress(.chord, at: point)
            return true
        case .otherMouseDragged:
            guard press != nil else { return false }
            movePress(to: point)
            return true
        case .otherMouseUp:
            guard press?.kind == .chord, !isLeftMouseDown else { return false }
            endPress(at: point)
            return true
        default:
            return false
        }
    }
}
#endif
