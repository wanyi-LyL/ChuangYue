import AppKit
import ApplicationServices
import CoreGraphics
import ServiceManagement
import Foundation

final class GestureManager {
    private let settings: GestureSettings
    init(settings: GestureSettings = GestureSettings()) { self.settings = settings }

    private var globalMonitor: Any?
    private var localMonitor: Any?
    private var lastAction = Date.distantPast
    private var tracker = SwipeTracker()
    private var gestureNumber: UInt64 = 0
    private let gestureCooldown: TimeInterval = 0.35

    func start() {
        let mask: NSEvent.EventTypeMask = [.scrollWheel]
        NSLog("[窗跃] start trusted=%@", AXIsProcessTrusted() ? "true" : "false")
        globalMonitor = NSEvent.addGlobalMonitorForEvents(matching: mask) { [weak self] event in
            self?.handle(event)
        }
        localMonitor = NSEvent.addLocalMonitorForEvents(matching: mask) { [weak self] event in
            self?.handle(event)
            return event
        }
    }

    deinit {
        if let globalMonitor { NSEvent.removeMonitor(globalMonitor) }
        if let localMonitor { NSEvent.removeMonitor(localMonitor) }
    }

    func handle(_ event: NSEvent) {
        guard let swipe = tracker.accept(event), AXIsProcessTrusted() else { return }
        gestureNumber &+= 1
        let current = gestureNumber
        let hit = Dock.hit(at: swipe.origin)
        guard settings.allows(swipe, on: hit) else { return }
        switch hit {
        case .ignore:
            return
        case .notRunning(let url):
            if swipe.reveal {
                Dock.perform(swipe, onStoppedAppAt: url) { [weak self] app in
                    self?.focusWhenReady(app, gesture: current)
                }
            } else {
                // A stopped icon may still be used to show the desktop.
                WindowBatch.minimize(except: nil)
            }
            return
        case .application(let app):
            if !swipe.reveal && settings.active(.dockHideAll) {
                WindowBatch.minimize(except: nil)
            } else {
                Dock.perform(swipe, on: app)
                if swipe.reveal { focusWhenReady(app, gesture: current) }
            }
            return
        case .outside:
            break
        }

        // Retain the cooldown for title-bar gestures that can expose another
        // window underneath. Opposite swipes on a Dock icon can be immediate.
        let now = Date()
        guard now.timeIntervalSince(lastAction) >= gestureCooldown,
              let target = WindowResolver.window(at: swipe.origin),
              target.pid != ProcessInfo.processInfo.processIdentifier,
              !target.isFullScreen, target.isInTitlebar else { return }

        lastAction = now
        if swipe.reveal {
            WindowResolver.show(pid: target.pid, windowID: target.windowID, frame: target.frame, hideOthers: settings.active(.hideOthers))
        } else {
            WindowResolver.minimize(pid: target.pid, windowID: target.windowID, frame: target.frame)
        }
    }

    // A launch or unminimize can finish asynchronously. Only clear the
    // background after this app actually has a visible foreground window.
    private func focusWhenReady(_ app: NSRunningApplication, gesture: UInt64, attempts: Int = 24) {
        guard gestureNumber == gesture, settings.active(.dockFocus),
              !app.isTerminated, attempts > 0 else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) { [weak self] in
            guard let self, self.gestureNumber == gesture,
                  self.settings.active(.dockFocus), !app.isTerminated else { return }
            if app.isActive, !app.isHidden, WindowBatch.hasVisibleWindow(app.processIdentifier) {
                WindowBatch.minimize(except: app.processIdentifier)
            } else {
                self.focusWhenReady(app, gesture: gesture, attempts: attempts - 1)
            }
        }
    }
}

private struct TargetWindow {
    let pid: pid_t
    let windowID: CGWindowID
    let frame: CGRect
    let isFullScreen: Bool
    let isInTitlebar: Bool
}

private enum WindowResolver {
    static func window(at point: CGPoint) -> TargetWindow? {
        guard let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]] else { return nil }
        for info in list {
            guard let layer = info[kCGWindowLayer as String] as? Int, layer == 0,
                  let number = info[kCGWindowNumber as String] as? UInt32,
                  let pid = info[kCGWindowOwnerPID as String] as? pid_t,
                  let bounds = info[kCGWindowBounds as String] as? [String: CGFloat],
                  let frame = CGRect(dictionaryRepresentation: bounds as NSDictionary) else { continue }
            guard frame.contains(point) else { continue }
            let ax = AXUIElementCreateApplication(pid)
            if let axWindow = matchingAXWindow(ax, windowID: number, frame: frame) {
                let titlebar = titlebarFrame(axWindow) ?? CGRect(x: frame.minX, y: frame.minY, width: frame.width, height: min(90, frame.height * 0.2))
                let hit = titlebar.contains(point)
                return TargetWindow(pid: pid, windowID: number, frame: frame, isFullScreen: isFullScreen(axWindow, frame: frame), isInTitlebar: hit)
            }
            let fallback = CGRect(x: frame.minX, y: frame.minY, width: frame.width, height: min(90, frame.height * 0.2))
            let hit = fallback.contains(point)
            return TargetWindow(pid: pid, windowID: number, frame: frame, isFullScreen: false, isInTitlebar: hit)
        }
        return nil
    }

    static func show(pid: pid_t, windowID: CGWindowID, frame: CGRect, hideOthers: Bool) {
        let app = AXUIElementCreateApplication(pid)
        guard let target = matchingAXWindow(app, windowID: windowID, frame: frame) else { return }
        _ = AXUIElementSetAttributeValue(target, kAXMinimizedAttribute as CFString, kCFBooleanFalse)
        _ = AXUIElementPerformAction(target, kAXRaiseAction as CFString)
        defer {
            if let running = NSRunningApplication(processIdentifier: pid) {
                if #available(macOS 14, *) { running.activate(options: []) }
                else { running.activate(options: [.activateIgnoringOtherApps]) }
            }
        }
        guard hideOthers else { return }
        guard let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]] else { return }
        for info in list {
            guard let layer = info[kCGWindowLayer as String] as? Int, layer == 0,
                  let otherPID = info[kCGWindowOwnerPID as String] as? pid_t,
                  otherPID != ProcessInfo.processInfo.processIdentifier,
                  let number = info[kCGWindowNumber as String] as? UInt32,
                  let bounds = info[kCGWindowBounds as String] as? [String: CGFloat],
                  let otherFrame = CGRect(dictionaryRepresentation: bounds as NSDictionary),
                  otherFrame.width > 80, otherFrame.height > 40 else { continue }
            if otherPID == pid && number == windowID { continue }
            let otherApp = AXUIElementCreateApplication(otherPID)
            guard let otherWindow = matchingAXWindow(otherApp, windowID: number, frame: otherFrame) else { continue }
            var minimized: CFTypeRef?
            if AXUIElementCopyAttributeValue(otherWindow, kAXMinimizedAttribute as CFString, &minimized) == .success,
               (minimized as? NSNumber)?.boolValue == true { continue }
            _ = AXUIElementSetAttributeValue(otherWindow, kAXMinimizedAttribute as CFString, kCFBooleanTrue)
        }
    }

    static func minimize(pid: pid_t, windowID: CGWindowID, frame: CGRect) {
        let app = AXUIElementCreateApplication(pid)
        guard let window = matchingAXWindow(app, windowID: windowID, frame: frame) else { return }
        _ = AXUIElementSetAttributeValue(window, kAXMinimizedAttribute as CFString, kCFBooleanTrue)
    }

    private static func matchingAXWindow(_ app: AXUIElement, windowID: CGWindowID, frame: CGRect) -> AXUIElement? {
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(app, kAXWindowsAttribute as CFString, &value) == .success,
              let windows = value as? [AXUIElement] else { return nil }
        for window in windows {
            if windowID != 0, let number = windowNumber(window), number == windowID { return window }
            if frame != .zero, let f = frameOf(window), f.intersects(frame) { return window }
        }
        // Never substitute an arbitrary first window for a nonzero target ID.
        // That fallback can minimize a different window after the target moves.
        return windowID == 0 && frame == .zero ? windows.first : nil
    }

    private static func windowNumber(_ window: AXUIElement) -> CGWindowID? {
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(window, "AXWindowNumber" as CFString, &value) == .success else { return nil }
        if let n = value as? NSNumber { return n.uint32Value }
        return nil
    }

    private static func frameOf(_ window: AXUIElement) -> CGRect? {
        var p: CFTypeRef?, s: CFTypeRef?
        guard AXUIElementCopyAttributeValue(window, kAXPositionAttribute as CFString, &p) == .success,
              AXUIElementCopyAttributeValue(window, kAXSizeAttribute as CFString, &s) == .success,
              let pos = p, let size = s else { return nil }
        var point = CGPoint.zero, cgSize = CGSize.zero
        AXValueGetValue(pos as! AXValue, .cgPoint, &point)
        AXValueGetValue(size as! AXValue, .cgSize, &cgSize)
        return CGRect(origin: point, size: cgSize)
    }

    private static func titlebarFrame(_ window: AXUIElement) -> CGRect? {
        var value: CFTypeRef?
        if AXUIElementCopyAttributeValue(window, "AXTitleBar" as CFString, &value) == .success,
           let value, let frame = frameOf(value as! AXUIElement) { return frame }
        return nil
    }

    private static func isFullScreen(_ window: AXUIElement, frame: CGRect) -> Bool {
        var value: CFTypeRef?
        if AXUIElementCopyAttributeValue(window, "AXFullScreen" as CFString, &value) == .success,
           let flag = value as? NSNumber { return flag.boolValue }
        for screen in NSScreen.screens where screen.frame.insetBy(dx: 1, dy: 1).contains(frame) { return true }
        return false
    }
}

#if WINDOWSWIPE_TESTS
runTests()
#else
let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.run()
#endif
