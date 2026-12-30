import AppKit
import Foundation
import OSLog
import SwiftUI

/// 协调快捷键触发、权限检查与界面反馈。
final class AppActionCoordinator {
    let permission: ScreenRecordingPermission
    let settings: AppSettings
    let hotKeyCenter: GlobalHotKeyCenter

    private let onRequirePermission: () -> Void
    private let onPerformAction: (ShortcutAction, KeyCombo?) -> Void

    init(
        permission: ScreenRecordingPermission,
        settings: AppSettings,
        hotKeyCenter: GlobalHotKeyCenter,
        onRequirePermission: @escaping () -> Void,
        onPerformAction: @escaping (ShortcutAction, KeyCombo?) -> Void
    ) {
        self.permission = permission
        self.settings = settings
        self.hotKeyCenter = hotKeyCenter
        self.onRequirePermission = onRequirePermission
        self.onPerformAction = onPerformAction

        settings.onShortcutsDidChange = { [weak hotKeyCenter] shortcuts in
            hotKeyCenter?.sync(with: shortcuts)
        }
        hotKeyCenter.onTrigger = { [weak self] action in
            self?.trigger(action)
        }
    }

    /// 启动全局热键监听（单元测试时不调用，避免向系统注册热键）。
    func start() {
        hotKeyCenter.sync(with: settings.shortcuts)
    }

    func trigger(_ action: ShortcutAction) {
        permission.refresh()
        guard permission.isGranted else {
            Log.shortcuts.info("触发「\(action.title, privacy: .public)」，但尚未授权屏幕录制，打开授权引导")
            onRequirePermission()
            return
        }

        let combo = settings.shortcut(for: action)
        Log.shortcuts.info("执行操作：\(action.title, privacy: .public)")
        onPerformAction(action, combo)
    }
}
