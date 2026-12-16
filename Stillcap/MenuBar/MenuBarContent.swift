import SwiftUI

/// 菜单栏图标点开后的菜单（SYS-01）。截图等功能从 M1 起陆续加进来。
struct MenuBarContent: View {
    @Environment(ScreenRecordingPermission.self) private var permission
    @Environment(\.openWindow) private var openWindow
    @Environment(\.openSettings) private var openSettings

    var body: some View {
        if !permission.isGranted {
            Button("授权屏幕录制…", systemImage: "exclamationmark.triangle") {
                openWindow(id: PermissionGuideView.windowID)
                NSApp.activate()
            }
            Divider()
        }

        Button("设置…") {
            openSettings()
            NSApp.activate()
        }
        .keyboardShortcut(",")

        Button("关于 Stillcap") {
            NSApp.activate()
            NSApp.orderFrontStandardAboutPanel(nil)
        }

        Divider()

        Button("退出 Stillcap") { NSApp.terminate(nil) }
            .keyboardShortcut("q")
    }
}
