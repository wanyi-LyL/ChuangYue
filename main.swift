import AppKit
import ApplicationServices
import CoreGraphics
import ServiceManagement
import Foundation

private let appIdentifier = "com.codex.windowswipe"

final class GestureManager {
    private var globalMonitor: Any?
    private var localMonitor: Any?
    private var lastAction = Date.distantPast
    private var scrollTriggeredInGesture = false
    private var gestureStarted = false
    private var accumulatedDeltaY: CGFloat = 0

    // Values reconstructed from the original binary's named state and log flow.
    private let scrollThreshold: CGFloat = 42
    private let gestureCooldown: TimeInterval = 0.35
    private let gestureEndTimeout: TimeInterval = 0.35
    private var lastScrollEvent = Date.distantPast
    private let titlebarFallbackHeight: CGFloat = 90

    func start() {
        let mask: NSEvent.EventTypeMask = [.scrollWheel]
        NSLog("[WindowSwipe] start trusted=%@", AXIsProcessTrusted() ? "true" : "false")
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

    private func handle(_ event: NSEvent) {
        guard event.hasPreciseScrollingDeltas else {
            NSLog("[WindowSwipe] ignored imprecise scroll")
            return
        }
        // Ignore ordinary wheel/scroll packets. A two-finger trackpad swipe
        // carries a non-empty phase (.began/.changed/.ended); many apps emit
        // phase=[] for normal scrolling, which must never hide or reveal a window.
        guard !event.phase.isEmpty else {
            NSLog("[WindowSwipe] ignored phase-less wheel scroll")
            return
        }
        let now = Date()
        let begins = event.phase.contains(.began)
        let ends = event.phase.contains(.ended) || event.phase.contains(.cancelled)
        let quietGap = now.timeIntervalSince(lastScrollEvent) > gestureEndTimeout
        if begins || quietGap {
            gestureStarted = true
            scrollTriggeredInGesture = false
            accumulatedDeltaY = 0
        }
        lastScrollEvent = now

        // Momentum packets are the tail of the same physical gesture.
        guard gestureStarted, event.momentumPhase == [] else {
            if ends {
                gestureStarted = false
                accumulatedDeltaY = 0
            }
            return
        }
        if ends {
            gestureStarted = false
            accumulatedDeltaY = 0
            return
        }

        accumulatedDeltaY += event.scrollingDeltaY
        guard !scrollTriggeredInGesture else { return }
        guard now.timeIntervalSince(lastAction) >= gestureCooldown else { return }
        guard abs(accumulatedDeltaY) >= scrollThreshold else { return }
        guard let target = WindowResolver.windowUnderCursor() else {
            NSLog("[WindowSwipe] rejected: no window under cursor")
            return
        }
        guard target.pid != ProcessInfo.processInfo.processIdentifier else {
            NSLog("[WindowSwipe] rejected: own window")
            return
        }
        guard !target.isFullScreen else {
            NSLog("[WindowSwipe] rejected: fullscreen")
            return
        }
        guard target.isInTitlebar else {
            NSLog("[WindowSwipe] rejected: cursor not in titlebar")
            return
        }

        scrollTriggeredInGesture = true
        lastAction = now
        // On this trackpad configuration, a physical upward swipe arrives as a
        // negative scrollingDeltaY. Keep the user-facing mapping explicit:
        // upward reveals/activates the selected window; downward hides it.
        if accumulatedDeltaY < 0 {
            NSLog("[WindowSwipe] action direction=up pid=%d window=%u", target.pid, target.windowID)
            WindowResolver.showOnly(pid: target.pid, windowID: target.windowID, frame: target.frame)
        } else {
            NSLog("[WindowSwipe] action direction=down pid=%d window=%u", target.pid, target.windowID)
            WindowResolver.minimize(pid: target.pid, windowID: target.windowID, frame: target.frame)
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
    static func windowUnderCursor() -> TargetWindow? {
        // CGEvent location, CGWindow bounds, and AX window positions all use
        // the same Quartz screen coordinate space (origin at top-left).
        let point = CGEvent(source: nil)?.location ?? NSEvent.mouseLocation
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
                NSLog("[WindowSwipe] target pid=%d window=%u frame=%@ titlebar=%@ cursorQuartz=%@ hit=%@", pid, number, NSStringFromRect(frame), NSStringFromRect(titlebar), NSStringFromPoint(point), hit ? "true" : "false")
                return TargetWindow(pid: pid, windowID: number, frame: frame, isFullScreen: isFullScreen(axWindow, frame: frame), isInTitlebar: hit)
            }
            let fallback = CGRect(x: frame.minX, y: frame.minY, width: frame.width, height: min(90, frame.height * 0.2))
            let hit = fallback.contains(point)
            NSLog("[WindowSwipe] target pid=%d window=%u fallback=%@ cursorQuartz=%@ hit=%@", pid, number, NSStringFromRect(fallback), NSStringFromPoint(point), hit ? "true" : "false")
            return TargetWindow(pid: pid, windowID: number, frame: frame, isFullScreen: false, isInTitlebar: hit)
        }
        return nil
    }

    static func showOnly(pid: pid_t, windowID: CGWindowID, frame: CGRect) {
        let app = AXUIElementCreateApplication(pid)
        guard let target = matchingAXWindow(app, windowID: windowID, frame: frame) else { return }
        _ = AXUIElementSetAttributeValue(target, kAXMinimizedAttribute as CFString, kCFBooleanFalse)
        _ = AXUIElementPerformAction(target, kAXRaiseAction as CFString)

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
        if let running = NSRunningApplication(processIdentifier: pid) { running.activate(options: [.activateIgnoringOtherApps]) }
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

final class AppDelegate: NSObject, NSApplicationDelegate {
    private var statusItem: NSStatusItem!
    private var gestureManager: GestureManager!
    private var permissionTimer: Timer?

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        statusItem.button?.title = "⇅"
        statusItem.menu = makeMenu()
        gestureManager = GestureManager()
        gestureManager.start()
        permissionTimer = Timer.scheduledTimer(withTimeInterval: 2, repeats: true) { [weak self] _ in self?.refreshPermissionMenu() }
        refreshPermissionMenu()
    }

    private func makeMenu() -> NSMenu {
        let menu = NSMenu()
        menu.addItem(NSMenuItem(title: "窗口顶部双指上滑：显示/激活并隐藏其他窗口", action: nil, keyEquivalent: ""))
        menu.addItem(NSMenuItem(title: "窗口顶部双指下滑：隐藏当前窗口", action: nil, keyEquivalent: ""))
        menu.addItem(.separator())
        let startup = NSMenuItem(title: "开机自启动", action: #selector(toggleStartup(_:)), keyEquivalent: "")
        startup.target = self; startup.tag = 1
        menu.addItem(startup)
        let access = NSMenuItem(title: "辅助功能权限：检查中…", action: #selector(openAccessibility(_:)), keyEquivalent: "")
        access.target = self; access.tag = 2
        menu.addItem(access)
        menu.addItem(.separator())
        menu.addItem(NSMenuItem(title: "退出", action: #selector(quit), keyEquivalent: "q"))
        return menu
    }

    private func refreshPermissionMenu() {
        guard let items = statusItem.menu?.items else { return }
        if let access = items.first(where: { $0.tag == 2 }) { access.title = AXIsProcessTrusted() ? "辅助功能权限：已授权" : "辅助功能权限：未授权（点击打开设置）" }
        if let startup = items.first(where: { $0.tag == 1 }) { startup.state = SMAppService.mainApp.status == .enabled ? .on : .off }
    }

    @objc private func toggleStartup(_ sender: NSMenuItem) {
        do {
            if SMAppService.mainApp.status == .enabled { try SMAppService.mainApp.unregister() } else { try SMAppService.mainApp.register() }
        } catch { NSLog("startup registration failed: %@", String(describing: error)) }
        refreshPermissionMenu()
    }

    @objc private func openAccessibility(_ sender: NSMenuItem) {
        NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")!)
    }

    @objc private func quit() { NSApp.terminate(nil) }
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.run()
