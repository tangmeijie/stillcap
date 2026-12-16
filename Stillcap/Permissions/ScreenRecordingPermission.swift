import AppKit
import CoreGraphics
import Observation
import OSLog

/// 屏幕录制权限（系统设置 → 隐私与安全性 → 录屏与系统录音）。
///
/// 只在有事发生时检查：启动时、用户切换回某个 App 时、用户点按钮时。
/// 空闲时不定时轮询（SYS-06）。
@Observable
final class ScreenRecordingPermission {
    /// 用到的系统接口。测试时换成假的，不用真的弹窗。
    struct System {
        /// 只查询，不弹窗
        var preflight: () -> Bool
        /// 让系统弹出授权框，并把 Stillcap 加进系统设置的列表。系统只会弹一次，之后再调用不会有反应。
        var request: () -> Bool
        /// 打开系统设置的「录屏与系统录音」页面
        var openSettings: () -> Void

        static let live = System(
            preflight: { CGPreflightScreenCaptureAccess() },
            request: { CGRequestScreenCaptureAccess() },
            openSettings: {
                if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_ScreenCapture") {
                    NSWorkspace.shared.open(url)
                }
            }
        )
    }

    private(set) var isGranted: Bool

    private let system: System
    private let defaults: UserDefaults
    private var activationObserver: NSObjectProtocol?

    private static let requestedKey = "didRequestScreenRecordingAccess"

    init(system: System = .live, defaults: UserDefaults = .standard) {
        self.system = system
        self.defaults = defaults
        isGranted = system.preflight()
        Log.permission.info("启动时屏幕录制权限：\(self.isGranted ? "已授权" : "未授权", privacy: .public)")
    }

    func refresh() {
        let granted = system.preflight()
        if granted != isGranted { isGranted = granted }
    }

    /// 用户点「打开系统设置」时调用。
    ///
    /// 第一次让系统自己弹授权框（框里也有「打开系统设置」按钮）；
    /// 系统不会再弹第二次，所以之后直接打开系统设置对应的页面。
    func requestAccess() {
        refresh()
        guard !isGranted else { return }

        if !defaults.bool(forKey: Self.requestedKey) {
            defaults.set(true, forKey: Self.requestedKey)
            isGranted = system.request()
        } else {
            system.openSettings()
        }
    }

    /// 用户从系统设置切回来时重新检查。监听的是系统的「切换 App」通知，不是定时器。
    func startObservingAppSwitches() {
        guard activationObserver == nil else { return }
        activationObserver = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didActivateApplicationNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.refresh() }
        }
    }
}
