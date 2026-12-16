import SwiftUI

/// 授权引导窗口（SYS-02）。没有屏幕录制权限时，启动后自动出现；也可以从菜单栏打开。
struct PermissionGuideView: View {
    static let windowID = "permission-guide"

    @Environment(ScreenRecordingPermission.self) private var permission
    @Environment(\.dismissWindow) private var dismissWindow

    var body: some View {
        VStack(spacing: 20) {
            Image(systemName: permission.isGranted ? "checkmark.circle.fill" : "rectangle.dashed.badge.record")
                .font(.system(size: 48))
                .foregroundStyle(permission.isGranted ? AnyShapeStyle(.green) : AnyShapeStyle(.tint))
                .symbolRenderingMode(.hierarchical)
                .contentTransition(.symbolEffect(.replace))

            VStack(spacing: 8) {
                Text(permission.isGranted ? "已经可以截图了" : "允许 Stillcap 录制屏幕")
                    .font(.title2.bold())
                Text(permission.isGranted ? "Stillcap 在菜单栏里，随时可以用。" : explanation)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }

            if permission.isGranted {
                Button("完成") { dismissWindow(id: Self.windowID) }
                    .keyboardShortcut(.defaultAction)
                    .controlSize(.large)
            } else {
                VStack(spacing: 12) {
                    Button("打开系统设置") { permission.requestAccess() }
                        .keyboardShortcut(.defaultAction)
                        .controlSize(.large)

                    HStack(spacing: 4) {
                        Text("已经打开了开关？")
                            .foregroundStyle(.secondary)
                        Button("重新打开 Stillcap") { AppRelauncher.relaunch() }
                            .buttonStyle(.link)
                    }
                    .font(.callout)
                }
            }
        }
        .padding(32)
        .frame(width: 420)
        .onAppear {
            // Stillcap 平时不在程序坞里，窗口出现时要主动切到前台，否则会被别的窗口挡住
            NSApp.activate()
            permission.refresh()
        }
    }

    private var explanation: String {
        "截图和录屏都要先读取屏幕画面，所以需要「录屏与系统录音」权限。画面只在你的 Mac 上处理，不会上传。\n\n在系统设置 → 隐私与安全性 → 录屏与系统录音里，打开 Stillcap 的开关。"
    }
}
