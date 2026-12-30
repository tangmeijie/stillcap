import SwiftUI

/// 菜单栏图标点开后的菜单（SYS-01）。
struct MenuBarContent: View {
    @Environment(ScreenRecordingPermission.self) private var permission
    @Environment(AppSettings.self) private var settings
    @Environment(\.openWindow) private var openWindow
    @Environment(\.openSettings) private var openSettings

    let onTriggerAction: (ShortcutAction) -> Void

    var body: some View {
        if !permission.isGranted {
            Button("授权屏幕录制…", systemImage: "exclamationmark.triangle") {
                openWindow(id: PermissionGuideView.windowID)
                NSApp.activate()
            }
            Divider()
        }

        ForEach(ShortcutAction.allCases) { action in
            shortcutMenuButton(for: action)
        }

        Divider()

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

    @ViewBuilder
    private func shortcutMenuButton(for action: ShortcutAction) -> some View {
        let combo = settings.shortcut(for: action)
        if let combo, let keyEquivalent = combo.swiftUIKeyEquivalent {
            Button(action.title, systemImage: action.systemImage) {
                onTriggerAction(action)
            }
            .keyboardShortcut(keyEquivalent, modifiers: combo.modifiers.swiftUIEventModifiers)
        } else {
            Button(action.title, systemImage: action.systemImage) {
                onTriggerAction(action)
            }
        }
    }
}
