import AppKit

func runTests() {
    var tracker = SwipeTracker()
    var time: UInt64 = 1_000_000_000
    let point = CGPoint(x: 65, y: 900)
    func swipe(_ y: Int32, x: Int32 = 0, phase: Int64 = 1, momentum: Int64 = 0, precise: Bool = true,
               at: CGPoint? = nil) -> Swipe? {
        let scroll = CGEvent(scrollWheelEvent2Source: nil, units: precise ? .pixel : .line,
                             wheelCount: 2, wheel1: y, wheel2: x, wheel3: 0)!
        scroll.location = at ?? point
        scroll.timestamp = time
        time += 12_000_000
        scroll.setIntegerValueField(.scrollWheelEventScrollPhase, value: phase)
        scroll.setIntegerValueField(.scrollWheelEventMomentumPhase, value: momentum)
        return tracker.accept(NSEvent(cgEvent: scroll)!)
    }
    precondition(swipe(75, precise: false) == nil)
    precondition(swipe(-75, phase: 0) == nil)
    precondition(swipe(75, momentum: 1) == nil)
    precondition(swipe(-75, phase: 128) == nil)
    precondition(swipe(-41) == nil)
    let up = swipe(-1, phase: 2, at: .zero)
    precondition(up?.reveal == true && up?.origin == point)
    precondition(swipe(60, phase: 2) == nil)
    time += 700_000_000
    precondition(swipe(-60, phase: 2) == nil)
    precondition(swipe(0, phase: 4) == nil)
    precondition(swipe(42)?.reveal == false)
    precondition(swipe(90, phase: 4) == nil)
    precondition(swipe(21) == nil)
    precondition(swipe(70, phase: 8) == nil)
    precondition(swipe(25, phase: 2) == nil)
    precondition(swipe(45, x: 76) == nil)
    precondition(swipe(50, phase: 2) == nil)
    precondition(swipe(-67)?.reveal == true)
    precondition(swipe(67)?.reveal == false)
    print("PASS: trackpad lifecycle, threshold, direction, origin, cooldown, wheel, cancellation, horizontal and momentum filters")
}
