import Foundation
import Testing
@testable import DevDockCore

@Suite("MCPConfigMerger Tests")
struct MCPConfigMergerTests {
    private let stablePath = "/Users/me/Library/Application Support/DevDock/bin/devdock-mcp"
    private let directClients: [MCPClientSpec] = MCPClientSpec.all.filter(\.supportsDirectConnect)

    private func makeTempDir() throws -> URL {
        let dir = FileManager.default.temporaryDirectory
            .appendingPathComponent("devdock-config-merger-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    @Test("Connects cleanly when file does not exist for every direct client")
    func testNoExistingFile() throws {
        for client in directClients {
            let dir = try makeTempDir()
            defer { try? FileManager.default.removeItem(at: dir) }
            let url = dir.appendingPathComponent("config.json")

            #expect(MCPConfigMerger.connectionState(for: client, commandPath: stablePath, configURL: url) == .disconnected)
            let preview = try MCPConfigMerger.previewConnect(client: client, commandPath: stablePath, configURL: url)
            #expect(preview.hasChanges)
            #expect(preview.backupPath == nil)

            let backup = try MCPConfigMerger.apply(preview)
            #expect(backup == nil)

            #expect(MCPConfigMerger.connectionState(for: client, commandPath: stablePath, configURL: url) == .connected)

            let data = try Data(contentsOf: url)
            let root = try #require(try JSONSerialization.jsonObject(with: data) as? [String: Any])
            let servers = try #require(root[client.rootKey] as? [String: Any])
            let entry = try #require(servers["devdock"] as? [String: Any])
            #expect(entry["command"] as? String == stablePath)
            if client.id == .vsCode {
                #expect(client.rootKey == "servers")
                #expect(entry["type"] as? String == "stdio")
            } else {
                #expect(client.rootKey == "mcpServers")
                #expect(entry["type"] == nil)
            }

            let attrs = try FileManager.default.attributesOfItem(atPath: url.path)
            #expect((attrs[.posixPermissions] as? NSNumber)?.intValue == 0o600)
        }
    }

    @Test("Tolerates empty config file and creates backup before writing")
    func testEmptyFileAndBackup() throws {
        for client in directClients {
            let dir = try makeTempDir()
            defer { try? FileManager.default.removeItem(at: dir) }
            let url = dir.appendingPathComponent("config.json")
            try "   \n ".write(to: url, atomically: true, encoding: .utf8)

            let preview = try MCPConfigMerger.previewConnect(client: client, commandPath: stablePath, configURL: url)
            #expect(preview.hasChanges)
            let backupURL = try #require(try MCPConfigMerger.apply(preview))
            #expect(FileManager.default.fileExists(atPath: backupURL.path))
            #expect(MCPConfigMerger.connectionState(for: client, commandPath: stablePath, configURL: url) == .connected)
        }
    }

    @Test("Preserves other servers and top-level keys, and handles duplicate/stale devdock path")
    func testMergePreservesOthersAndUpdatesStalePath() throws {
        for client in directClients {
            let dir = try makeTempDir()
            defer { try? FileManager.default.removeItem(at: dir) }
            let url = dir.appendingPathComponent("config.json")

            let initial: [String: Any] = [
                "theme": "dark",
                client.rootKey: [
                    "filesystem": ["command": "npx", "args": ["-y", "fs"]],
                    "devdock": ["command": "/old/path/devdock-mcp"]
                ]
            ]
            let data = try JSONSerialization.data(withJSONObject: initial, options: [.prettyPrinted])
            try data.write(to: url)

            #expect(MCPConfigMerger.connectionState(for: client, commandPath: stablePath, configURL: url) == .differentPath(existingCommand: "/old/path/devdock-mcp"))

            let preview = try MCPConfigMerger.previewConnect(client: client, commandPath: stablePath, configURL: url)
            #expect(preview.hasChanges)
            _ = try MCPConfigMerger.apply(preview)

            let updated = try #require(try JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? [String: Any])
            #expect(updated["theme"] as? String == "dark")
            let servers = try #require(updated[client.rootKey] as? [String: Any])
            #expect(servers["filesystem"] != nil)
            #expect((servers["devdock"] as? [String: Any])?["command"] as? String == stablePath)

            // Idempotency: previewing again reports no changes
            let repeatPreview = try MCPConfigMerger.previewConnect(client: client, commandPath: stablePath, configURL: url)
            #expect(!repeatPreview.hasChanges)
            #expect(try MCPConfigMerger.apply(repeatPreview) == nil)

            // Disconnect removes ONLY devdock and preserves filesystem + theme
            let disconnectPreview = try MCPConfigMerger.previewDisconnect(client: client, configURL: url)
            #expect(disconnectPreview.hasChanges)
            _ = try MCPConfigMerger.apply(disconnectPreview)

            let afterDisconnect = try #require(try JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? [String: Any])
            #expect(afterDisconnect["theme"] as? String == "dark")
            let remaining = try #require(afterDisconnect[client.rootKey] as? [String: Any])
            #expect(remaining["filesystem"] != nil)
            #expect(remaining["devdock"] == nil)
            #expect(MCPConfigMerger.connectionState(for: client, commandPath: stablePath, configURL: url) == .disconnected)
        }
    }

    @Test("Refuses to modify invalid JSON or non-object servers key")
    func testInvalidJSONRefused() throws {
        for client in directClients {
            let dir = try makeTempDir()
            defer { try? FileManager.default.removeItem(at: dir) }
            let url = dir.appendingPathComponent("config.json")
            try "{ not valid json".write(to: url, atomically: true, encoding: .utf8)

            let state = MCPConfigMerger.connectionState(for: client, commandPath: stablePath, configURL: url)
            if case .invalidJSON = state {
                // expected
            } else {
                Issue.record("Expected invalidJSON state, got \(state)")
            }

            do {
                _ = try MCPConfigMerger.previewConnect(client: client, commandPath: stablePath, configURL: url)
                Issue.record("Expected invalidJSON error")
            } catch let error as MCPConfigMergerError {
                if case .invalidJSON = error {
                    // expected
                } else {
                    Issue.record("Unexpected error: \(error)")
                }
            }
            // File content untouched
            #expect(try String(contentsOf: url, encoding: .utf8) == "{ not valid json")
        }
    }

    @Test("configJSON(for:) produces valid client-specific snippet for every client")
    func testClientSpecificConfigJSON() throws {
        for spec in MCPClientSpec.all where spec.supportsDirectConnect {
            let snippet = MCPConfigMerger.configJSON(for: spec, commandPath: stablePath)
            let data = try #require(snippet.data(using: .utf8))
            let root = try #require(try JSONSerialization.jsonObject(with: data) as? [String: Any])
            let servers = try #require(root[spec.rootKey] as? [String: Any])
            let entry = try #require(servers["devdock"] as? [String: Any])
            #expect(entry["command"] as? String == stablePath)
            if spec.id == .vsCode {
                #expect(spec.rootKey == "servers")
                #expect(root["mcpServers"] == nil)
                #expect(entry["type"] as? String == "stdio")
            } else {
                #expect(spec.rootKey == "mcpServers")
                #expect(root["servers"] == nil)
                #expect(entry["type"] == nil)
            }
        }
    }

    @Test("Claude Code is copy-only and builds valid POSIX single-quoted CLI command")
    func testClaudeCodeCopyOnly() throws {
        let spec = MCPClientSpec.spec(for: .claudeCode)
        #expect(!spec.supportsDirectConnect)
        #expect(MCPConfigMerger.connectionState(for: spec, commandPath: stablePath) == .copyOnly)

        let prefix = "claude mcp add --transport stdio --scope user devdock -- "
        let testPaths = [
            "/tmp/path with spaces/devdock-mcp",
            "/tmp/with\"doublequote/devdock-mcp",
            "/tmp/with'singlequote/devdock-mcp",
            "/tmp/$HOME/devdock-mcp",
            "/tmp/with`backtick`/devdock-mcp",
            "/tmp/with\\backslash/devdock-mcp",
            "/tmp/café-日本語/devdock-mcp"
        ]

        for path in testPaths {
            let cmd = spec.claudeCodeAddCommand(commandPath: path)
            #expect(cmd.hasPrefix(prefix))
            let quotedArg = String(cmd.dropFirst(prefix.count))

            for shell in ["/bin/sh", "/bin/zsh"] {
                let proc = Process()
                proc.executableURL = URL(fileURLWithPath: shell)
                proc.arguments = ["-c", "printf '%s' \(quotedArg)"]
                let out = Pipe()
                proc.standardOutput = out
                proc.standardError = Pipe()
                try proc.run()
                let data = out.fileHandleForReading.readDataToEndOfFile()
                proc.waitUntilExit()
                #expect(proc.terminationStatus == 0, "\(shell) failed for path \(path)")
                #expect(String(decoding: data, as: UTF8.self) == path, "\(shell) round-trip mismatch for \(path)")
            }
        }

        #expect(throws: MCPConfigMergerError.clientDoesNotSupportDirectConnect) {
            _ = try MCPConfigMerger.previewConnect(client: spec, commandPath: stablePath)
        }
    }
}
