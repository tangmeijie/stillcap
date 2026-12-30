import OSLog

/// 写到 macOS 系统日志，只留在本机，不上传。
///
/// 查看：在「控制台」App 里搜 io.github.tangmeijie.stillcap，或在终端运行
///   log show --last 5m --predicate 'subsystem == "io.github.tangmeijie.stillcap"'
enum Log {
    private static let subsystem = "io.github.tangmeijie.stillcap"

    static let permission = Logger(subsystem: subsystem, category: "permission")
    static let shortcuts = Logger(subsystem: subsystem, category: "shortcuts")
    static let settings = Logger(subsystem: subsystem, category: "settings")
}
