import Carbon.HIToolbox
import Foundation

/// 快捷键触发的操作。M0 先提供已确认的两个核心入口，后续版本按需扩展。
enum ShortcutAction: String, CaseIterable, Identifiable, Codable, Hashable, Sendable {
    case captureArea
    case captureOCR

    var id: String { rawValue }

    /// Carbon 热键注册使用的唯一编号。
    var hotKeyID: UInt32 {
        switch self {
        case .captureArea: 1
        case .captureOCR: 2
        }
    }

    var title: String {
        switch self {
        case .captureArea: "区域截图"
        case .captureOCR: "提取文字"
        }
    }

    var subtitle: String {
        switch self {
        case .captureArea: "先定格画面，再框选要截取的区域"
        case .captureOCR: "框选屏幕区域，识别并复制其中的文字"
        }
    }

    var systemImage: String {
        switch self {
        case .captureArea: "camera.viewfinder"
        case .captureOCR: "text.viewfinder"
        }
    }

    /// 默认快捷键，见 docs/decisions.md 的 D-009。
    var defaultCombo: KeyCombo {
        switch self {
        case .captureArea: .optionA
        case .captureOCR: .optionQ
        }
    }

    /// M0 阶段触发快捷键时的临时说明（真正功能分别在 M1、M3 接入）。
    var m0PlaceholderNote: String {
        switch self {
        case .captureArea: "截图框选将在 M1 加入"
        case .captureOCR: "提取文字将在 M3 加入"
        }
    }

    static func from(hotKeyID: UInt32) -> ShortcutAction? {
        allCases.first { $0.hotKeyID == hotKeyID }
    }
}
