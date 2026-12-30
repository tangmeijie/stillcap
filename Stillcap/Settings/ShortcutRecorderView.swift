import AppKit
import SwiftUI

/// 原生风格的全局快捷键录制框（SYS-03）。
///
/// 点击进入录制状态，按下合法组合键即保存；按 Esc 取消；按 Delete/Backspace 清除。
/// 录制期间自动暂停全局热键，避免录制已有快捷键时自我触发。
struct ShortcutRecorderView: View {
    let action: ShortcutAction
    @Binding var combo: KeyCombo?
    @Binding var activeRecorder: ShortcutAction?
    let onRecordingChanged: (Bool) -> Void

    @State private var liveModifiers: KeyModifiers = []
    @State private var validationHint: String?
    @State private var eventMonitor: Any?
    @State private var resignObserver: NSObjectProtocol?

    private var isRecording: Bool {
        activeRecorder == action
    }

    var body: some View {
        VStack(alignment: .trailing, spacing: 4) {
            HStack(spacing: 6) {
                Button {
                    if isRecording {
                        stopRecording()
                    } else {
                        startRecording()
                    }
                } label: {
                    Text(buttonLabel)
                        .font(.system(size: 13, weight: .medium, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(labelColor)
                        .frame(minWidth: 112, minHeight: 24)
                        .padding(.horizontal, 10)
                        .background(backgroundShape)
                        .overlay(borderOverlay)
                        .contentShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
                }
                .buttonStyle(.plain)
                .accessibilityLabel("\(action.title)快捷键")
                .accessibilityValue(combo?.displayString ?? "未设置")

                if combo != nil && !isRecording {
                    Button {
                        combo = nil
                        validationHint = nil
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundStyle(.secondary)
                    }
                    .buttonStyle(.plain)
                    .help("清除快捷键")
                    .accessibilityLabel("清除\(action.title)快捷键")
                }
            }

            if let validationHint {
                Text(validationHint)
                    .font(.caption)
                    .foregroundStyle(.orange)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .onChange(of: activeRecorder) { _, newValue in
            if newValue != action {
                cleanupMonitor()
            }
        }
        .onDisappear {
            if isRecording {
                stopRecording()
            } else {
                cleanupMonitor()
            }
        }
    }

    private var buttonLabel: String {
        if isRecording {
            if !liveModifiers.isEmpty {
                return "\(liveModifiers.displaySymbols)…"
            }
            return "按下快捷键…"
        }
        return combo?.displayString ?? "点击录制"
    }

    private var labelColor: Color {
        if isRecording {
            return .accentColor
        }
        return combo == nil ? .secondary : .primary
    }

    private var backgroundShape: some View {
        RoundedRectangle(cornerRadius: 7, style: .continuous)
            .fill(isRecording ? Color.accentColor.opacity(0.12) : Color(nsColor: .controlBackgroundColor))
    }

    private var borderOverlay: some View {
        RoundedRectangle(cornerRadius: 7, style: .continuous)
            .strokeBorder(
                isRecording ? Color.accentColor : Color(nsColor: .separatorColor),
                lineWidth: isRecording ? 1.5 : 1
            )
    }

    // MARK: - 录制控制

    private func startRecording() {
        validationHint = nil
        liveModifiers = []
        activeRecorder = action
        onRecordingChanged(true)
        installMonitor()
    }

    private func stopRecording() {
        cleanupMonitor()
        if activeRecorder == action {
            activeRecorder = nil
        }
        onRecordingChanged(false)
    }

    private func installMonitor() {
        cleanupMonitor()

        eventMonitor = NSEvent.addLocalMonitorForEvents(matching: [.keyDown, .flagsChanged]) { event in
            guard isRecording else { return event }

            if event.type == .flagsChanged {
                liveModifiers = KeyModifiers(eventFlags: event.modifierFlags)
                return event
            }

            let modifiers = KeyModifiers(eventFlags: event.modifierFlags)
            let pressed = KeyCombo(keyCode: UInt32(event.keyCode), modifiers: modifiers)

            if pressed.isEscape && modifiers.isEmpty {
                validationHint = nil
                stopRecording()
                return nil
            }

            if pressed.isDeleteWithoutModifiers {
                combo = nil
                validationHint = nil
                stopRecording()
                return nil
            }

            guard pressed.isValidForGlobalShortcut else {
                validationHint = "请搭配 ⌘、⌥ 或 ⌃（或使用 F1～F20）"
                return nil
            }

            combo = pressed
            validationHint = nil
            stopRecording()
            return nil
        }

        resignObserver = NotificationCenter.default.addObserver(
            forName: NSWindow.didResignKeyNotification,
            object: nil,
            queue: .main
        ) { _ in
            MainActor.assumeIsolated {
                if isRecording {
                    stopRecording()
                }
            }
        }
    }

    private func cleanupMonitor() {
        if let eventMonitor {
            NSEvent.removeMonitor(eventMonitor)
            self.eventMonitor = nil
        }
        if let resignObserver {
            NotificationCenter.default.removeObserver(resignObserver)
            self.resignObserver = nil
        }
        liveModifiers = []
    }
}
