import Foundation
import Testing
@testable import Stillcap

@MainActor
struct AppSettingsTests {
    private func makeDefaults() -> UserDefaults {
        UserDefaults(suiteName: "AppSettingsTests-\(UUID().uuidString)")!
    }

    @Test func 初始默认值符合预期() {
        let desktop = URL(fileURLWithPath: "/tmp/stillcap-desktop", isDirectory: true)
        let settings = AppSettings(defaults: makeDefaults(), defaultSaveDirectory: desktop)

        #expect(settings.afterCaptureAction == .showToolbar)
        #expect(settings.saveDirectoryURL == desktop)
        #expect(settings.fileNamePrefix == "Stillcap")
        #expect(settings.fileNameDateFormat == .dottedSpace)
        #expect(settings.shortcut(for: .captureArea) == .optionA)
        #expect(settings.shortcut(for: .captureOCR) == .optionQ)
        #expect(settings.isUsingDefaultShortcuts)
    }

    @Test func 修改设置后重新加载仍保留() {
        let defaults = makeDefaults()
        let desktop = URL(fileURLWithPath: "/tmp/stillcap-desktop", isDirectory: true)
        let customDir = URL(fileURLWithPath: "/tmp/stillcap-custom", isDirectory: true)

        let first = AppSettings(defaults: defaults, defaultSaveDirectory: desktop)
        first.afterCaptureAction = .copyToClipboard
        first.saveDirectoryURL = customDir
        first.fileNamePrefix = "Screen"
        first.fileNameDateFormat = .compactDash
        first.setShortcut(.shiftCommand4, for: .captureArea)
        first.setShortcut(nil, for: .captureOCR)

        // 重新启动 App 后再次读取
        let reloaded = AppSettings(defaults: defaults, defaultSaveDirectory: desktop)
        #expect(reloaded.afterCaptureAction == .copyToClipboard)
        #expect(reloaded.saveDirectoryURL == customDir)
        #expect(reloaded.fileNamePrefix == "Screen")
        #expect(reloaded.fileNameDateFormat == .compactDash)
        #expect(reloaded.shortcut(for: .captureArea) == .shiftCommand4)
        // 用户明确清空快捷键后，重启不能回退成默认
        #expect(reloaded.shortcut(for: .captureOCR) == nil)
        #expect(!reloaded.isUsingDefaultShortcuts)
    }

    @Test func 恢复默认快捷键会清除自定义并通知监听者() {
        let defaults = makeDefaults()
        let settings = AppSettings(defaults: defaults)
        var callbackCount = 0
        settings.onShortcutsDidChange = { _ in callbackCount += 1 }

        settings.setShortcut(nil, for: .captureArea)
        #expect(callbackCount == 1)
        #expect(settings.shortcut(for: .captureArea) == nil)

        settings.resetShortcuts()
        #expect(callbackCount == 2)
        #expect(settings.shortcut(for: .captureArea) == .optionA)
        #expect(settings.shortcut(for: .captureOCR) == .optionQ)
        #expect(settings.isUsingDefaultShortcuts)
    }

    @Test func 文件命名格式和非法字符过滤() {
        let settings = AppSettings(defaults: makeDefaults())
        var components = DateComponents()
        components.year = 2026
        components.month = 12
        components.day = 31
        components.hour = 14
        components.minute = 30
        components.second = 5
        let utc = TimeZone(secondsFromGMT: 0)!
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = utc
        let date = calendar.date(from: components)!

        #expect(settings.makeFileName(at: date, timeZone: utc) == "Stillcap 2026-12-31 14.30.05.png")

        settings.fileNamePrefix = "  My/Shot:01  "
        settings.fileNameDateFormat = .compactDash
        #expect(settings.makeFileName(at: date, timeZone: utc) == "MyShot01-20261231-143005.png")

        settings.fileNamePrefix = " / : "
        settings.fileNameDateFormat = .underscoreISO
        #expect(settings.makeFileName(at: date, timeZone: utc) == "2026-12-31_14-30-05.png")
    }
}
