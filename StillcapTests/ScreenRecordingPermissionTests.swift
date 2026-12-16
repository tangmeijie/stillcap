import Foundation
import Testing
@testable import Stillcap

/// 用假的系统接口测试授权流程，不会真的弹窗或打开系统设置。
@MainActor
struct ScreenRecordingPermissionTests {
    /// 记录系统接口被调用了几次
    @MainActor
    final class FakeSystem {
        var granted = false
        var requestCount = 0
        var openSettingsCount = 0

        var system: ScreenRecordingPermission.System {
            .init(
                preflight: { self.granted },
                request: { self.requestCount += 1; return self.granted },
                openSettings: { self.openSettingsCount += 1 }
            )
        }
    }

    /// 每个测试用独立的 UserDefaults，互不影响，也不碰 App 真正的设置
    private func makeDefaults() -> UserDefaults {
        UserDefaults(suiteName: "ScreenRecordingPermissionTests-\(UUID().uuidString)")!
    }

    @Test func 启动时读取当前权限() {
        let fake = FakeSystem()
        fake.granted = true
        let permission = ScreenRecordingPermission(system: fake.system, defaults: makeDefaults())
        #expect(permission.isGranted)
    }

    @Test func 第一次让系统弹窗_之后打开系统设置() {
        let fake = FakeSystem()
        let defaults = makeDefaults()
        let permission = ScreenRecordingPermission(system: fake.system, defaults: defaults)

        permission.requestAccess()
        #expect(fake.requestCount == 1)
        #expect(fake.openSettingsCount == 0)

        permission.requestAccess()
        #expect(fake.requestCount == 1)
        #expect(fake.openSettingsCount == 1)

        // 重新启动后，系统不会再弹窗，仍然直接打开系统设置
        let afterRelaunch = ScreenRecordingPermission(system: fake.system, defaults: defaults)
        afterRelaunch.requestAccess()
        #expect(fake.requestCount == 1)
        #expect(fake.openSettingsCount == 2)
    }

    @Test func 已有权限时什么也不做() {
        let fake = FakeSystem()
        fake.granted = true
        let permission = ScreenRecordingPermission(system: fake.system, defaults: makeDefaults())

        permission.requestAccess()
        #expect(fake.requestCount == 0)
        #expect(fake.openSettingsCount == 0)
    }

    @Test func 重新检查时更新状态() {
        let fake = FakeSystem()
        let permission = ScreenRecordingPermission(system: fake.system, defaults: makeDefaults())
        #expect(!permission.isGranted)

        fake.granted = true
        permission.refresh()
        #expect(permission.isGranted)
    }
}
