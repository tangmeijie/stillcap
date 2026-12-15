import Foundation
import Testing

/// 冒烟测试：确认测试跑在 Stillcap 进程里，基本信息没配错。
struct AppInfoTests {
    @Test func bundleIdentifier() {
        #expect(Bundle.main.bundleIdentifier == "io.github.tangmeijie.stillcap")
    }

    @Test func displayName() {
        #expect(Bundle.main.object(forInfoDictionaryKey: "CFBundleDisplayName") as? String == "Stillcap")
    }
}
