import DevDockReadKit
import Foundation
import Testing
@testable import DevDockCore

@Suite("MCPWriteSocket Tests")
struct MCPWriteSocketTests {
    @MainActor
    private func makeTempStore() throws -> (DevDockStore, URL) {
        let dir = FileManager.default.temporaryDirectory
            .appendingPathComponent("dd-w-\(UUID().uuidString.prefix(8))", isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let dbPath = dir.appendingPathComponent("test.sqlite").path
        let db = try DatabaseManager(databasePath: dbPath)
        let store = try DevDockStore(database: db, keychain: InMemoryCredentialStore())
        return (store, dir)
    }

    @Test("Client returns appNotRunning when Unix socket does not exist")
    func testAppNotRunningWhenSocketMissing() {
        let missing = FileManager.default.temporaryDirectory
            .appendingPathComponent("no-sock-\(UUID().uuidString.prefix(8)).sock")
        #expect(throws: MCPWriteIPCError.appNotRunning) {
            _ = try MCPWriteIPC.send(
                MCPWriteRequest(action: .addNote, client: "test", projectId: "p", title: "t", body: "b"),
                to: missing
            )
        }
    }

    @Test("Server enforces 0600 permissions, consent gates, add_note, and toggle_checklist_item round-trip")
    @MainActor
    func testSocketRoundTripAndConsentGates() async throws {
        let (store, dir) = try makeTempStore()
        defer { try? FileManager.default.removeItem(at: dir) }
        let socketURL = dir.appendingPathComponent("w.sock")

        let ws = try #require(store.workspaces.first)
        let project = try store.createProject(workspaceId: ws.id, name: "Socket Demo", status: .inProgress)

        let server = MCPWriteSocketServer(socketURL: socketURL) { req in
            await MainActor.run {
                store.handleMCPWriteRequest(req)
            }
        }
        try server.start()
        defer { server.stop() }

        // Verify socket file permissions are strictly 0600.
        let attrs = try FileManager.default.attributesOfItem(atPath: socketURL.path)
        let mode = try #require((attrs[.posixPermissions] as? NSNumber)?.intValue)
        #expect(mode == 0o600)

        // 1) Both flags OFF -> disabled error
        let rDisabled1 = try await sendAsync(
            MCPWriteRequest(action: .addNote, client: "test/1", projectId: project.id, title: "N1", body: "- [ ] Item A"),
            to: socketURL
        )
        #expect(!rDisabled1.ok)
        #expect(rDisabled1.errorOutcome == .disabled)

        // 2) Read ON, write OFF -> writeAccessDisabled
        try store.database.setSetting("true", forKey: ReadOnlyDatabaseReader.consentSettingKey)
        let rDisabled2 = try await sendAsync(
            MCPWriteRequest(action: .addNote, client: "test/1", projectId: project.id, title: "N1", body: "- [ ] Item A"),
            to: socketURL
        )
        #expect(!rDisabled2.ok)
        #expect(rDisabled2.errorOutcome == .disabled)
        #expect(rDisabled2.error == ReadKitError.writeAccessDisabled.localizedDescription)

        // 3) Both ON -> add_note succeeds
        try store.database.setSetting("true", forKey: ReadOnlyDatabaseReader.writeConsentSettingKey)
        let rAdd = try await sendAsync(
            MCPWriteRequest(action: .addNote, client: "test/1", projectId: project.id, title: "N1", body: "Intro\n- [ ] Item A", tags: ["mcp"]),
            to: socketURL
        )
        #expect(rAdd.ok)
        let noteJSON = try #require(rAdd.resultJSON?.data(using: .utf8))
        let noteObj = try #require(try JSONSerialization.jsonObject(with: noteJSON) as? [String: Any])
        let noteId = try #require(noteObj["id"] as? String)
        let createdNote = try #require(store.projectNotes.first(where: { $0.id == noteId }))
        #expect(createdNote.tags == ["mcp"])

        // 4) toggle_checklist_item marks Item A done
        let parsed = NoteChecklistParser.parseChecklistItems(in: createdNote.content)
        let itemID = try #require(parsed.first?.id)
        let rToggle = try await sendAsync(
            MCPWriteRequest(action: .toggleChecklistItem, client: "test/1", noteId: noteId, itemId: itemID, done: true),
            to: socketURL
        )
        #expect(rToggle.ok)
        let updatedNote = try #require(store.projectNotes.first(where: { $0.id == noteId }))
        #expect(updatedNote.content.contains("- [x] Item A"))

        // 5) Stale itemId rejected cleanly
        let rStale = try await sendAsync(
            MCPWriteRequest(action: .toggleChecklistItem, client: "test/1", noteId: noteId, itemId: "1:deadbeef", done: false),
            to: socketURL
        )
        #expect(!rStale.ok)
        #expect(rStale.error?.contains("changed") == true)
    }

    private func sendAsync(_ req: MCPWriteRequest, to socketURL: URL) async throws -> MCPWriteResponse {
        try await Task.detached(priority: .userInitiated) {
            try MCPWriteIPC.send(req, to: socketURL)
        }.value
    }
}
