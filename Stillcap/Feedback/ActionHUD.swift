import AppKit
import SwiftUI

/// M0 阶段触发全局快捷键时的轻提示面板。
///
/// 不抢占当前应用焦点，使用 macOS 26 玻璃材质，2 秒后自动淡出，尊重系统的「减少动态效果」设置。
final class ActionHUD {
    private var panel: NSPanel?
    private var dismissTask: Task<Void, Never>?

    func show(action: ShortcutAction, combo: KeyCombo?) {
        dismissTask?.cancel()

        let content = ActionHUDView(action: action, combo: combo)
        let hostingView = NSHostingView(rootView: content)
        hostingView.sizingOptions = .intrinsicContentSize
        let fittingSize = hostingView.fittingSize

        let panel = ensurePanel()
        panel.contentView = hostingView
        panel.setContentSize(fittingSize)
        positionTopCenter(panel: panel, size: fittingSize)

        let reduceMotion = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        if reduceMotion {
            panel.alphaValue = 1
            panel.orderFrontRegardless()
        } else {
            panel.alphaValue = 0
            panel.orderFrontRegardless()
            NSAnimationContext.runAnimationGroup { context in
                context.duration = 0.16
                panel.animator().alphaValue = 1
            }
        }

        dismissTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(2.2))
            guard !Task.isCancelled else { return }
            self?.hide()
        }
    }

    func hide() {
        dismissTask?.cancel()
        dismissTask = nil
        guard let panel else { return }

        if NSWorkspace.shared.accessibilityDisplayShouldReduceMotion {
            panel.orderOut(nil)
        } else {
            NSAnimationContext.runAnimationGroup({ context in
                context.duration = 0.18
                panel.animator().alphaValue = 0
            }, completionHandler: {
                MainActor.assumeIsolated {
                    if panel.alphaValue == 0 {
                        panel.orderOut(nil)
                    }
                }
            })
        }
    }

    private func ensurePanel() -> NSPanel {
        if let panel { return panel }

        let panel = NSPanel(
            contentRect: .zero,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.level = .floating
        panel.ignoresMouseEvents = true
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient]
        panel.hidesOnDeactivate = false
        self.panel = panel
        return panel
    }

    private func positionTopCenter(panel: NSPanel, size: NSSize) {
        let mouseLocation = NSEvent.mouseLocation
        let screen = NSScreen.screens.first(where: { NSMouseInRect(mouseLocation, $0.frame, false) })
            ?? NSScreen.main
            ?? NSScreen.screens.first
        guard let visibleFrame = screen?.visibleFrame else { return }

        let originX = visibleFrame.midX - size.width / 2
        let originY = visibleFrame.maxY - size.height - 28
        panel.setFrameOrigin(NSPoint(x: round(originX), y: round(originY)))
    }
}

private struct ActionHUDView: View {
    let action: ShortcutAction
    let combo: KeyCombo?

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: action.systemImage)
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(.tint)

            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text("\(action.title)已触发")
                        .font(.system(size: 13, weight: .semibold))

                    if let combo {
                        Text(combo.displayString)
                            .font(.system(size: 11, weight: .medium, design: .rounded))
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(.quaternary, in: Capsule())
                    }
                }

                Text(action.m0PlaceholderNote)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .glassEffect(.regular, in: .capsule)
        .padding(8)
    }
}
