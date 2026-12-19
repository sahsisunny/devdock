import Darwin
import Foundation

public enum MCPAppLocationStatus: Equatable, Sendable {
    case stable
    case unstable(message: String)

    public var isStable: Bool {
        if case .stable = self { return true }
        return false
    }

    public var unstableMessage: String? {
        if case .unstable(let message) = self { return message }
        return nil
    }
}

public struct MCPHelperSymlinkResult: Equatable, Sendable {
    public let stablePath: String
    public let targetPath: String?
    public let locationStatus: MCPAppLocationStatus
    public let helperExists: Bool
    public let helperExecutable: Bool
    public let updatedSymlink: Bool
    public let errorMessage: String?

    public init(
        stablePath: String,
        targetPath: String?,
        locationStatus: MCPAppLocationStatus,
        helperExists: Bool,
        helperExecutable: Bool,
        updatedSymlink: Bool,
        errorMessage: String? = nil
    ) {
        self.stablePath = stablePath
        self.targetPath = targetPath
        self.locationStatus = locationStatus
        self.helperExists = helperExists
        self.helperExecutable = helperExecutable
        self.updatedSymlink = updatedSymlink
        self.errorMessage = errorMessage
    }
}

public struct MCPSelfCheckResult: Equatable, Sendable {
    public let succeeded: Bool
    public let output: String

    public init(succeeded: Bool, output: String) {
        self.succeeded = succeeded
        self.output = output
    }
}

public enum MCPHelperManager {
    public static let unstableLocationMessage = "Move DevDock to your Applications folder, then reopen it."
    public static let selfCheckTimeoutSeconds: TimeInterval = 5.0

    public static func defaultBinDirectory() -> URL {
        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSHomeDirectory()).appendingPathComponent("Library/Application Support", isDirectory: true)
        return appSupport
            .appendingPathComponent("DevDock", isDirectory: true)
            .appendingPathComponent("bin", isDirectory: true)
    }

    public static func defaultStableHelperURL() -> URL {
        defaultBinDirectory().appendingPathComponent("devdock-mcp")
    }

    public static func defaultBundledHelperURL(bundleURL: URL = Bundle.main.bundleURL) -> URL {
        bundleURL
            .appendingPathComponent("Contents", isDirectory: true)
            .appendingPathComponent("Helpers", isDirectory: true)
            .appendingPathComponent("devdock-mcp")
    }

    /// Checks whether the given app bundle path is safe for persisting a symlink path in AI client configs.
    public static func checkAppLocation(bundlePath: String) -> MCPAppLocationStatus {
        if bundlePath.contains("AppTranslocation") || bundlePath.hasPrefix("/Volumes/") {
            return .unstable(message: unstableLocationMessage)
        }
        return .stable
    }

    /// Ensures the stable symlink at `stableHelperURL` points to `bundledHelperURL`.
    /// Creates the parent directory with `0700` and atomically replaces the symlink only when the target changed.
    /// Does NOT create or update the symlink when `bundlePath` is unstable (`AppTranslocation` or `/Volumes/`).
    @discardableResult
    public static func refreshStableSymlink(
        bundleURL: URL = Bundle.main.bundleURL,
        bundledHelperURL: URL? = nil,
        stableHelperURL: URL = defaultStableHelperURL()
    ) -> MCPHelperSymlinkResult {
        let locationStatus = checkAppLocation(bundlePath: bundleURL.path)
        let resolvedHelperURL = bundledHelperURL ?? defaultBundledHelperURL(bundleURL: bundleURL)
        let helperExists = FileManager.default.fileExists(atPath: resolvedHelperURL.path)
        let helperExecutable = FileManager.default.isExecutableFile(atPath: resolvedHelperURL.path)

        guard locationStatus.isStable else {
            return MCPHelperSymlinkResult(
                stablePath: stableHelperURL.path,
                targetPath: nil,
                locationStatus: locationStatus,
                helperExists: helperExists,
                helperExecutable: helperExecutable,
                updatedSymlink: false,
                errorMessage: locationStatus.unstableMessage
            )
        }

        guard helperExists else {
            return MCPHelperSymlinkResult(
                stablePath: stableHelperURL.path,
                targetPath: resolvedHelperURL.path,
                locationStatus: locationStatus,
                helperExists: false,
                helperExecutable: false,
                updatedSymlink: false,
                errorMessage: "Bundled helper not found at \(resolvedHelperURL.path)"
            )
        }

        let binDir = stableHelperURL.deletingLastPathComponent()
        do {
            try FileManager.default.createDirectory(at: binDir, withIntermediateDirectories: true)
            try FileManager.default.setAttributes([.posixPermissions: 0o700], ofItemAtPath: binDir.path)
        } catch {
            return MCPHelperSymlinkResult(
                stablePath: stableHelperURL.path,
                targetPath: resolvedHelperURL.path,
                locationStatus: locationStatus,
                helperExists: helperExists,
                helperExecutable: helperExecutable,
                updatedSymlink: false,
                errorMessage: "Could not prepare helper directory: \(error.localizedDescription)"
            )
        }

        let desiredTarget = resolvedHelperURL.path
        if let currentTarget = try? FileManager.default.destinationOfSymbolicLink(atPath: stableHelperURL.path),
           currentTarget == desiredTarget {
            return MCPHelperSymlinkResult(
                stablePath: stableHelperURL.path,
                targetPath: desiredTarget,
                locationStatus: locationStatus,
                helperExists: helperExists,
                helperExecutable: helperExecutable,
                updatedSymlink: false
            )
        }

        // Atomic replace: create temporary symlink in same directory, then rename(2) over the destination.
        let tempLinkURL = binDir.appendingPathComponent(".devdock-mcp-\(UUID().uuidString)")
        let created = desiredTarget.withCString { targetC in
            tempLinkURL.path.withCString { linkC in
                symlink(targetC, linkC)
            }
        }
        guard created == 0 else {
            let err = POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO)
            return MCPHelperSymlinkResult(
                stablePath: stableHelperURL.path,
                targetPath: desiredTarget,
                locationStatus: locationStatus,
                helperExists: helperExists,
                helperExecutable: helperExecutable,
                updatedSymlink: false,
                errorMessage: "Could not create helper symlink: \(err.localizedDescription)"
            )
        }

        let renamed = tempLinkURL.path.withCString { src in
            stableHelperURL.path.withCString { dst in
                rename(src, dst)
            }
        }
        guard renamed == 0 else {
            let err = POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO)
            try? FileManager.default.removeItem(at: tempLinkURL)
            return MCPHelperSymlinkResult(
                stablePath: stableHelperURL.path,
                targetPath: desiredTarget,
                locationStatus: locationStatus,
                helperExists: helperExists,
                helperExecutable: helperExecutable,
                updatedSymlink: false,
                errorMessage: "Could not replace helper symlink: \(err.localizedDescription)"
            )
        }

        return MCPHelperSymlinkResult(
            stablePath: stableHelperURL.path,
            targetPath: desiredTarget,
            locationStatus: locationStatus,
            helperExists: helperExists,
            helperExecutable: helperExecutable,
            updatedSymlink: true
        )
    }

    /// Runs `<helperPath> --check` via `Process` (no shell) with a hard timeout.
    public static func runSelfCheck(
        helperPath: String = defaultStableHelperURL().path,
        timeout: TimeInterval = selfCheckTimeoutSeconds
    ) async -> MCPSelfCheckResult {
        await Task.detached(priority: .userInitiated) {
            runSelfCheckSync(helperPath: helperPath, timeout: timeout)
        }.value
    }

    public static func runSelfCheckSync(
        helperPath: String = defaultStableHelperURL().path,
        timeout: TimeInterval = selfCheckTimeoutSeconds
    ) -> MCPSelfCheckResult {
        guard FileManager.default.isExecutableFile(atPath: helperPath) else {
            return MCPSelfCheckResult(
                succeeded: false,
                output: "Helper not found or not executable at \(helperPath)"
            )
        }

        let process = Process()
        process.executableURL = URL(fileURLWithPath: helperPath)
        process.arguments = ["--check"]

        let outPipe = Pipe()
        let errPipe = Pipe()
        process.standardOutput = outPipe
        process.standardError = errPipe
        process.standardInput = Pipe()

        let exited = DispatchSemaphore(value: 0)
        process.terminationHandler = { _ in
            exited.signal()
        }

        do {
            try process.run()
        } catch {
            return MCPSelfCheckResult(succeeded: false, output: "Failed to run self-check: \(error.localizedDescription)")
        }

        if exited.wait(timeout: .now() + timeout) == .timedOut {
            process.terminate()
            if exited.wait(timeout: .now() + 0.5) == .timedOut {
                kill(process.processIdentifier, SIGKILL)
                _ = exited.wait(timeout: .now() + 0.5)
            }
            return MCPSelfCheckResult(succeeded: false, output: "Self-check timed out after \(Int(timeout))s.")
        }

        let outData = outPipe.fileHandleForReading.readDataToEndOfFile()
        let errData = errPipe.fileHandleForReading.readDataToEndOfFile()
        let stdout = String(decoding: outData, as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines)
        let stderr = String(decoding: errData, as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines)
        let combined = [stdout, stderr].filter { !$0.isEmpty }.joined(separator: "\n")

        return MCPSelfCheckResult(
            succeeded: process.terminationStatus == 0,
            output: combined.isEmpty ? (process.terminationStatus == 0 ? "OK" : "Exited with status \(process.terminationStatus)") : combined
        )
    }
}
