import AppKit
import Carbon.HIToolbox
import Foundation
import SwiftUI

/// 全局快捷键支持的修饰键集合（⌃⌥⇧⌘）。
struct KeyModifiers: OptionSet, Codable, Hashable, Sendable {
    let rawValue: UInt8

    static let control = KeyModifiers(rawValue: 1 << 0)
    static let option  = KeyModifiers(rawValue: 1 << 1)
    static let shift   = KeyModifiers(rawValue: 1 << 2)
    static let command = KeyModifiers(rawValue: 1 << 3)

    /// 是否包含至少一个主修饰键（⌘、⌥ 或 ⌃）。
    /// 只按 Shift 加字母会和正常输入大写字母冲突，不能作为全局快捷键。
    var hasPrimaryModifier: Bool {
        !isDisjoint(with: [.command, .option, .control])
    }

    init(rawValue: UInt8) {
        self.rawValue = rawValue
    }

    init(eventFlags: NSEvent.ModifierFlags) {
        var result: KeyModifiers = []
        if eventFlags.contains(.control) { result.insert(.control) }
        if eventFlags.contains(.option)  { result.insert(.option) }
        if eventFlags.contains(.shift)   { result.insert(.shift) }
        if eventFlags.contains(.command) { result.insert(.command) }
        self = result
    }

    init(carbonFlags: UInt32) {
        var result: KeyModifiers = []
        if (carbonFlags & UInt32(controlKey)) != 0 { result.insert(.control) }
        if (carbonFlags & UInt32(optionKey))  != 0 { result.insert(.option) }
        if (carbonFlags & UInt32(shiftKey))   != 0 { result.insert(.shift) }
        if (carbonFlags & UInt32(cmdKey))     != 0 { result.insert(.command) }
        self = result
    }

    /// Carbon 热键注册与系统快捷键比对使用的位掩码。
    var carbonFlags: UInt32 {
        var flags: UInt32 = 0
        if contains(.control) { flags |= UInt32(controlKey) }
        if contains(.option)  { flags |= UInt32(optionKey) }
        if contains(.shift)   { flags |= UInt32(shiftKey) }
        if contains(.command) { flags |= UInt32(cmdKey) }
        return flags
    }

    var swiftUIEventModifiers: SwiftUI.EventModifiers {
        var result: SwiftUI.EventModifiers = []
        if contains(.control) { result.insert(.control) }
        if contains(.option)  { result.insert(.option) }
        if contains(.shift)   { result.insert(.shift) }
        if contains(.command) { result.insert(.command) }
        return result
    }

    /// 按苹果规范顺序（⌃⌥⇧⌘）拼接修饰键符号。
    var displaySymbols: String {
        var result = ""
        if contains(.control) { result += "⌃" }
        if contains(.option)  { result += "⌥" }
        if contains(.shift)   { result += "⇧" }
        if contains(.command) { result += "⌘" }
        return result
    }
}

/// 一组快捷键（虚拟键码 + 修饰键）。
struct KeyCombo: Codable, Hashable, Sendable {
    let keyCode: UInt32
    let modifiers: KeyModifiers

    // MARK: - 常用预设

    static let optionA = KeyCombo(keyCode: UInt32(kVK_ANSI_A), modifiers: .option)
    static let optionQ = KeyCombo(keyCode: UInt32(kVK_ANSI_Q), modifiers: .option)

    // macOS 系统自带截图快捷键，用于冲突检测与测试
    static let shiftCommand3        = KeyCombo(keyCode: UInt32(kVK_ANSI_3), modifiers: [.shift, .command])
    static let controlShiftCommand3 = KeyCombo(keyCode: UInt32(kVK_ANSI_3), modifiers: [.control, .shift, .command])
    static let shiftCommand4        = KeyCombo(keyCode: UInt32(kVK_ANSI_4), modifiers: [.shift, .command])
    static let controlShiftCommand4 = KeyCombo(keyCode: UInt32(kVK_ANSI_4), modifiers: [.control, .shift, .command])
    static let shiftCommand5        = KeyCombo(keyCode: UInt32(kVK_ANSI_5), modifiers: [.shift, .command])

    // MARK: - 合法性校验

    /// 是否允许作为全局快捷键：不能只是单独的修饰键；非功能键必须至少带 ⌘、⌥ 或 ⌃。
    var isValidForGlobalShortcut: Bool {
        guard !Self.modifierOnlyKeyCodes.contains(keyCode) else { return false }
        if Self.functionKeyNames[keyCode] != nil {
            return true
        }
        return modifiers.hasPrimaryModifier
    }

    /// 是否是 Esc 键（录制时按 Esc 表示取消）。
    var isEscape: Bool {
        keyCode == UInt32(kVK_Escape)
    }

    /// 是否是退格或向前删除键（录制时不带修饰键按删除表示清除快捷键）。
    var isDeleteWithoutModifiers: Bool {
        modifiers.isEmpty && (keyCode == UInt32(kVK_Delete) || keyCode == UInt32(kVK_ForwardDelete))
    }

    // MARK: - 展示与菜单栏映射

    var displayString: String {
        modifiers.displaySymbols + keyDisplayName
    }

    /// 主按键的可读名称（例如 `A`、`4`、`␣`、`F5`）。
    var keyDisplayName: String {
        if let special = Self.specialKeyNames[keyCode] {
            return special
        }
        if let fn = Self.functionKeyNames[keyCode] {
            return fn
        }
        if let translated = Self.translateKeyCodeWithASCIILayout(keyCode), !translated.isEmpty {
            return translated.uppercased()
        }
        if let fallback = Self.ansiKeyNames[keyCode] {
            return fallback
        }
        return "Key \(keyCode)"
    }

    /// 用于 SwiftUI 菜单项展示快捷键（仅在能准确映射为单字符或常用特殊键时返回）。
    var swiftUIKeyEquivalent: KeyEquivalent? {
        switch Int(keyCode) {
        case kVK_Space: return .space
        case kVK_Return: return .return
        case kVK_Tab: return .tab
        case kVK_Delete: return .delete
        case kVK_ForwardDelete: return .deleteForward
        case kVK_Escape: return .escape
        case kVK_UpArrow: return .upArrow
        case kVK_DownArrow: return .downArrow
        case kVK_LeftArrow: return .leftArrow
        case kVK_RightArrow: return .rightArrow
        default:
            let name = keyDisplayName.lowercased()
            if name.count == 1, let ch = name.first {
                return KeyEquivalent(ch)
            }
            return nil
        }
    }

    // MARK: - 键码表

    private static let modifierOnlyKeyCodes: Set<UInt32> = [
        UInt32(kVK_Command),
        UInt32(kVK_RightCommand),
        UInt32(kVK_Shift),
        UInt32(kVK_RightShift),
        UInt32(kVK_Option),
        UInt32(kVK_RightOption),
        UInt32(kVK_Control),
        UInt32(kVK_RightControl),
        UInt32(kVK_CapsLock),
        UInt32(kVK_Function),
    ]

    private static let specialKeyNames: [UInt32: String] = [
        UInt32(kVK_Return): "↩",
        UInt32(kVK_ANSI_KeypadEnter): "⌤",
        UInt32(kVK_Tab): "⇥",
        UInt32(kVK_Space): "␣",
        UInt32(kVK_Delete): "⌫",
        UInt32(kVK_ForwardDelete): "⌦",
        UInt32(kVK_Escape): "⎋",
        UInt32(kVK_LeftArrow): "←",
        UInt32(kVK_RightArrow): "→",
        UInt32(kVK_UpArrow): "↑",
        UInt32(kVK_DownArrow): "↓",
        UInt32(kVK_Home): "↖",
        UInt32(kVK_End): "↘",
        UInt32(kVK_PageUp): "⇞",
        UInt32(kVK_PageDown): "⇟",
    ]

    private static let functionKeyNames: [UInt32: String] = [
        UInt32(kVK_F1): "F1",   UInt32(kVK_F2): "F2",   UInt32(kVK_F3): "F3",   UInt32(kVK_F4): "F4",
        UInt32(kVK_F5): "F5",   UInt32(kVK_F6): "F6",   UInt32(kVK_F7): "F7",   UInt32(kVK_F8): "F8",
        UInt32(kVK_F9): "F9",   UInt32(kVK_F10): "F10", UInt32(kVK_F11): "F11", UInt32(kVK_F12): "F12",
        UInt32(kVK_F13): "F13", UInt32(kVK_F14): "F14", UInt32(kVK_F15): "F15", UInt32(kVK_F16): "F16",
        UInt32(kVK_F17): "F17", UInt32(kVK_F18): "F18", UInt32(kVK_F19): "F19", UInt32(kVK_F20): "F20",
    ]

    private static let ansiKeyNames: [UInt32: String] = [
        UInt32(kVK_ANSI_A): "A", UInt32(kVK_ANSI_B): "B", UInt32(kVK_ANSI_C): "C", UInt32(kVK_ANSI_D): "D",
        UInt32(kVK_ANSI_E): "E", UInt32(kVK_ANSI_F): "F", UInt32(kVK_ANSI_G): "G", UInt32(kVK_ANSI_H): "H",
        UInt32(kVK_ANSI_I): "I", UInt32(kVK_ANSI_J): "J", UInt32(kVK_ANSI_K): "K", UInt32(kVK_ANSI_L): "L",
        UInt32(kVK_ANSI_M): "M", UInt32(kVK_ANSI_N): "N", UInt32(kVK_ANSI_O): "O", UInt32(kVK_ANSI_P): "P",
        UInt32(kVK_ANSI_Q): "Q", UInt32(kVK_ANSI_R): "R", UInt32(kVK_ANSI_S): "S", UInt32(kVK_ANSI_T): "T",
        UInt32(kVK_ANSI_U): "U", UInt32(kVK_ANSI_V): "V", UInt32(kVK_ANSI_W): "W", UInt32(kVK_ANSI_X): "X",
        UInt32(kVK_ANSI_Y): "Y", UInt32(kVK_ANSI_Z): "Z",
        UInt32(kVK_ANSI_0): "0", UInt32(kVK_ANSI_1): "1", UInt32(kVK_ANSI_2): "2", UInt32(kVK_ANSI_3): "3",
        UInt32(kVK_ANSI_4): "4", UInt32(kVK_ANSI_5): "5", UInt32(kVK_ANSI_6): "6", UInt32(kVK_ANSI_7): "7",
        UInt32(kVK_ANSI_8): "8", UInt32(kVK_ANSI_9): "9",
        UInt32(kVK_ANSI_Minus): "-", UInt32(kVK_ANSI_Equal): "=",
        UInt32(kVK_ANSI_LeftBracket): "[", UInt32(kVK_ANSI_RightBracket): "]",
        UInt32(kVK_ANSI_Backslash): "\\", UInt32(kVK_ANSI_Semicolon): ";",
        UInt32(kVK_ANSI_Quote): "'", UInt32(kVK_ANSI_Comma): ",",
        UInt32(kVK_ANSI_Period): ".", UInt32(kVK_ANSI_Slash): "/",
        UInt32(kVK_ANSI_Grave): "`",
    ]

    /// 用当前可输入 ASCII 的键盘布局将键码转成字符，避免在中文输入法下显示异常。
    private static func translateKeyCodeWithASCIILayout(_ keyCode: UInt32) -> String? {
        guard let source = TISCopyCurrentASCIICapableKeyboardLayoutInputSource()?.takeRetainedValue(),
              let rawPtr = TISGetInputSourceProperty(source, kTISPropertyUnicodeKeyLayoutData) else {
            return nil
        }

        let layoutData = Unmanaged<CFData>.fromOpaque(rawPtr).takeUnretainedValue() as Data
        var deadKeyState: UInt32 = 0
        var chars = [UniChar](repeating: 0, count: 4)
        var length = 0

        let status = layoutData.withUnsafeBytes { buffer -> OSStatus in
            guard let ptr = buffer.baseAddress?.assumingMemoryBound(to: UCKeyboardLayout.self) else {
                return OSStatus(paramErr)
            }
            return UCKeyTranslate(
                ptr,
                UInt16(keyCode),
                UInt16(kUCKeyActionDisplay),
                0,
                UInt32(LMGetKbdType()),
                OptionBits(kUCKeyTranslateNoDeadKeysBit),
                &deadKeyState,
                chars.count,
                &length,
                &chars
            )
        }

        guard status == noErr, length > 0 else { return nil }
        let string = String(utf16CodeUnits: chars, count: length).trimmingCharacters(in: .whitespacesAndNewlines)
        return string.isEmpty ? nil : string
    }
}
