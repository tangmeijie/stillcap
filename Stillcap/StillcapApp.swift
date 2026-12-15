import SwiftUI

/// Stillcap 的入口。
///
/// M0 工程骨架阶段只有一个占位的设置窗口（⌘,）。
/// 菜单栏常驻、隐藏 Dock 图标在 #6 里做。
@main
struct StillcapApp: App {
    var body: some Scene {
        Settings {
            Text("Stillcap 开发中")
                .padding(40)
        }
    }
}
