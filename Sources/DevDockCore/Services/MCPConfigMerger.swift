import Darwin
import Foundation

public enum MCPClientID: String, CaseIterable, Identifiable, Sendable {
    case claudeDesktop
    case cursor
    case vsCode
    case lmStudio
    case claudeCode

    public var id: String { rawValue }
}

public struct MCPClientSpec: Identifiable, Equatable, Sendable {
    public let id: MCPClientID
    public let displayName: String
    public let supportsDirectConnect: Bool
    public let configRelativePath: String? // relative to NSHomeDirectory()
    public let rootKey: String
    public let includeStdioType: Bool
    public let docsURL: String
    public let isLocalOfflineFriendly: Bool

    public func configURL(homeDirectory: URL = FileManager.default.homeDirectoryForCurrentUser) -> URL? {
        guard let configRelativePath else { return nil }
        return homeDirectory.appendingPathComponent(configRelativePath)
    }

    public func entryDictionary(commandPath: String) -> [String: Any] {
        if includeStdioType {
            return ["type": "stdio", "command": commandPath]
        }
        return ["command": commandPath]
    }

    public static func posixSingleQuote(_ raw: String) -> String {
        "'" + raw.replacingOccurrences(of: "'", with: "'\\''") + "'"
    }

    public func claudeCodeAddCommand(commandPath: String) -> String {
        "claude mcp add --transport stdio --scope user devdock -- \(Self.posixSingleQuote(commandPath))"
    }

    public static let all: [MCPClientSpec] = [
        MCPClientSpec(
            id: .claudeDesktop,
            displayName: "Claude Desktop",
            supportsDirectConnect: true,
            configRelativePath: "Library/Application Support/Claude/claude_desktop_config.json",
            rootKey: "mcpServers",
            includeStdioType: false,
            docsURL: "https://modelcontextprotocol.io/quickstart/user",
            isLocalOfflineFriendly: false
        ),
        MCPClientSpec(
            id: .cursor,
            displayName: "Cursor",
            supportsDirectConnect: true,
            configRelativePath: ".cursor/mcp.json",
            rootKey: "mcpServers",
            includeStdioType: false,
            docsURL: "https://docs.cursor.com/context/model-context-protocol",
            isLocalOfflineFriendly: false
        ),
        MCPClientSpec(
            id: .vsCode,
            displayName: "VS Code",
            supportsDirectConnect: true,
            configRelativePath: "Library/Application Support/Code/User/mcp.json",
            rootKey: "servers",
            includeStdioType: true,
            docsURL: "https://code.visualstudio.com/docs/copilot/chat/mcp-servers",
            isLocalOfflineFriendly: false
        ),
        MCPClientSpec(
            id: .lmStudio,
            displayName: "LM Studio",
            supportsDirectConnect: true,
            configRelativePath: ".lmstudio/mcp.json",
            rootKey: "mcpServers",
            includeStdioType: false,
            docsURL: "https://lmstudio.ai/docs/app/mcp",
            isLocalOfflineFriendly: true
        ),
        MCPClientSpec(
            id: .claudeCode,
            displayName: "Claude Code",
            supportsDirectConnect: false,
            configRelativePath: nil,
            rootKey: "mcpServers",
            includeStdioType: false,
            docsURL: "https://docs.anthropic.com/en/docs/claude-code/mcp",
            isLocalOfflineFriendly: false
        )
    ]

    public static func spec(for id: MCPClientID) -> MCPClientSpec {
        all.first(where: { $0.id == id }) ?? all[0]
    }
}

public enum MCPClientConnectionState: Equatable, Sendable {
    case disconnected
    case connected
    case differentPath(existingCommand: String)
    case invalidJSON(message: String)
    case copyOnly
}

public enum MCPConfigMergerError: Error, LocalizedError, Equatable, Sendable {
    case clientDoesNotSupportDirectConnect
    case invalidJSON(String)
    case rootNotObject
    case serversKeyNotObject(String)
    case ioFailed(String)

    public var errorDescription: String? {
        switch self {
        case .clientDoesNotSupportDirectConnect:
            return "This client is configured via its CLI command instead of editing its config file."
        case .invalidJSON(let detail):
            return "Existing config file contains invalid JSON and was not modified: \(detail)"
        case .rootNotObject:
            return "Existing config file root must be a JSON object and was not modified."
        case .serversKeyNotObject(let key):
            return "Existing '\(key)' field is not a JSON object and was not modified."
        case .ioFailed(let detail):
            return "Failed to update config file: \(detail)"
        }
    }
}

public struct MCPConfigPreview: Equatable, Sendable {
    public let client: MCPClientSpec
    public let configURL: URL
    public let isDisconnect: Bool
    public let existingJSON: String
    public let proposedJSON: String
    public let backupPath: String?
    public let hasChanges: Bool

    public init(
        client: MCPClientSpec,
        configURL: URL,
        isDisconnect: Bool,
        existingJSON: String,
        proposedJSON: String,
        backupPath: String?,
        hasChanges: Bool
    ) {
        self.client = client
        self.configURL = configURL
        self.isDisconnect = isDisconnect
        self.existingJSON = existingJSON
        self.proposedJSON = proposedJSON
        self.backupPath = backupPath
        self.hasChanges = hasChanges
    }
}

public enum MCPConfigMerger {
    public static let serverKey = "devdock"

    public static func genericConfigJSON(commandPath: String) -> String {
        let object: [String: Any] = [
            "mcpServers": [
                serverKey: ["command": commandPath]
            ]
        ]
        return serializeJSON(object) ?? ""
    }

    /// Produces a client-specific JSON snippet matching that client's root key and entry shape
    /// (e.g. VS Code uses `"servers"` with `"type": "stdio"`).
    public static func configJSON(for spec: MCPClientSpec, commandPath: String) -> String {
        let object: [String: Any] = [
            spec.rootKey: [
                serverKey: spec.entryDictionary(commandPath: commandPath)
            ]
        ]
        return serializeJSON(object) ?? ""
    }

    public static func connectionState(
        for client: MCPClientSpec,
        commandPath: String,
        configURL: URL? = nil
    ) -> MCPClientConnectionState {
        guard client.supportsDirectConnect else { return .copyOnly }
        guard let url = configURL ?? client.configURL() else { return .disconnected }
        guard FileManager.default.fileExists(atPath: url.path) else { return .disconnected }

        let root: [String: Any]
        do {
            let raw = try Data(contentsOf: url)
            guard let parsed = try parseRootObject(from: raw) else {
                return .disconnected
            }
            root = parsed
        } catch let error as MCPConfigMergerError {
            return .invalidJSON(message: error.localizedDescription)
        } catch {
            return .invalidJSON(message: error.localizedDescription)
        }

        guard let serversRaw = root[client.rootKey] else {
            return .disconnected
        }
        guard let servers = serversRaw as? [String: Any] else {
            return .invalidJSON(message: MCPConfigMergerError.serversKeyNotObject(client.rootKey).localizedDescription)
        }
        guard let entry = servers[serverKey] as? [String: Any] else {
            return .disconnected
        }
        let existingCommand = entry["command"] as? String ?? ""
        if existingCommand == commandPath {
            if client.includeStdioType {
                return (entry["type"] as? String) == "stdio" ? .connected : .differentPath(existingCommand: existingCommand)
            }
            return .connected
        }
        return .differentPath(existingCommand: existingCommand)
    }

    public static func previewConnect(
        client: MCPClientSpec,
        commandPath: String,
        configURL: URL? = nil
    ) throws -> MCPConfigPreview {
        guard client.supportsDirectConnect, let url = configURL ?? client.configURL() else {
            throw MCPConfigMergerError.clientDoesNotSupportDirectConnect
        }
        let (existingText, rootOpt) = try readExistingFile(at: url)
        var root = rootOpt ?? [:]

        var servers: [String: Any] = [:]
        if let existingServersRaw = root[client.rootKey] {
            guard let existingServers = existingServersRaw as? [String: Any] else {
                throw MCPConfigMergerError.serversKeyNotObject(client.rootKey)
            }
            servers = existingServers
        }

        let newEntry = client.entryDictionary(commandPath: commandPath)
        let alreadyMatches: Bool
        if let current = servers[serverKey] as? [String: Any] {
            alreadyMatches = (current["command"] as? String) == commandPath
                && (!client.includeStdioType || (current["type"] as? String) == "stdio")
                && current.count == newEntry.count
        } else {
            alreadyMatches = false
        }

        servers[serverKey] = newEntry
        root[client.rootKey] = servers

        guard let proposed = serializeJSON(root) else {
            throw MCPConfigMergerError.ioFailed("Failed to encode updated JSON.")
        }

        return MCPConfigPreview(
            client: client,
            configURL: url,
            isDisconnect: false,
            existingJSON: existingText,
            proposedJSON: proposed,
            backupPath: FileManager.default.fileExists(atPath: url.path) ? plannedBackupHint(for: url) : nil,
            hasChanges: !alreadyMatches
        )
    }

    public static func previewDisconnect(
        client: MCPClientSpec,
        configURL: URL? = nil
    ) throws -> MCPConfigPreview {
        guard client.supportsDirectConnect, let url = configURL ?? client.configURL() else {
            throw MCPConfigMergerError.clientDoesNotSupportDirectConnect
        }
        let (existingText, rootOpt) = try readExistingFile(at: url)
        guard var root = rootOpt else {
            return MCPConfigPreview(
                client: client,
                configURL: url,
                isDisconnect: true,
                existingJSON: existingText,
                proposedJSON: "{}",
                backupPath: nil,
                hasChanges: false
            )
        }

        guard let existingServersRaw = root[client.rootKey] else {
            return MCPConfigPreview(
                client: client,
                configURL: url,
                isDisconnect: true,
                existingJSON: existingText,
                proposedJSON: serializeJSON(root) ?? existingText,
                backupPath: nil,
                hasChanges: false
            )
        }
        guard var servers = existingServersRaw as? [String: Any] else {
            throw MCPConfigMergerError.serversKeyNotObject(client.rootKey)
        }

        let hadEntry = servers.removeValue(forKey: serverKey) != nil
        root[client.rootKey] = servers

        guard let proposed = serializeJSON(root) else {
            throw MCPConfigMergerError.ioFailed("Failed to encode updated JSON.")
        }

        return MCPConfigPreview(
            client: client,
            configURL: url,
            isDisconnect: true,
            existingJSON: existingText,
            proposedJSON: proposed,
            backupPath: hadEntry ? plannedBackupHint(for: url) : nil,
            hasChanges: hadEntry
        )
    }

    /// Writes the previewed config atomically after creating a timestamped backup of any existing file.
    /// Returns the backup file URL if a backup was created.
    @discardableResult
    public static func apply(
        _ preview: MCPConfigPreview,
        now: Date = Date()
    ) throws -> URL? {
        guard preview.hasChanges else { return nil }
        let url = preview.configURL
        let dir = url.deletingLastPathComponent()

        do {
            try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        } catch {
            throw MCPConfigMergerError.ioFailed(error.localizedDescription)
        }

        var backupURL: URL?
        if FileManager.default.fileExists(atPath: url.path) {
            let createdBackup = makeBackupURL(for: url, now: now)
            do {
                if FileManager.default.fileExists(atPath: createdBackup.path) {
                    try FileManager.default.removeItem(at: createdBackup)
                }
                try FileManager.default.copyItem(at: url, to: createdBackup)
                try? FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: createdBackup.path)
                backupURL = createdBackup
            } catch {
                throw MCPConfigMergerError.ioFailed("Could not back up existing config: \(error.localizedDescription)")
            }
        }

        guard let outputData = (preview.proposedJSON + "\n").data(using: .utf8) else {
            throw MCPConfigMergerError.ioFailed("Could not encode config as UTF-8.")
        }

        let tempURL = dir.appendingPathComponent(".\(url.lastPathComponent).\(UUID().uuidString).tmp")
        let fd = tempURL.path.withCString { cPath in
            open(cPath, O_WRONLY | O_CREAT | O_EXCL, 0o600)
        }
        guard fd >= 0 else {
            throw MCPConfigMergerError.ioFailed(POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO).localizedDescription)
        }
        _ = fchmod(fd, 0o600)

        let writeOK: Bool = outputData.withUnsafeBytes { rawBuffer in
            guard let base = rawBuffer.baseAddress, rawBuffer.count > 0 else { return true }
            return write(fd, base, rawBuffer.count) == rawBuffer.count
        }
        let writeErrno = errno
        close(fd)

        guard writeOK else {
            try? FileManager.default.removeItem(at: tempURL)
            throw MCPConfigMergerError.ioFailed(POSIXError(POSIXErrorCode(rawValue: writeErrno) ?? .EIO).localizedDescription)
        }

        let renamed = tempURL.path.withCString { src in
            url.path.withCString { dst in
                rename(src, dst)
            }
        }
        guard renamed == 0 else {
            let err = POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO)
            try? FileManager.default.removeItem(at: tempURL)
            throw MCPConfigMergerError.ioFailed(err.localizedDescription)
        }

        return backupURL
    }

    // MARK: - Helpers

    private static func readExistingFile(at url: URL) throws -> (String, [String: Any]?) {
        guard FileManager.default.fileExists(atPath: url.path) else {
            return ("(file does not exist yet)", nil)
        }
        let data: Data
        do {
            data = try Data(contentsOf: url)
        } catch {
            throw MCPConfigMergerError.ioFailed(error.localizedDescription)
        }
        let rawString = String(decoding: data, as: UTF8.self)
        let parsed = try parseRootObject(from: data)
        return (rawString.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "(empty file)" : rawString, parsed)
    }

    private static func parseRootObject(from data: Data) throws -> [String: Any]? {
        let trimmed = String(decoding: data, as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty {
            return nil
        }
        let obj: Any
        do {
            obj = try JSONSerialization.jsonObject(with: data, options: [])
        } catch {
            throw MCPConfigMergerError.invalidJSON(error.localizedDescription)
        }
        guard let dict = obj as? [String: Any] else {
            throw MCPConfigMergerError.rootNotObject
        }
        return dict
    }

    private static func serializeJSON(_ object: [String: Any]) -> String? {
        guard JSONSerialization.isValidJSONObject(object),
              let data = try? JSONSerialization.data(
                  withJSONObject: object,
                  options: [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
              ) else {
            return nil
        }
        return String(decoding: data, as: UTF8.self)
    }

    private static func plannedBackupHint(for url: URL) -> String {
        "\(url.path).bak.<timestamp>"
    }

    private static func makeBackupURL(for url: URL, now: Date) -> URL {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(secondsFromGMT: 0)
        formatter.dateFormat = "yyyyMMdd-HHmmss"
        return url.deletingLastPathComponent()
            .appendingPathComponent("\(url.lastPathComponent).bak.\(formatter.string(from: now))")
    }
}
