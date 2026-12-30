import AppKit
import SwiftUI

/// 设置页（SYS-03、SYS-04）。直接用系统组件和分组表单，遵循 macOS 原生习惯。
struct SettingsView: View {
    @Environment(AppSettings.self) private var settings
    @Environment(GlobalHotKeyCenter.self) private var hotKeyCenter

    var body: some View {
        TabView {
            GeneralSettingsTab()
                .tabItem {
                    Label("通用", systemImage: "gearshape")
                }

            ShortcutsSettingsTab()
                .tabItem {
                    Label("快捷键", systemImage: "command")
                }
        }
        .frame(width: 520)
        .onAppear {
            // Stillcap 常驻菜单栏且没有程序坞图标，打开设置窗时主动切到前台
            NSApp.activate()
        }
    }
}

// MARK: - 通用设置（保存位置、文件命名、截图后默认动作）

private struct GeneralSettingsTab: View {
    @Environment(AppSettings.self) private var settings
    @State private var previewDate = Date()

    var body: some View {
        @Bindable var settings = settings

        Form {
            Section("截图后") {
                Picker("默认动作", selection: $settings.afterCaptureAction) {
                    ForEach(AfterCaptureAction.allCases) { action in
                        Text(action.title).tag(action)
                    }
                }

                Text(settings.afterCaptureAction.description)
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }

            Section("保存位置") {
                HStack(spacing: 10) {
                    Image(systemName: "folder")
                        .foregroundStyle(.secondary)
                    Text(settings.saveDirectoryDisplayPath)
                        .lineLimit(1)
                        .truncationMode(.middle)
                        .help(settings.saveDirectoryURL.path(percentEncoded: false))
                    Spacer()
                    Button("选择文件夹…") {
                        chooseSaveDirectory()
                    }
                }

                HStack(spacing: 12) {
                    Button("在访达中显示") {
                        NSWorkspace.shared.activateFileViewerSelecting([settings.saveDirectoryURL])
                    }
                    .buttonStyle(.link)

                    if !settings.isUsingDefaultSaveDirectory {
                        Button("恢复默认位置") {
                            settings.resetSaveDirectory()
                        }
                        .buttonStyle(.link)
                    }
                }
                .font(.callout)
            }

            Section("文件命名") {
                TextField("文件名前缀", text: $settings.fileNamePrefix, prompt: Text(AppSettings.defaultFileNamePrefix))

                Picker("日期格式", selection: $settings.fileNameDateFormat) {
                    ForEach(FileNameDateFormat.allCases) { format in
                        Text(format.title).tag(format)
                    }
                }

                LabeledContent("文件名预览") {
                    Text(settings.makeFileName(at: previewDate))
                        .font(.callout.monospacedDigit())
                        .foregroundStyle(.secondary)
                        .textSelection(.enabled)
                }
            }
        }
        .formStyle(.grouped)
        .onAppear {
            previewDate = Date()
        }
    }

    private func chooseSaveDirectory() {
        let panel = NSOpenPanel()
        panel.title = "选择截图保存文件夹"
        panel.prompt = "选择"
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.canCreateDirectories = true
        panel.allowsMultipleSelection = false
        panel.directoryURL = settings.saveDirectoryURL

        if panel.runModal() == .OK, let url = panel.url {
            settings.saveDirectoryURL = url
        }
    }
}

// MARK: - 快捷键设置

private struct ShortcutsSettingsTab: View {
    @Environment(AppSettings.self) private var settings
    @Environment(GlobalHotKeyCenter.self) private var hotKeyCenter

    @State private var activeRecorder: ShortcutAction?
    /// 缓存系统快捷键列表，切回 App 时刷新（不后台轮询，符合 SYS-06）
    @State private var cachedSystemHotKeys: [SystemHotKeyEntry] = []

    private var conflictDetector: SystemShortcutConflictDetector {
        SystemShortcutConflictDetector(fetchSystemHotKeys: { cachedSystemHotKeys })
    }

    var body: some View {
        Form {
            Section {
                ForEach(ShortcutAction.allCases) { action in
                    shortcutRow(for: action)
                }
            } header: {
                Text("全局快捷键")
            } footer: {
                Text("点击快捷键框后按下新组合即可修改；按 Esc 取消，按删除键清除。全局快捷键不需要额外开启「辅助功能」权限。")
            }

            Section {
                HStack {
                    Text("默认使用 ⌥A 区域截图、⌥Q 提取文字，不占用系统自带快捷键。")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                    Spacer()
                    Button("恢复默认") {
                        activeRecorder = nil
                        hotKeyCenter.isSuspended = false
                        settings.resetShortcuts()
                    }
                    .disabled(settings.isUsingDefaultShortcuts)
                }
            }
        }
        .formStyle(.grouped)
        .onAppear {
            refreshSystemHotKeys()
        }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            refreshSystemHotKeys()
        }
        .onDisappear {
            activeRecorder = nil
            hotKeyCenter.isSuspended = false
        }
    }

    @ViewBuilder
    private func shortcutRow(for action: ShortcutAction) -> some View {
        let combo = settings.shortcut(for: action)
        let conflicts = conflictDetector.conflicts(
            for: action,
            combo: combo,
            allShortcuts: settings.shortcuts
        )
        let failedToRegister = combo != nil
            && hotKeyCenter.failedActions.contains(action)
            && !conflicts.contains(where: { !$0.isSystemConflict })

        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .center, spacing: 12) {
                Label {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(action.title)
                        Text(action.subtitle)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                } icon: {
                    Image(systemName: action.systemImage)
                        .foregroundStyle(.secondary)
                        .frame(width: 20)
                }

                Spacer()

                ShortcutRecorderView(
                    action: action,
                    combo: binding(for: action),
                    activeRecorder: $activeRecorder,
                    onRecordingChanged: { isRecording in
                        hotKeyCenter.isSuspended = isRecording || activeRecorder != nil
                        if !isRecording {
                            refreshSystemHotKeys()
                        }
                    }
                )
            }

            ForEach(conflicts, id: \.self) { conflict in
                conflictBanner(
                    message: conflict.message,
                    showSystemSettingsButton: conflict.isSystemConflict
                )
            }

            if failedToRegister && conflicts.isEmpty {
                conflictBanner(
                    message: "系统未能注册这个快捷键，可能正被其他应用占用。请换一个组合试试。",
                    showSystemSettingsButton: false
                )
            }
        }
        .padding(.vertical, 2)
    }

    private func conflictBanner(message: String, showSystemSettingsButton: Bool) -> some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(.orange)
                .font(.callout)
                .padding(.top, 1)

            VStack(alignment: .leading, spacing: 4) {
                Text(message)
                    .font(.caption)
                    .foregroundStyle(.primary)
                    .fixedSize(horizontal: false, vertical: true)

                if showSystemSettingsButton {
                    Button("打开系统键盘设置…") {
                        SystemShortcutConflictDetector.openSystemKeyboardSettings()
                    }
                    .buttonStyle(.link)
                    .font(.caption)
                }
            }
        }
        .padding(8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(Color.orange.opacity(0.1))
        )
    }

    private func binding(for action: ShortcutAction) -> Binding<KeyCombo?> {
        Binding(
            get: { settings.shortcut(for: action) },
            set: { settings.setShortcut($0, for: action) }
        )
    }

    private func refreshSystemHotKeys() {
        cachedSystemHotKeys = SystemShortcutConflictDetector.liveSystemHotKeys()
    }
}
