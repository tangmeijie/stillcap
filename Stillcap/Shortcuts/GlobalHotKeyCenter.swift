import Carbon.HIToolbox
import Foundation
import Observation
import OSLog

/// 全局快捷键注册中心（SYS-03）。
///
/// 使用系统自带的 Carbon `RegisterEventHotKey` 接口：
/// - 不需要「辅助功能」权限；
/// - 录制新快捷键时可以临时暂停，避免录制自己时误触发。
@Observable
final class GlobalHotKeyCenter {
    /// 底层热键注册接口。测试时替换为假实现，不向系统真正注册热键。
    struct Backend {
        var installHandler: (@escaping @MainActor (UInt32) -> Void) -> Bool
        var register: (UInt32, KeyCombo) -> Bool
        var unregister: (UInt32) -> Void
        var unregisterAll: () -> Void
    }

    /// 快捷键按下时的回调。
    var onTrigger: ((ShortcutAction) -> Void)?

    /// 当前已向系统注册成功的快捷键。
    private(set) var registeredShortcuts: [ShortcutAction: KeyCombo] = [:]

    /// 注册失败的操作（例如被其他 App 抢占或系统拒绝）。
    private(set) var failedActions: Set<ShortcutAction> = []

    /// 暂停状态：录制快捷键时置为 true，自动暂时释放全局热键。
    var isSuspended = false {
        didSet {
            guard isSuspended != oldValue else { return }
            if isSuspended {
                backend.unregisterAll()
                registeredShortcuts = [:]
            } else {
                applyDesiredShortcuts()
            }
        }
    }

    private let backend: Backend
    private var desiredShortcuts: [ShortcutAction: KeyCombo] = [:]
    private var isHandlerInstalled = false

    init(backend: Backend? = nil) {
        if let backend {
            self.backend = backend
        } else {
            let live = CarbonHotKeyBackend()
            self.backend = Backend(
                installHandler: { handler in live.installHandler(handler) },
                register: { id, combo in live.register(id: id, combo: combo) },
                unregister: { id in live.unregister(id: id) },
                unregisterAll: { live.unregisterAll() }
            )
        }
    }

    /// 同步最新的快捷键配置；每次设置页修改快捷键后调用。
    func sync(with shortcuts: [ShortcutAction: KeyCombo]) {
        desiredShortcuts = shortcuts
        guard !isSuspended else { return }
        applyDesiredShortcuts()
    }

    func unregisterAll() {
        desiredShortcuts = [:]
        backend.unregisterAll()
        registeredShortcuts = [:]
        failedActions = []
    }

    private func ensureHandlerInstalled() {
        guard !isHandlerInstalled else { return }
        isHandlerInstalled = backend.installHandler { [weak self] hotKeyID in
            self?.handleHotKeyPressed(id: hotKeyID)
        }
        if !isHandlerInstalled {
            Log.shortcuts.error("安装全局快捷键事件监听失败")
        }
    }

    private func applyDesiredShortcuts() {
        ensureHandlerInstalled()
        backend.unregisterAll()

        var registered: [ShortcutAction: KeyCombo] = [:]
        var failed: Set<ShortcutAction> = []
        var seenCombos: Set<KeyCombo> = []

        for action in ShortcutAction.allCases {
            guard let combo = desiredShortcuts[action] else { continue }
            guard combo.isValidForGlobalShortcut else {
                failed.insert(action)
                continue
            }
            // 应用内重复的快捷键只注册第一个，其余记为未注册，等用户在设置页修改
            guard seenCombos.insert(combo).inserted else {
                failed.insert(action)
                continue
            }

            if backend.register(action.hotKeyID, combo) {
                registered[action] = combo
                Log.shortcuts.info("已注册全局快捷键：\(action.title, privacy: .public) -> \(combo.displayString, privacy: .public)")
            } else {
                failed.insert(action)
                Log.shortcuts.warning("注册全局快捷键失败：\(action.title, privacy: .public) -> \(combo.displayString, privacy: .public)")
            }
        }

        registeredShortcuts = registered
        failedActions = failed
    }

    private func handleHotKeyPressed(id: UInt32) {
        guard !isSuspended, let action = ShortcutAction.from(hotKeyID: id) else { return }
        Log.shortcuts.info("全局快捷键触发：\(action.title, privacy: .public)")
        onTrigger?(action)
    }
}

/// 真实的 Carbon 全局热键封装。
private final class CarbonHotKeyBackend {
    /// FourCharCode "SCAP"
    nonisolated fileprivate static let signature: OSType = 0x5343_4150

    private var eventHandlerRef: EventHandlerRef?
    private var hotKeyRefs: [UInt32: EventHotKeyRef] = [:]
    private var callback: (@MainActor (UInt32) -> Void)?

    isolated deinit {
        for ref in hotKeyRefs.values {
            UnregisterEventHotKey(ref)
        }
        hotKeyRefs.removeAll()
        if let eventHandlerRef {
            RemoveEventHandler(eventHandlerRef)
        }
    }

    func installHandler(_ handler: @escaping @MainActor (UInt32) -> Void) -> Bool {
        callback = handler
        guard eventHandlerRef == nil else { return true }

        var eventType = EventTypeSpec(
            eventClass: OSType(kEventClassKeyboard),
            eventKind: UInt32(kEventHotKeyPressed)
        )
        let userData = Unmanaged.passUnretained(self).toOpaque()
        let status = InstallEventHandler(
            GetApplicationEventTarget(),
            handleCarbonHotKeyEvent,
            1,
            &eventType,
            userData,
            &eventHandlerRef
        )
        return status == noErr
    }

    func register(id: UInt32, combo: KeyCombo) -> Bool {
        unregister(id: id)

        var hotKeyRef: EventHotKeyRef?
        let hotKeyID = EventHotKeyID(signature: Self.signature, id: id)
        let status = RegisterEventHotKey(
            combo.keyCode,
            combo.modifiers.carbonFlags,
            hotKeyID,
            GetApplicationEventTarget(),
            0,
            &hotKeyRef
        )
        guard status == noErr, let hotKeyRef else {
            return false
        }
        hotKeyRefs[id] = hotKeyRef
        return true
    }

    func unregister(id: UInt32) {
        guard let ref = hotKeyRefs.removeValue(forKey: id) else { return }
        UnregisterEventHotKey(ref)
    }

    func unregisterAll() {
        for ref in hotKeyRefs.values {
            UnregisterEventHotKey(ref)
        }
        hotKeyRefs.removeAll()
    }

    fileprivate func dispatch(hotKeyID: UInt32) {
        callback?(hotKeyID)
    }
}

/// Carbon 热键事件总在主线程的事件循环里派发。
nonisolated private func handleCarbonHotKeyEvent(
    _ nextHandler: EventHandlerCallRef?,
    _ eventRef: EventRef?,
    _ userData: UnsafeMutableRawPointer?
) -> OSStatus {
    guard let eventRef, let userData else {
        return OSStatus(eventNotHandledErr)
    }

    var hotKeyID = EventHotKeyID()
    let status = GetEventParameter(
        eventRef,
        EventParamName(kEventParamDirectObject),
        EventParamType(typeEventHotKeyID),
        nil,
        MemoryLayout<EventHotKeyID>.size,
        nil,
        &hotKeyID
    )
    guard status == noErr, hotKeyID.signature == CarbonHotKeyBackend.signature else {
        return OSStatus(eventNotHandledErr)
    }

    let id = hotKeyID.id
    let backend = Unmanaged<CarbonHotKeyBackend>.fromOpaque(userData).takeUnretainedValue()
    MainActor.assumeIsolated {
        backend.dispatch(hotKeyID: id)
    }
    return noErr
}
