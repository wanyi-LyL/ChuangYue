import AppKit
import ApplicationServices

/// Limit bulk actions to real windows on the currently visible desktops.
/// Hiding whole apps here would also hide their windows on other Spaces.
enum WindowBatch {
    #if WINDOWSWIPE_TESTS
    // No test build can touch arbitrary desktop windows.
    static var testAllowedPIDs: Set<pid_t>? = []
    #endif

    private struct Visible {
        let number: CGWindowID
        let frame: CGRect
    }

    private static func visibleWindows() -> [pid_t: [Visible]] {
        guard let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements],
                kCGNullWindowID) as? [[String: Any]] else { return [:] }
        var groups = [pid_t: [Visible]]()
        for info in list {
            guard info[kCGWindowLayer as String] as? Int == 0,
                  let pid = info[kCGWindowOwnerPID as String] as? pid_t,
                  pid != ProcessInfo.processInfo.processIdentifier,
                  let number = info[kCGWindowNumber as String] as? CGWindowID,
                  let bounds = info[kCGWindowBounds as String] as? NSDictionary,
                  let frame = CGRect(dictionaryRepresentation: bounds),
                  frame.width > 1, frame.height > 1,
                  (info[kCGWindowAlpha as String] as? NSNumber)?.doubleValue != 0 else { continue }
            #if WINDOWSWIPE_TESTS
            guard testAllowedPIDs?.contains(pid) == true else { continue }
            #endif
            groups[pid, default: []].append(Visible(number: number, frame: frame))
        }
        return groups
    }

    static func hasVisibleWindow(_ pid: pid_t) -> Bool {
        visibleWindows()[pid] != nil
    }

    private static func attribute(_ item: AXUIElement, _ key: String) -> CFTypeRef? {
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(item, key as CFString, &value) == .success else { return nil }
        return value
    }

    private static func match(_ window: AXUIElement, in visible: [Visible]) -> Int? {
        if let number = (attribute(window, "AXWindowNumber") as? NSNumber)?.uint32Value, number != 0 {
            return visible.firstIndex { $0.number == number }
        }
        guard let p = attribute(window, kAXPositionAttribute),
              let s = attribute(window, kAXSizeAttribute),
              CFGetTypeID(p) == AXValueGetTypeID(), CFGetTypeID(s) == AXValueGetTypeID() else { return nil }
        var origin = CGPoint.zero, size = CGSize.zero
        guard AXValueGetValue(p as! AXValue, .cgPoint, &origin),
              AXValueGetValue(s as! AXValue, .cgSize, &size) else { return nil }
        // AX and Quartz can differ by a fraction of a point on scaled displays.
        return visible.firstIndex {
            abs($0.frame.minX - origin.x) <= 2 && abs($0.frame.minY - origin.y) <= 2 &&
            abs($0.frame.width - size.width) <= 2 && abs($0.frame.height - size.height) <= 2
        }
    }

    static func minimize(except keptPID: pid_t?) {
        let groups = visibleWindows()
        if let keptPID, groups[keptPID] == nil { return }
        for (pid, visible) in groups where pid != keptPID {
            guard let app = NSRunningApplication(processIdentifier: pid),
                  app.activationPolicy == .regular, !app.isHidden, !app.isTerminated else { continue }
            let ax = AXUIElementCreateApplication(pid)
            AXUIElementSetMessagingTimeout(ax, 0.25)
            guard let windows = attribute(ax, kAXWindowsAttribute) as? [AXUIElement] else { continue }
            var remaining = visible
            for window in windows {
                if remaining.isEmpty { break }
                AXUIElementSetMessagingTimeout(window, 0.2)
                guard attribute(window, kAXRoleAttribute) as? String == kAXWindowRole,
                      attribute(window, kAXSubroleAttribute) as? String == kAXStandardWindowSubrole,
                      attribute(window, "AXFullScreen") as? Bool != true,
                      attribute(window, kAXMinimizedAttribute) as? Bool == false,
                      let idx = match(window, in: remaining) else { continue }
                remaining.remove(at: idx)
                _ = AXUIElementSetAttributeValue(window, kAXMinimizedAttribute as CFString, kCFBooleanTrue)
            }
        }
    }
}
