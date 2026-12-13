import AppKit

struct Swipe {
    let origin: CGPoint
    let reveal: Bool
}

// Keep the trackpad lifecycle and direction used by the installed 1.0.3.
struct SwipeTracker {
    private var origin: CGPoint?
    private var delta = CGPoint.zero
    private var consumed = false
    private var previousTime: TimeInterval = -.infinity
    private let threshold: CGFloat = 42
    private let gap: TimeInterval = 0.35

    mutating func accept(_ event: NSEvent) -> Swipe? {
        guard event.hasPreciseScrollingDeltas, !event.phase.isEmpty,
              event.momentumPhase.isEmpty else { return nil }
        if !event.phase.isDisjoint(with: [.ended, .cancelled]) {
            origin = nil
            consumed = false
            return nil
        }
        let began = event.phase.contains(.began)
        guard began || event.phase.contains(.changed) else { return nil }
        // A pause with fingers still down must never trigger a second action.
        if consumed && !began { return nil }
        if began || origin == nil || event.timestamp - previousTime > gap {
            origin = event.cgEvent?.location ?? CGEvent(source: nil)?.location
            delta = .zero
            consumed = false
        }
        previousTime = event.timestamp
        delta.x += event.scrollingDeltaX
        delta.y += event.scrollingDeltaY
        guard max(abs(delta.x), abs(delta.y)) >= threshold, let origin else { return nil }
        consumed = true
        guard abs(delta.y) > abs(delta.x) else { return nil }
        // On this Mac with natural scrolling, the fingers moving up give negative Y.
        return Swipe(origin: origin, reveal: delta.y < 0)
    }
}
