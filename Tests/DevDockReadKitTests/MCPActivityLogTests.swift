import Foundation
import Testing
@testable import DevDockReadKit

@Suite("MCPActivityLog Tests")
struct MCPActivityLogTests {
    private func makeTempDir() throws -> URL {
        let dir = FileManager.default.temporaryDirectory
            .appendingPathComponent("devdock-activity-log-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    @Test("Creates log file with 0600 permissions, writes JSONL, and reads newest first")
    func testWritePermissionsAndRead() throws {
        let dir = try makeTempDir()
        defer { try? FileManager.default.removeItem(at: dir) }
        let logURL = dir.appendingPathComponent("mcp-activity.log")

        let e1 = MCPActivityEntry(ts: "2026-12-19T01:00:00Z", client: "Cursor/1.0", tool: "list_profiles", outcome: .ok, resultCount: 3)
        let e2 = MCPActivityEntry(ts: "2026-12-19T01:01:00Z", client: "Claude Desktop/0.9", tool: "search", outcome: .disabled)
        let e3 = MCPActivityEntry(ts: "2026-12-19T01:02:00Z", client: "bad\nline", tool: "get_project", outcome: .error)

        try MCPActivityLog.append(e1, to: logURL)
        try MCPActivityLog.append(e2, to: logURL)
        try MCPActivityLog.append(e3, to: logURL)

        let attrs = try FileManager.default.attributesOfItem(atPath: logURL.path)
        let posix = try #require((attrs[.posixPermissions] as? NSNumber)?.intValue)
        #expect(posix == 0o600)

        let recent = MCPActivityLog.readRecent(limit: 10, from: logURL)
        #expect(recent.count == 3)
        #expect(recent[0].tool == "get_project")
        #expect(recent[0].client == "badline") // control char stripped
        #expect(recent[0].outcome == .error)
        #expect(recent[1].outcome == .disabled)
        #expect(recent[1].resultCount == nil)
        #expect(recent[2].outcome == .ok)
        #expect(recent[2].resultCount == 3)

        // Ensure raw JSONL contains only expected keys
        let raw = try String(contentsOf: logURL, encoding: .utf8)
        let firstLine = try #require(raw.split(separator: "\n").first)
        let dict = try #require(try JSONSerialization.jsonObject(with: Data(firstLine.utf8)) as? [String: Any])
        #expect(Set(dict.keys).isSubset(of: ["ts", "client", "tool", "outcome", "resultCount"]))
    }

    @Test("Tolerates missing file, corrupt lines, and partial trailing lines")
    func testCorruptAndPartialLines() throws {
        let dir = try makeTempDir()
        defer { try? FileManager.default.removeItem(at: dir) }
        let logURL = dir.appendingPathComponent("mcp-activity.log")

        #expect(MCPActivityLog.readRecent(limit: 50, from: logURL).isEmpty)

        let mixed = """
        {"ts":"2026-12-19T01:00:00Z","client":"c1","tool":"list_profiles","outcome":"ok","resultCount":2}
        not json at all
        {"ts":"2026-12-19T01:01:00Z","client":"c2","tool":"search","outcome":"ok","resultCount":5}
        {"ts":"2026-12-19T01:02:00Z","client":"trunc
        """
        try mixed.write(to: logURL, atomically: true, encoding: .utf8)

        let entries = MCPActivityLog.readRecent(limit: 50, from: logURL)
        #expect(entries.count == 2)
        #expect(entries[0].tool == "search")
        #expect(entries[1].tool == "list_profiles")
    }

    @Test("Rotates file exceeding maxBytes keeping newest retained lines")
    func testRotation() throws {
        let dir = try makeTempDir()
        defer { try? FileManager.default.removeItem(at: dir) }
        let logURL = dir.appendingPathComponent("mcp-activity.log")

        // Write 800 lines with small test threshold to exercise real rotation cleanly.
        var initial = ""
        for i in 1...800 {
            initial += "{\"ts\":\"2026-12-19T00:00:00Z\",\"client\":\"client-\(i)\",\"tool\":\"list_projects\",\"outcome\":\"ok\",\"resultCount\":\(i)}\n"
        }
        try initial.write(to: logURL, atomically: true, encoding: .utf8)

        let finalEntry = MCPActivityEntry(ts: "2026-12-19T02:00:00Z", client: "client-801", tool: "list_projects", outcome: .ok, resultCount: 801)
        try MCPActivityLog.append(finalEntry, to: logURL, maxBytes: 4096, retainLines: 50)

        let entries = MCPActivityLog.readRecent(limit: 100, from: logURL)
        #expect(entries.count == 50)
        #expect(entries[0].client == "client-801")
        #expect(entries[49].client == "client-752")

        let attrs = try FileManager.default.attributesOfItem(atPath: logURL.path)
        let posix = try #require((attrs[.posixPermissions] as? NSNumber)?.intValue)
        #expect(posix == 0o600)
    }

    @Test("Clear deletes the log file safely")
    func testClear() throws {
        let dir = try makeTempDir()
        defer { try? FileManager.default.removeItem(at: dir) }
        let logURL = dir.appendingPathComponent("mcp-activity.log")

        // Clearing nonexistent file does not throw
        try MCPActivityLog.clear(at: logURL)

        try MCPActivityLog.append(
            MCPActivityEntry(client: "test", tool: "list_profiles", outcome: .ok, resultCount: 1),
            to: logURL
        )
        #expect(FileManager.default.fileExists(atPath: logURL.path))
        try MCPActivityLog.clear(at: logURL)
        #expect(!FileManager.default.fileExists(atPath: logURL.path))
    }
}
