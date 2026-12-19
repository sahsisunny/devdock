import Foundation

/// Central resolver for DevDock's local data directory.
///
/// In release builds this always resolves to `~/Library/Application Support/DevDock`.
/// In `#if DEBUG` builds only, setting `DEVDOCK_DATA_DIR` to an absolute path overrides it
/// for isolated local testing. The environment variable name is completely compiled out of
/// release binaries.
public enum DevDockPaths {
    #if DEBUG
    private static let warningLock = NSLock()
    private nonisolated(unsafe) static var didWarnOverride = false
    #endif

    public static func defaultDataDirectoryURL() -> URL {
        #if DEBUG
        return resolveDataDirectoryURL(environment: ProcessInfo.processInfo.environment, logWarning: true)
        #else
        return systemApplicationSupportDevDockURL()
        #endif
    }

    public static func defaultDatabaseURL() -> URL {
        defaultDataDirectoryURL().appendingPathComponent("devdock.sqlite")
    }

    public static func defaultActivityLogURL() -> URL {
        defaultDataDirectoryURL().appendingPathComponent("mcp-activity.log")
    }

    public static func defaultBinDirectoryURL() -> URL {
        defaultDataDirectoryURL().appendingPathComponent("bin", isDirectory: true)
    }

    #if DEBUG
    static func resolveDataDirectoryURL(
        environment: [String: String],
        logWarning: Bool = false
    ) -> URL {
        if let raw = environment["DEVDOCK_DATA_DIR"]?
            .trimmingCharacters(in: .whitespacesAndNewlines),
           !raw.isEmpty,
           raw.hasPrefix("/") {
            if logWarning {
                emitOverrideWarningOnce()
            }
            return URL(fileURLWithPath: raw, isDirectory: true)
        }
        return systemApplicationSupportDevDockURL()
    }

    private static func emitOverrideWarningOnce() {
        warningLock.lock()
        let shouldWarn = !didWarnOverride
        didWarnOverride = true
        warningLock.unlock()

        if shouldWarn, let data = "DEBUG: using DEVDOCK_DATA_DIR override\n".data(using: .utf8) {
            FileHandle.standardError.write(data)
        }
    }
    #endif

    private static func systemApplicationSupportDevDockURL() -> URL {
        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSHomeDirectory()).appendingPathComponent("Library/Application Support", isDirectory: true)
        return appSupport.appendingPathComponent("DevDock", isDirectory: true)
    }
}
