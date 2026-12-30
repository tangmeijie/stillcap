import Foundation
import Observation
import OSLog

/// 截图后的默认动作（SYS-04；与 PRD Q3 对应，用户可随时在设置页切换）。
enum AfterCaptureAction: String, CaseIterable, Identifiable, Codable, Sendable {
    /// 停在选区工具栏，等待下一步（按 Enter 复制、⌘S 保存、或点钉图等）
    case showToolbar
    /// 直接复制到剪贴板
    case copyToClipboard
    /// 直接保存为文件
    case saveToFile
    /// 复制到剪贴板并保存为文件
    case copyAndSave

    var id: String { rawValue }

    var title: String {
        switch self {
        case .showToolbar: "停在工具栏，等待下一步"
        case .copyToClipboard: "直接复制到剪贴板"
        case .saveToFile: "直接保存为文件"
        case .copyAndSave: "复制到剪贴板并保存"
        }
    }

    var description: String {
        switch self {
        case .showToolbar: "选好区域后停在原地，按 Enter 复制，或继续标注、钉图、保存。"
        case .copyToClipboard: "框选完成后立刻把图片放进剪贴板，适合快速粘贴聊天。"
        case .saveToFile: "框选完成后直接保存到下方指定文件夹。"
        case .copyAndSave: "同时复制到剪贴板并保存到下方指定文件夹。"
        }
    }
}

/// 截图文件名的日期时间格式（SYS-04）。
enum FileNameDateFormat: String, CaseIterable, Identifiable, Codable, Sendable {
    /// 与 macOS 系统截图习惯一致，用点号分隔时间避免文件系统非法字符
    case dottedSpace
    /// 紧凑格式，不含空格，适合整理素材或贴进文档路径
    case compactDash
    /// ISO 风格下划线分隔
    case underscoreISO

    var id: String { rawValue }

    var title: String {
        switch self {
        case .dottedSpace: "2026-12-31 14.30.05（推荐）"
        case .compactDash: "20261231-143005（紧凑无空格）"
        case .underscoreISO: "2026-12-31_14-30-05（下划线）"
        }
    }

    var prefixSeparator: String {
        switch self {
        case .dottedSpace: " "
        case .compactDash: "-"
        case .underscoreISO: "_"
        }
    }

    var dateFormatPattern: String {
        switch self {
        case .dottedSpace: "yyyy-MM-dd HH.mm.ss"
        case .compactDash: "yyyyMMdd-HHmmss"
        case .underscoreISO: "yyyy-MM-dd_HH-mm-ss"
        }
    }

    func format(date: Date, timeZone: TimeZone = .current) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.timeZone = timeZone
        formatter.dateFormat = dateFormatPattern
        return formatter.string(from: date)
    }
}

/// 应用设置（SYS-03、SYS-04），全部保存在本机 UserDefaults，不联网。
@Observable
final class AppSettings {
    static let defaultFileNamePrefix = "Stillcap"

    private enum Keys {
        static let afterCaptureAction = "settings.afterCaptureAction"
        static let saveDirectoryPath  = "settings.saveDirectoryPath"
        static let fileNamePrefix     = "settings.fileNamePrefix"
        static let fileNameDateFormat = "settings.fileNameDateFormat"
        static func shortcut(_ action: ShortcutAction) -> String {
            "settings.shortcut.\(action.rawValue)"
        }
    }

    /// 区分「从未改过（沿用默认）」和「用户明确清空（无快捷键）」的存储结构。
    private struct StoredShortcut: Codable {
        let combo: KeyCombo?
    }

    /// 截图后的默认动作。
    var afterCaptureAction: AfterCaptureAction {
        didSet {
            guard afterCaptureAction != oldValue else { return }
            defaults.set(afterCaptureAction.rawValue, forKey: Keys.afterCaptureAction)
            Log.settings.info("截图后默认动作改为：\(self.afterCaptureAction.rawValue, privacy: .public)")
        }
    }

    /// 截图默认保存目录。
    var saveDirectoryURL: URL {
        didSet {
            guard saveDirectoryURL != oldValue else { return }
            defaults.set(saveDirectoryURL.path(percentEncoded: false), forKey: Keys.saveDirectoryPath)
            Log.settings.info("保存位置已更新")
        }
    }

    /// 文件名前缀（例如 Stillcap）。
    var fileNamePrefix: String {
        didSet {
            guard fileNamePrefix != oldValue else { return }
            defaults.set(fileNamePrefix, forKey: Keys.fileNamePrefix)
        }
    }

    /// 文件名日期时间格式。
    var fileNameDateFormat: FileNameDateFormat {
        didSet {
            guard fileNameDateFormat != oldValue else { return }
            defaults.set(fileNameDateFormat.rawValue, forKey: Keys.fileNameDateFormat)
        }
    }

    /// 当前各个操作的全局快捷键；不包含某个 key 表示用户已清空该快捷键。
    private(set) var shortcuts: [ShortcutAction: KeyCombo]

    /// 快捷键发生变化时通知外部（如 GlobalHotKeyCenter 重新注册）。
    var onShortcutsDidChange: (([ShortcutAction: KeyCombo]) -> Void)?

    private let defaults: UserDefaults
    let defaultSaveDirectory: URL

    init(
        defaults: UserDefaults = .standard,
        defaultSaveDirectory: URL = AppSettings.resolveDefaultSaveDirectory()
    ) {
        self.defaults = defaults
        self.defaultSaveDirectory = defaultSaveDirectory

        if let rawAction = defaults.string(forKey: Keys.afterCaptureAction),
           let parsed = AfterCaptureAction(rawValue: rawAction) {
            afterCaptureAction = parsed
        } else {
            afterCaptureAction = .showToolbar
        }

        if let savedPath = defaults.string(forKey: Keys.saveDirectoryPath), !savedPath.isEmpty {
            saveDirectoryURL = URL(fileURLWithPath: savedPath, isDirectory: true)
        } else {
            saveDirectoryURL = defaultSaveDirectory
        }

        if let savedPrefix = defaults.string(forKey: Keys.fileNamePrefix) {
            fileNamePrefix = savedPrefix
        } else {
            fileNamePrefix = Self.defaultFileNamePrefix
        }

        if let rawFormat = defaults.string(forKey: Keys.fileNameDateFormat),
           let parsedFormat = FileNameDateFormat(rawValue: rawFormat) {
            fileNameDateFormat = parsedFormat
        } else {
            fileNameDateFormat = .dottedSpace
        }

        var loadedShortcuts: [ShortcutAction: KeyCombo] = [:]
        for action in ShortcutAction.allCases {
            if let data = defaults.data(forKey: Keys.shortcut(action)),
               let stored = try? JSONDecoder().decode(StoredShortcut.self, from: data) {
                if let combo = stored.combo {
                    loadedShortcuts[action] = combo
                }
            } else {
                loadedShortcuts[action] = action.defaultCombo
            }
        }
        shortcuts = loadedShortcuts
    }

    // MARK: - 快捷键读写

    func shortcut(for action: ShortcutAction) -> KeyCombo? {
        shortcuts[action]
    }

    func setShortcut(_ combo: KeyCombo?, for action: ShortcutAction) {
        guard shortcuts[action] != combo else { return }
        shortcuts[action] = combo
        if let data = try? JSONEncoder().encode(StoredShortcut(combo: combo)) {
            defaults.set(data, forKey: Keys.shortcut(action))
        }
        Log.settings.info("快捷键已修改：\(action.title, privacy: .public) -> \(combo?.displayString ?? "无", privacy: .public)")
        onShortcutsDidChange?(shortcuts)
    }

    func resetShortcuts() {
        var resetMap: [ShortcutAction: KeyCombo] = [:]
        for action in ShortcutAction.allCases {
            defaults.removeObject(forKey: Keys.shortcut(action))
            resetMap[action] = action.defaultCombo
        }
        shortcuts = resetMap
        Log.settings.info("已恢复默认快捷键")
        onShortcutsDidChange?(shortcuts)
    }

    /// 是否所有快捷键都与默认一致（用于决定「恢复默认快捷键」按钮是否可点）。
    var isUsingDefaultShortcuts: Bool {
        ShortcutAction.allCases.allSatisfy { shortcuts[$0] == $0.defaultCombo }
    }

    // MARK: - 保存位置与文件命名

    /// 用 `~` 缩写用户主目录后的可读路径，方便在设置页显示。
    var saveDirectoryDisplayPath: String {
        let fullPath = saveDirectoryURL.standardizedFileURL.path(percentEncoded: false)
        let homePath = FileManager.default.homeDirectoryForCurrentUser.standardizedFileURL.path(percentEncoded: false)
        if fullPath == homePath {
            return "~"
        }
        if fullPath.hasPrefix(homePath + "/") {
            return "~" + fullPath.dropFirst(homePath.count)
        }
        return fullPath
    }

    var isUsingDefaultSaveDirectory: Bool {
        saveDirectoryURL.standardizedFileURL == defaultSaveDirectory.standardizedFileURL
    }

    func resetSaveDirectory() {
        defaults.removeObject(forKey: Keys.saveDirectoryPath)
        saveDirectoryURL = defaultSaveDirectory
    }

    /// 根据当前前缀和日期格式生成合法文件名（过滤 `/`、`:`、换行等不能出现在文件名里的字符）。
    func makeFileName(
        at date: Date = Date(),
        fileExtension: String = "png",
        timeZone: TimeZone = .current
    ) -> String {
        let sanitizedPrefix = Self.sanitizeFileNamePrefix(fileNamePrefix)
        let timestamp = fileNameDateFormat.format(date: date, timeZone: timeZone)
        let ext = fileExtension.trimmingCharacters(in: CharacterSet(charactersIn: ". "))
        let stem = sanitizedPrefix.isEmpty
            ? timestamp
            : "\(sanitizedPrefix)\(fileNameDateFormat.prefixSeparator)\(timestamp)"
        return ext.isEmpty ? stem : "\(stem).\(ext)"
    }

    static func sanitizeFileNamePrefix(_ raw: String) -> String {
        let forbidden = CharacterSet(charactersIn: "/:\\\n\r\t")
        let parts = raw.components(separatedBy: forbidden)
        let joined = parts.joined()
        return joined.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    static func resolveDefaultSaveDirectory() -> URL {
        FileManager.default.urls(for: .desktopDirectory, in: .userDomainMask).first
            ?? FileManager.default.homeDirectoryForCurrentUser
    }
}
