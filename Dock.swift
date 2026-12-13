import AppKit
import ApplicationServices

enum DockHit {
    case outside
    case ignore
    case notRunning(URL)
    case application(NSRunningApplication)
}

enum Dock {
    // Gestures and changes to this set are serialized on the main run loop.
    private static var launching = Set<URL>()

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
              let isRunning = attribute(item, kAXIsApplicationRunningAttribute) as? Bool,
              let url = attribute(item, kAXURLAttribute) as? URL, url.isFileURL else { return .ignore }
        var front: AXUIElement?
        guard AXUIElementCopyElementAtPosition(AXUIElementCreateSystemWide(), x, y, &front) == .success,
              let front, CFEqual(item, front) else { return .ignore }

        // AX reports the Dock's PID for every icon. Use the actual app URL,
        // never a localized name or the currently focused application.
        let path = url.standardizedFileURL
        let matches = NSWorkspace.shared.runningApplications.filter {
            !$0.isTerminated && $0.bundleURL?.standardizedFileURL == path
        }
        let candidates = matches.filter { $0.activationPolicy == .regular }
        // A background helper may share the URL, even while the Dock treats
        // the foreground app as closed. Open the bundle just as a click would.
        if !isRunning && candidates.isEmpty {
            guard path != Bundle.main.bundleURL.standardizedFileURL,
                  path.pathExtension.lowercased() == "app",
                  (try? path.resourceValues(forKeys: [.isApplicationKey]).isApplication) == true
            else { return .ignore }
            return .notRunning(path)
        }
        guard candidates.count == 1, let app = candidates.first,
              app.processIdentifier != ProcessInfo.processInfo.processIdentifier else { return .ignore }
        return .application(app)
    }

    static func perform(_ swipe: Swipe, onStoppedAppAt url: URL,
                        afterLaunch: ((NSRunningApplication) -> Void)? = nil) {
        guard swipe.reveal, launching.insert(url).inserted else { return }
        let configuration = NSWorkspace.OpenConfiguration()
        configuration.activates = true
        configuration.createsNewApplicationInstance = false
        configuration.allowsRunningApplicationSubstitution = false
        NSWorkspace.shared.openApplication(at: url, configuration: configuration) { opened, error in
            DispatchQueue.main.async {
                launching.remove(url)
                if let error { NSLog("[窗跃] launch failed: %@", error.localizedDescription); return }
                if let opened, opened.bundleURL?.standardizedFileURL == url { afterLaunch?(opened) }
            }
        }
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
