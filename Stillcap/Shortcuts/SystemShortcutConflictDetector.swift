import AppKit
import Carbon.HIToolbox
import Foundation

/// 快捷键冲突的类型。
enum ShortcutConflict: Equatable, Hashable, Sendable {
    /// 与 macOS 系统自带截图快捷键冲突（且该系统快捷键当前处于启用状态）。
    case systemScreenshot(name: String)
    /// 与其他已启用的 macOS 系统快捷键冲突。
    case systemOther
    /// 与 Stillcap 内部另一个操作设置了相同的快捷键。
    case appDuplicate(otherAction: ShortcutAction)

    var isSystemConflict: Bool {
        switch self {
        case .systemScreenshot, .systemOther: true
        case .appDuplicate: false
        }
    }

    var message: String {
        switch self {
        case .systemScreenshot(let name):
            return "与系统截图快捷键「\(name)」冲突，按键可能被系统抢先响应。可换一个组合，或到系统设置里关闭系统自带快捷键。"
        case .systemOther:
            return "与当前已启用的 macOS 系统快捷键冲突，按键可能无法触发。"
        case .appDuplicate(let otherAction):
            return "与「\(otherAction.title)」的快捷键重复，请改成不同的组合。"
        }
    }
}

/// 从系统查询到的单条全局快捷键记录。
struct SystemHotKeyEntry: Equatable, Sendable {
    let combo: KeyCombo
    let isEnabled: Bool
}

/// 检查快捷键是否与 macOS 系统快捷键或应用内其他快捷键冲突（SYS-03）。
struct SystemShortcutConflictDetector {
    /// 读取系统快捷键的接口。测试时替换为假数据，不依赖本机系统设置。
    var fetchSystemHotKeys: @MainActor () -> [SystemHotKeyEntry]

    init(fetchSystemHotKeys: @escaping @MainActor () -> [SystemHotKeyEntry] = { SystemShortcutConflictDetector.liveSystemHotKeys() }) {
        self.fetchSystemHotKeys = fetchSystemHotKeys
    }

    /// 检查给定快捷键是否与当前已启用的系统快捷键冲突。
    func systemConflict(for combo: KeyCombo) -> ShortcutConflict? {
        let enabledCombos = Set(fetchSystemHotKeys().filter(\.isEnabled).map(\.combo))
        guard enabledCombos.contains(combo) else { return nil }

        if let screenshotName = Self.knownSystemScreenshotNames[combo] {
            return .systemScreenshot(name: screenshotName)
        }
        return .systemOther
    }

    /// 检查某个操作当前快捷键的全部冲突（应用内重复 + 系统冲突）。
    func conflicts(
        for action: ShortcutAction,
        combo: KeyCombo?,
        allShortcuts: [ShortcutAction: KeyCombo]
    ) -> [ShortcutConflict] {
        guard let combo else { return [] }
        var results: [ShortcutConflict] = []

        for other in ShortcutAction.allCases where other != action {
            if allShortcuts[other] == combo {
                results.append(.appDuplicate(otherAction: other))
            }
        }

        if let sysConflict = systemConflict(for: combo) {
            results.append(sysConflict)
        }

        return results
    }

    /// 打开系统设置 → 键盘（方便用户关闭冲突的系统截图快捷键）。
    static func openSystemKeyboardSettings() {
        let candidates = [
            "x-apple.systempreferences:com.apple.Keyboard-Settings.extension",
            "x-apple.systempreferences:com.apple.preference.keyboard?Shortcuts",
        ]
        for raw in candidates {
            if let url = URL(string: raw), NSWorkspace.shared.open(url) {
                return
            }
        }
    }

    /// 通过 Carbon `CopySymbolicHotKeys` 获取 macOS 当前全部系统快捷键（含默认启用的条目）。
    static func liveSystemHotKeys() -> [SystemHotKeyEntry] {
        var unmanaged: Unmanaged<CFArray>?
        guard CopySymbolicHotKeys(&unmanaged) == noErr,
              let list = unmanaged?.takeRetainedValue() as? [[String: Any]] else {
            return []
        }

        let relevantModifierMask = UInt32(cmdKey | shiftKey | optionKey | controlKey)
        return list.compactMap { item in
            guard let enabled = item[kHISymbolicHotKeyEnabled] as? Bool,
                  let code = item[kHISymbolicHotKeyCode] as? Int, code >= 0,
                  let rawModifiers = item[kHISymbolicHotKeyModifiers] as? Int, rawModifiers >= 0 else {
                return nil
            }
            let masked = UInt32(rawModifiers) & relevantModifierMask
            let combo = KeyCombo(keyCode: UInt32(code), modifiers: KeyModifiers(carbonFlags: masked))
            return SystemHotKeyEntry(combo: combo, isEnabled: enabled)
        }
    }

    /// macOS 默认的系统截图快捷键对照表，用于在冲突提示里直接点出名称。
    private static let knownSystemScreenshotNames: [KeyCombo: String] = [
        .shiftCommand3: "将屏幕图片存储为文件",
        .controlShiftCommand3: "将屏幕图片拷贝到剪贴板",
        .shiftCommand4: "将所选区域图片存储为文件",
        .controlShiftCommand4: "将所选区域图片拷贝到剪贴板",
        .shiftCommand5: "截屏和录制选项",
    ]
}
