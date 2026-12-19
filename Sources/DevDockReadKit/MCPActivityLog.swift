import Darwin
import Foundation

public enum MCPActivityOutcome: String, Codable, Equatable, Sendable {
    case ok
    case disabled
    case error
}

public struct MCPActivityEntry: Codable, Equatable, Sendable {
    public let ts: String
    public let client: String
    public let tool: String
    public let outcome: MCPActivityOutcome
    public let resultCount: Int?

    public init(
        ts: String = MCPActivityLog.formatTimestamp(Date()),
        client: String,
        tool: String,
        outcome: MCPActivityOutcome,
        resultCount: Int? = nil
    ) {
        self.ts = ts
        self.client = MCPActivityLog.sanitizeLabel(client, fallback: "unknown", maxLength: 80)
        self.tool = MCPActivityLog.sanitizeLabel(tool, fallback: "unknown", maxLength: 64)
        self.outcome = outcome
        self.resultCount = resultCount
    }
}

public enum MCPActivityLog {
    public static let maxFileBytes: Int64 = 512 * 1024
    public static let retainedLinesAfterRotation = 500
    public static let filePermissions: mode_t = 0o600

    public static func defaultLogURL() -> URL {
        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSHomeDirectory()).appendingPathComponent("Library/Application Support", isDirectory: true)
        return appSupport
            .appendingPathComponent("DevDock", isDirectory: true)
            .appendingPathComponent("mcp-activity.log")
    }

    /// Formats a date as UTC ISO-8601 (`2026-12-19T03:00:00Z`).
    public static func formatTimestamp(_ date: Date) -> String {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime]
        formatter.timeZone = TimeZone(secondsFromGMT: 0)
        return formatter.string(from: date)
    }

    /// Sanitizes client/tool identifiers so control characters or overly long strings cannot corrupt JSONL.
    public static func sanitizeLabel(_ raw: String, fallback: String, maxLength: Int) -> String {
        let scalars = raw.unicodeScalars.filter { scalar in
            scalar.value >= 0x20 && scalar.value != 0x7F
        }
        let cleaned = String(String.UnicodeScalarView(scalars))
            .trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleaned.isEmpty else { return fallback }
        if cleaned.count > maxLength {
            return String(cleaned.prefix(maxLength))
        }
        return cleaned
    }

    /// Best-effort append of a single JSON line with `O_APPEND` and mode `0600`.
    /// Never throws and never writes to stdout.
    public static func appendBestEffort(_ entry: MCPActivityEntry, to url: URL = defaultLogURL()) {
        do {
            try append(entry, to: url)
        } catch {
            if let data = "devdock-mcp: failed to append activity log: \(error.localizedDescription)\n".data(using: .utf8) {
                FileHandle.standardError.write(data)
            }
        }
    }

    public static func append(
        _ entry: MCPActivityEntry,
        to url: URL = defaultLogURL(),
        maxBytes: Int64 = maxFileBytes,
        retainLines: Int = retainedLinesAfterRotation
    ) throws {
        let dir = url.deletingLastPathComponent()
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)

        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        var lineData = try encoder.encode(entry)
        lineData.append(0x0A) // '\n'

        let fd = url.path.withCString { cPath in
            open(cPath, O_WRONLY | O_CREAT | O_APPEND, filePermissions)
        }
        guard fd >= 0 else {
            throw POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO)
        }

        // Enforce 0600 even if the file previously existed with broader permissions.
        _ = fchmod(fd, filePermissions)

        let writeSucceeded: Bool = lineData.withUnsafeBytes { rawBuffer in
            guard let base = rawBuffer.baseAddress, rawBuffer.count > 0 else { return true }
            let written = write(fd, base, rawBuffer.count)
            return written == rawBuffer.count
        }
        let writeErrno = errno

        var st = stat()
        let currentSize: Int64 = (fstat(fd, &st) == 0) ? st.st_size : 0
        close(fd)

        guard writeSucceeded else {
            throw POSIXError(POSIXErrorCode(rawValue: writeErrno) ?? .EIO)
        }

        if currentSize > maxBytes {
            try rotateIfNeeded(at: url, maxBytes: maxBytes, retainLines: retainLines)
        }
    }

    public static func rotateIfNeeded(
        at url: URL = defaultLogURL(),
        maxBytes: Int64 = maxFileBytes,
        retainLines: Int = retainedLinesAfterRotation
    ) throws {
        guard let attrs = try? FileManager.default.attributesOfItem(atPath: url.path),
              let size = (attrs[.size] as? NSNumber)?.int64Value,
              size > maxBytes else {
            return
        }

        guard let data = try? Data(contentsOf: url) else { return }
        let lines = data.split(separator: 0x0A, omittingEmptySubsequences: true)
        let kept = lines.suffix(max(1, retainLines))
        var rotated = Data()
        for line in kept {
            rotated.append(contentsOf: line)
            rotated.append(0x0A)
        }

        let tempURL = url.deletingLastPathComponent()
            .appendingPathComponent(".mcp-activity-\(UUID().uuidString).tmp")
        let fd = tempURL.path.withCString { cPath in
            open(cPath, O_WRONLY | O_CREAT | O_EXCL, filePermissions)
        }
        guard fd >= 0 else {
            throw POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO)
        }
        _ = fchmod(fd, filePermissions)
        let ok: Bool = rotated.withUnsafeBytes { rawBuffer in
            guard let base = rawBuffer.baseAddress, rawBuffer.count > 0 else { return true }
            return write(fd, base, rawBuffer.count) == rawBuffer.count
        }
        close(fd)

        guard ok else {
            try? FileManager.default.removeItem(at: tempURL)
            throw POSIXError(.EIO)
        }

        let renamed = tempURL.path.withCString { src in
            url.path.withCString { dst in
                rename(src, dst)
            }
        }
        if renamed != 0 {
            try? FileManager.default.removeItem(at: tempURL)
            throw POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO)
        }
    }

    /// Reads up to `limit` most recent valid entries (newest first). Tolerates missing files and corrupt/partial lines.
    public static func readRecent(limit: Int = 50, from url: URL = defaultLogURL()) -> [MCPActivityEntry] {
        guard limit > 0,
              FileManager.default.fileExists(atPath: url.path),
              let data = try? Data(contentsOf: url) else {
            return []
        }

        let decoder = JSONDecoder()
        let rawLines = data.split(separator: 0x0A, omittingEmptySubsequences: true)
        var parsed: [MCPActivityEntry] = []
        parsed.reserveCapacity(min(limit, rawLines.count))

        for line in rawLines.reversed() {
            if let entry = try? decoder.decode(MCPActivityEntry.self, from: Data(line)) {
                parsed.append(entry)
                if parsed.count >= limit {
                    break
                }
            }
        }
        return parsed
    }

    public static func clear(at url: URL = defaultLogURL()) throws {
        guard FileManager.default.fileExists(atPath: url.path) else { return }
        try FileManager.default.removeItem(at: url)
    }
}
