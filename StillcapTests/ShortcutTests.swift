import Carbon.HIToolbox
import Testing
@testable import Stillcap

@MainActor
struct ShortcutTests {
    @Test func 快捷键展示文本和合法性校验() {
        #expect(KeyCombo.optionA.displayString == "⌥A")
        #expect(KeyCombo.optionQ.displayString == "⌥Q")
        #expect(KeyCombo.shiftCommand4.displayString == "⇧⌘4")
        #expect(KeyCombo.controlShiftCommand4.displayString == "⌃⇧⌘4")

        #expect(KeyCombo.optionA.isValidForGlobalShortcut)
        // 单按字母或只加 Shift 不允许作为全局快捷键
        #expect(!KeyCombo(keyCode: UInt32(kVK_ANSI_A), modifiers: []).isValidForGlobalShortcut)
        #expect(!KeyCombo(keyCode: UInt32(kVK_ANSI_A), modifiers: .shift).isValidForGlobalShortcut)
        // 单独修饰键不合法
        #expect(!KeyCombo(keyCode: UInt32(kVK_Command), modifiers: .command).isValidForGlobalShortcut)
        // 功能键允许单独作为全局快捷键
        #expect(KeyCombo(keyCode: UInt32(kVK_F5), modifiers: []).isValidForGlobalShortcut)
    }

    @Test func 检测系统截图快捷键冲突_区分启用与关闭() {
        let detector = SystemShortcutConflictDetector {
            [
                SystemHotKeyEntry(combo: .shiftCommand4, isEnabled: true),
                SystemHotKeyEntry(combo: .shiftCommand3, isEnabled: false),
                SystemHotKeyEntry(combo: KeyCombo(keyCode: UInt32(kVK_Space), modifiers: .command), isEnabled: true),
            ]
        }

        // ⌥A、⌥Q 不冲突
        #expect(detector.systemConflict(for: .optionA) == nil)
        #expect(detector.systemConflict(for: .optionQ) == nil)

        // ⇧⌘4 已启用 -> 报系统截图冲突
        #expect(detector.systemConflict(for: .shiftCommand4) == .systemScreenshot(name: "将所选区域图片存储为文件"))

        // ⇧⌘3 已被用户关掉 -> 不误报冲突
        #expect(detector.systemConflict(for: .shiftCommand3) == nil)

        // ⌘Space（聚焦搜索等其他系统快捷键）-> 报其他系统冲突
        #expect(detector.systemConflict(for: KeyCombo(keyCode: UInt32(kVK_Space), modifiers: .command)) == .systemOther)
    }

    @Test func 检测应用内快捷键重复冲突() {
        let detector = SystemShortcutConflictDetector { [] }
        let shortcuts: [ShortcutAction: KeyCombo] = [
            .captureArea: .optionA,
            .captureOCR: .optionA,
        ]

        let areaConflicts = detector.conflicts(for: .captureArea, combo: .optionA, allShortcuts: shortcuts)
        #expect(areaConflicts == [.appDuplicate(otherAction: .captureOCR)])
    }

    @Test func 全局热键注册_暂停_恢复与触发回调() {
        @MainActor
        final class FakeBackend {
            var handler: (@MainActor (UInt32) -> Void)?
            var active: [UInt32: KeyCombo] = [:]
            var unregisterAllCount = 0

            var backend: GlobalHotKeyCenter.Backend {
                .init(
                    installHandler: { h in self.handler = h; return true },
                    register: { id, combo in self.active[id] = combo; return true },
                    unregister: { id in self.active.removeValue(forKey: id) },
                    unregisterAll: { self.unregisterAllCount += 1; self.active.removeAll() }
                )
            }
        }

        let fake = FakeBackend()
        let center = GlobalHotKeyCenter(backend: fake.backend)
        var triggered: [ShortcutAction] = []
        center.onTrigger = { triggered.append($0) }

        center.sync(with: [
            .captureArea: .optionA,
            .captureOCR: .optionQ,
        ])
        #expect(center.registeredShortcuts[.captureArea] == .optionA)
        #expect(center.registeredShortcuts[.captureOCR] == .optionQ)
        #expect(center.failedActions.isEmpty)

        // 模拟按下 ⌥A
        fake.handler?(ShortcutAction.captureArea.hotKeyID)
        #expect(triggered == [.captureArea])

        // 录制时暂停 -> 系统热键临时全部注销，按键不触发
        center.isSuspended = true
        #expect(fake.active.isEmpty)
        fake.handler?(ShortcutAction.captureOCR.hotKeyID)
        #expect(triggered == [.captureArea])

        // 录制结束恢复 -> 自动重新注册并恢复响应
        center.isSuspended = false
        #expect(fake.active.count == 2)
        fake.handler?(ShortcutAction.captureOCR.hotKeyID)
        #expect(triggered == [.captureArea, .captureOCR])
    }
}
