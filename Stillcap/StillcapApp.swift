import SwiftUI

/// Stillcap 的入口。
///
/// 常驻菜单栏，不显示程序坞图标（Info.plist 的 LSUIElement，在 Config/App.xcconfig 里设置）。
@main
struct StillcapApp: App {
    /// 全局只建一个。SwiftUI 可能不止一次创建 App 结构，放在静态属性里可以避免重复创建。
    private static let permission = ScreenRecordingPermission()
    private var permission: ScreenRecordingPermission { Self.permission }

    init() {
        Self.permission.startObservingAppSwitches()
    }

    /// 单元测试会启动真的 App，这时不弹授权窗口
    private static let isRunningTests = ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil

    var body: some Scene {
        MenuBarExtra("Stillcap", systemImage: "camera.viewfinder") {
            MenuBarContent()
                .environment(permission)
        }

        Window("授权屏幕录制", id: PermissionGuideView.windowID) {
            PermissionGuideView()
                .environment(permission)
        }
        .windowResizability(.contentSize)
        .restorationBehavior(.disabled)
        // 没有权限时，启动后自动出现；跑测试时不弹
        .defaultLaunchBehavior(permission.isGranted || Self.isRunningTests ? .suppressed : .presented)

        Settings {
            Text("设置项在 #7 里加入")
                .padding(40)
        }
    }
}
