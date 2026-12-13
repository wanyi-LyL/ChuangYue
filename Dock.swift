import AppKit
import ApplicationServices

enum DockHit {
    case outside
    case ignore
    case application(NSRunningApplication)
}

enum Dock {
    private static func attribute(_ item: AXUIElement, _ key: String) -> CFTypeRef? {
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(item, key as CFString, &value) == .success else { return nil }
        return value
    }

    static func hit(at point: CGPoint) -> DockHit {
        guard let dock = NSRunningApplication.runningApplications(withBundleIdentifier: "com.apple.dock").first else {
            return .outside
        }
        let ax = AXUIElementCreateApplication(dock.processIdentifier)
        AXUIElementSetMessagingTimeout(ax, 0.2)
        var hit: AXUIElement?
        let x = Float(point.x), y = Float(point.y)
        let result = AXUIElementCopyElementAtPosition(ax, x, y, &hit)
        if result == .noValue { return .outside }
        // If the Dock owns this position, never act on a window behind it.
        guard result == .success, let item = hit,
              attribute(item, kAXRoleAttribute) as? String == kAXDockItemRole,
              attribute(item, kAXSubroleAttribute) as? String == kAXApplicationDockItemSubrole,
              attribute(item, kAXIsApplicationRunningAttribute) as? Bool == true,
              let url = attribute(item, kAXURLAttribute) as? URL, url.isFileURL else { return .ignore }
        var front: AXUIElement?
        guard AXUIElementCopyElementAtPosition(AXUIElementCreateSystemWide(), x, y, &front) == .success,
              let front, CFEqual(item, front) else { return .ignore }

        // AX reports the Dock's PID for every icon. Use the actual app URL,
        // never a localized name or the currently focused application.
        let path = url.standardizedFileURL
        let candidates = NSWorkspace.shared.runningApplications.filter {
            $0.activationPolicy == .regular && !$0.isTerminated &&
            $0.processIdentifier != ProcessInfo.processInfo.processIdentifier &&
            $0.bundleURL?.standardizedFileURL == path
        }
        guard candidates.count == 1, let app = candidates.first else { return .ignore }
        return .application(app)
    }

    static func perform(_ swipe: Swipe, on app: NSRunningApplication) {
        guard !app.isTerminated else { return }
        if !swipe.reveal {
            if !app.isHidden { _ = app.hide() }
            return
        }
        // App hiding and window minimization are distinct in macOS. The original
        // title-bar down gesture uses AXMinimized, so undo that here as well.
        if app.isHidden { _ = app.unhide() }
        let ax = AXUIElementCreateApplication(app.processIdentifier)
        AXUIElementSetMessagingTimeout(ax, 0.35)
        if let windows = attribute(ax, kAXWindowsAttribute) as? [AXUIElement] {
            for window in windows {
                AXUIElementSetMessagingTimeout(window, 0.25)
                if attribute(window, kAXMinimizedAttribute) as? Bool == true {
                    _ = AXUIElementSetAttributeValue(window, kAXMinimizedAttribute as CFString, kCFBooleanFalse)
                }
            }
        }
        _ = app.activate(options: [.activateAllWindows])
    }
}
