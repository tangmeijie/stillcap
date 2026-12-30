import AppKit
import SwiftUI

/// Stillcap 的入口。
///
/// 常驻菜单栏，不显示程序坞图标（Info.plist 的 LSUIElement，在 Config/App.xcconfig 里设置）。
@main
struct StillcapApp: App {
    /// 全局只建一个。SwiftUI 可能不止一次创建 App 结构，放在静态属性里可以避免重复创建。
    private static let permission = ScreenRecordingPermission()
    private static let settings = AppSettings()
    private static let hotKeyCenter = GlobalHotKeyCenter()
    private static let actionHUD = ActionHUD()
    private static var fallbackPermissionWindow: NSWindow?

    private static let coordinator = AppActionCoordinator(
        permission: permission,
        settings: settings,
        hotKeyCenter: hotKeyCenter,
        onRequirePermission: { StillcapApp.presentPermissionGuide() },
        onPerformAction: { action, combo in
            StillcapApp.actionHUD.show(action: action, combo: combo)
        }
    )

    /// 单元测试会启动真的 App，这时不弹授权窗口，也不向系统注册全局热键
    private static let isRunningTests = ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil

    private static var didStart = false

    init() {
        Self.permission.startObservingAppSwitches()
        if !Self.isRunningTests, !Self.didStart {
            Self.didStart = true
            Self.coordinator.start()
        }
    }

    var body: some Scene {
        MenuBarExtra("Stillcap", systemImage: "camera.viewfinder") {
            MenuBarContent { action in
                Self.coordinator.trigger(action)
            }
            .environment(Self.permission)
            .environment(Self.settings)
        }

        Window("授权屏幕录制", id: PermissionGuideView.windowID) {
            PermissionGuideView()
                .environment(Self.permission)
        }
        .windowResizability(.contentSize)
        .restorationBehavior(.disabled)
        // 没有权限时，启动后自动出现；跑测试时不弹
        .defaultLaunchBehavior(Self.permission.isGranted || Self.isRunningTests ? .suppressed : .presented)

        Settings {
            SettingsView()
                .environment(Self.settings)
                .environment(Self.hotKeyCenter)
        }
        .windowResizability(.contentSize)
    }

    /// 快捷键在未授权时触发：若 SwiftUI 授权窗口已存在则置前，否则用系统窗口展示同一份引导视图。
    private static func presentPermissionGuide() {
        NSApp.activate()
        if let existing = NSApp.windows.first(where: { $0.title == "授权屏幕录制" }) {
            existing.makeKeyAndOrderFront(nil)
            return
        }

        if let window = fallbackPermissionWindow {
            window.makeKeyAndOrderFront(nil)
            return
        }

        let host = NSHostingController(
            rootView: PermissionGuideView().environment(permission)
        )
        let window = NSWindow(contentViewController: host)
        window.title = "授权屏幕录制"
        window.styleMask = [.titled, .closable]
        window.center()
        window.isReleasedWhenClosed = false
        window.makeKeyAndOrderFront(nil)
        fallbackPermissionWindow = window
    }
}
