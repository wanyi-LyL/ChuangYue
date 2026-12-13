import AppKit
import ApplicationServices
import ServiceManagement
import SwiftUI

struct SettingsPanel: View {
    @ObservedObject var settings: GestureSettings
    let icon: NSImage
    let version: String
    @State private var authorized = AXIsProcessTrusted()
    @State private var atLogin = SMAppService.mainApp.status == .enabled
    @State private var startupError = false

    private func section(_ title: String) -> some View {
        Text(title)
            .font(.system(size: 12, weight: .semibold))
            .foregroundStyle(.secondary)
            .padding(.bottom, 4)
            .accessibilityAddTraits(.isHeader)
    }

    private func option(_ feature: Feature, _ text: String, _ symbol: String) -> some View {
        let nested = feature.parent != nil
        return Toggle(isOn: Binding(get: { settings[feature] }, set: { settings[feature] = $0 })) {
            HStack(spacing: 9) {
                Image(systemName: symbol)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(.secondary)
                    .frame(width: 16)
                Text(text).font(.system(size: 13))
                Spacer(minLength: 4)
            }.padding(.leading, nested ? 16 : 0)
        }
        .toggleStyle(.switch)
        .controlSize(.small)
        .frame(height: 30)
        .accessibilityLabel(text)
        .accessibilityIdentifier(feature.rawValue)
        .disabled(feature.parent.map { !settings[$0] } ?? false)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 9) {
                Image(nsImage: icon).resizable().interpolation(.high).frame(width: 40, height: 40)
                VStack(alignment: .leading, spacing: 1) {
                    Text("窗跃").font(.system(size: 16, weight: .semibold))
                    Text("双指手势").font(.system(size: 11)).foregroundStyle(.secondary)
                }
                Spacer()
                Button {
                    if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") {
                        NSWorkspace.shared.open(url)
                    }
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: authorized ? "checkmark.circle.fill" : "exclamationmark.circle.fill")
                            .foregroundStyle(authorized ? Color.green : Color.orange)
                        Text(authorized ? "已授权" : "开启辅助功能").foregroundStyle(authorized ? Color.secondary : .primary)
                    }.font(.system(size: 12, weight: .medium))
                }
                .buttonStyle(.plain)
                .help("打开辅助功能设置")
                .accessibilityLabel(authorized ? "辅助功能已授权" : "打开辅助功能设置")
            }
            Divider().padding(.vertical, 12)
            section("Dock 应用图标")
            option(.dockLaunch, "上滑启动未运行的应用", "arrow.up")
            option(.dockShow, "上滑显示应用窗口", "arrow.up")
            option(.dockFocus, "同时最小化其他窗口", "arrow.turn.down.right")
                .help("应用启动或显示后，保留它的窗口，最小化当前桌面其他应用的普通窗口")
            option(.dockHide, "下滑隐藏应用", "arrow.down")
            option(.dockHideAll, "隐藏所有窗口", "arrow.turn.down.right")
                .help("最小化当前桌面所有应用的普通窗口，显示桌面")
            Divider().padding(.vertical, 11)
            section("窗口标题栏")
            option(.titleShow, "上滑激活窗口", "arrow.up")
            option(.hideOthers, "同时最小化其他窗口", "arrow.turn.down.right")
            option(.titleMinimize, "下滑最小化当前窗口", "arrow.down")
            Divider().padding(.vertical, 11)
            Toggle(isOn: Binding(get: { atLogin }, set: setLogin)) {
                HStack(spacing: 9) {
                    Image(systemName: "power").font(.system(size: 12)).foregroundStyle(.secondary).frame(width: 16)
                    Text("开机自启动").font(.system(size: 13))
                    Spacer()
                }
            }.toggleStyle(.switch).controlSize(.small).frame(height: 30)
            HStack {
                Text("版本 " + version).foregroundStyle(.tertiary)
                Spacer()
                Button("退出窗跃") { NSApp.terminate(nil) }
                    .buttonStyle(.plain).foregroundStyle(.secondary).keyboardShortcut("q")
            }.font(.system(size: 12)).padding(.top, 11)
        }
        .padding(.horizontal, 19).padding(.vertical, 16)
        .frame(width: 296)
        .fixedSize(horizontal: false, vertical: true)
        .onAppear { refresh() }
        .onReceive(Timer.publish(every: 2, on: .main, in: .common).autoconnect()) { _ in
            refresh()
        }
        .alert("无法更改开机自启动", isPresented: $startupError) {
            Button("打开登录项设置") { SMAppService.openSystemSettingsLoginItems() }
            Button("取消", role: .cancel) {}
        } message: { Text("请在系统设置的登录项中检查窗跃。") }
    }

    private func refresh() {
        authorized = AXIsProcessTrusted()
        atLogin = SMAppService.mainApp.status == .enabled
    }

    private func setLogin(_ on: Bool) {
        do {
            if on { try SMAppService.mainApp.register() }
            else { try SMAppService.mainApp.unregister() }
        } catch { startupError = true }
        refresh()
        if on && SMAppService.mainApp.status == .requiresApproval { startupError = true }
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    private var statusItem: NSStatusItem!
    private let settings = GestureSettings()
    private lazy var gestures = GestureManager(settings: settings)
    private let panel = NSPopover()

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
        statusItem = NSStatusBar.system.statusItem(withLength: 34)
        if let button = statusItem.button {
            button.image = Self.menuIcon()
            button.toolTip = "窗跃 · 点击设置双指手势"
            button.setAccessibilityHelp("窗跃 · 点击设置双指手势")
            button.setAccessibilityLabel("窗跃")
            button.target = self
            button.action = #selector(togglePanel)
            button.sendAction(on: [.leftMouseUp, .rightMouseUp])
        }
        // The system overflow control can fold away status items without
        // deactivating a transient popover. Follow our own button's visibility.
        NotificationCenter.default.addObserver(self, selector: #selector(statusVisibilityChanged(_:)),
            name: NSWindow.didChangeOcclusionStateNotification, object: nil)
        panel.behavior = .transient
        panel.animates = false
        gestures.start()
        // Preserve a previously enabled login item after the application rename.
        if CommandLine.arguments.contains("--restore-login"), SMAppService.mainApp.status == .notRegistered {
            do { try SMAppService.mainApp.register() }
            catch { NSLog("[窗跃] login registration failed: %@", error.localizedDescription) }
        }
        NSLog("[窗跃] login status=%ld", SMAppService.mainApp.status.rawValue)
    }

    @objc private func statusVisibilityChanged(_ note: Notification) {
        guard panel.isShown, let buttonWindow = statusItem.button?.window,
              let window = note.object as? NSWindow, window === buttonWindow,
              !window.occlusionState.contains(.visible) else { return }
        panel.close()
    }

    @objc private func togglePanel() {
        guard let button = statusItem.button else { return }
        if panel.isShown { panel.performClose(nil); return }
        let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? ""
        let icon = Bundle.main.url(forResource: "AppIcon", withExtension: "icns").flatMap(NSImage.init(contentsOf:))
        let content = SettingsPanel(settings: settings, icon: icon ?? NSApp.applicationIconImage, version: version)
        let controller = NSHostingController(rootView: content)
        panel.contentViewController = controller
        panel.contentSize = controller.view.fittingSize
        if #available(macOS 14, *) { NSApp.activate() }
        else { NSApp.activate(ignoringOtherApps: true) }
        panel.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if statusItem != nil && !panel.isShown { togglePanel() }
        return true
    }

    static func menuIcon() -> NSImage {
        let image = NSImage(size: NSSize(width: 19, height: 18), flipped: false) { _ in
            // Two slanted window panes with a transparent channel. Keep the
            // mark legible in the menu bar against light and dark desktops.
            let shear = AffineTransform(m11: 1, m12: 0, m21: 0.40, m22: 1, tX: -3.6, tY: 0)
            NSColor.black.setFill()
            let upper = NSBezierPath()
            upper.move(to: CGPoint(x: 6, y: 10.7))
            upper.line(to: CGPoint(x: 6, y: 15.2))
            upper.curve(to: CGPoint(x: 7, y: 16.2), controlPoint1: CGPoint(x: 6, y: 15.9), controlPoint2: CGPoint(x: 6.35, y: 16.2))
            upper.line(to: CGPoint(x: 15, y: 16.2))
            upper.curve(to: CGPoint(x: 16, y: 15.2), controlPoint1: CGPoint(x: 15.7, y: 16.2), controlPoint2: CGPoint(x: 16, y: 15.9))
            upper.line(to: CGPoint(x: 16, y: 9.3))
            upper.curve(to: CGPoint(x: 15, y: 8.3), controlPoint1: CGPoint(x: 16, y: 8.65), controlPoint2: CGPoint(x: 15.65, y: 8.3))
            upper.line(to: CGPoint(x: 13.6, y: 8.3))
            upper.line(to: CGPoint(x: 13.6, y: 10.7))
            upper.close()
            upper.transform(using: shear)
            upper.fill()
            let lower = NSBezierPath(roundedRect: NSRect(x: 3.8, y: 1.8, width: 8.6, height: 7.6), xRadius: 0.95, yRadius: 0.95)
            lower.transform(using: shear)
            lower.fill()
            return true
        }
        image.isTemplate = true
        image.accessibilityDescription = "窗跃"
        return image
    }
}
