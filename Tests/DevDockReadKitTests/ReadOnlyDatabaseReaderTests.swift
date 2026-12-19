import Foundation
import SQLite3
import Testing
@testable import DevDockReadKit

private let fixtureSchemaSQL = """
PRAGMA journal_mode = WAL;
PRAGMA foreign_keys = ON;
CREATE TABLE workspaces (
    id TEXT PRIMARY KEY,
    name TEXT NOT NULL,
    description TEXT NOT NULL DEFAULT '',
    icon TEXT NOT NULL DEFAULT 'folder.fill',
    color TEXT NOT NULL DEFAULT '#3B82F6',
    is_archived INTEGER NOT NULL DEFAULT 0,
    show_on_global_dashboard INTEGER NOT NULL DEFAULT 1,
    default_github_account_id TEXT,
    default_directory TEXT,
    created_at TEXT NOT NULL,
    updated_at TEXT NOT NULL
);
CREATE TABLE categories (
    id TEXT PRIMARY KEY,
    name TEXT NOT NULL UNIQUE,
    icon TEXT NOT NULL DEFAULT 'tag.fill',
    created_at TEXT NOT NULL
);
CREATE TABLE project_statuses (
    id TEXT PRIMARY KEY,
    name TEXT NOT NULL,
    icon TEXT NOT NULL DEFAULT 'circle.fill',
    color TEXT NOT NULL DEFAULT '#3B82F6',
    is_archived INTEGER NOT NULL DEFAULT 0,
    sort_order INTEGER NOT NULL DEFAULT 100
);
CREATE TABLE ide_configurations (
    id TEXT PRIMARY KEY,
    name TEXT NOT NULL,
    application_path TEXT,
    cli_command TEXT,
    bundle_identifier TEXT,
    icon_name TEXT NOT NULL DEFAULT 'chevron.left.forwardslash.chevron.right',
    is_built_in INTEGER NOT NULL DEFAULT 0,
    created_at TEXT NOT NULL,
    updated_at TEXT NOT NULL
);
CREATE TABLE projects (
    id TEXT PRIMARY KEY,
    workspace_id TEXT NOT NULL,
    category_id TEXT,
    name TEXT NOT NULL,
    description TEXT NOT NULL DEFAULT '',
    icon TEXT NOT NULL DEFAULT 'cube.box.fill',
    directory TEXT,
    ide_id TEXT,
    github_account_id TEXT,
    status TEXT NOT NULL DEFAULT 'idea',
    is_favorite INTEGER NOT NULL DEFAULT 0,
    tags_json TEXT NOT NULL DEFAULT '[]',
    visible_tabs_json TEXT,
    start_date TEXT,
    notes TEXT NOT NULL DEFAULT '',
    landing_page_url TEXT,
    created_at TEXT NOT NULL,
    updated_at TEXT NOT NULL,
    last_opened_at TEXT,
    open_count INTEGER NOT NULL DEFAULT 0
);
CREATE TABLE project_notes (
    id TEXT PRIMARY KEY,
    project_id TEXT NOT NULL,
    title TEXT NOT NULL DEFAULT '',
    content TEXT NOT NULL DEFAULT '',
    color TEXT NOT NULL DEFAULT '#8B5CF6',
    is_pinned INTEGER NOT NULL DEFAULT 0,
    tags_json TEXT NOT NULL DEFAULT '[]',
    created_at TEXT NOT NULL,
    updated_at TEXT NOT NULL
);
CREATE TABLE project_links (
    id TEXT PRIMARY KEY,
    project_id TEXT NOT NULL,
    title TEXT NOT NULL,
    url TEXT NOT NULL,
    type TEXT NOT NULL DEFAULT 'Other',
    description TEXT NOT NULL DEFAULT '',
    icon TEXT NOT NULL DEFAULT 'link',
    is_pinned INTEGER NOT NULL DEFAULT 0,
    created_at TEXT NOT NULL
);
CREATE TABLE deployments (
    id TEXT PRIMARY KEY,
    project_id TEXT NOT NULL,
    name TEXT NOT NULL,
    environment TEXT NOT NULL,
    provider TEXT NOT NULL DEFAULT 'Custom URL',
    url TEXT NOT NULL,
    branch TEXT,
    status TEXT NOT NULL DEFAULT 'configured',
    last_deployed_at TEXT,
    notes TEXT NOT NULL DEFAULT '',
    created_at TEXT NOT NULL,
    updated_at TEXT NOT NULL
);
CREATE TABLE activity_logs (
    id TEXT PRIMARY KEY,
    workspace_id TEXT,
    project_id TEXT,
    event_type TEXT NOT NULL,
    title TEXT NOT NULL,
    detail TEXT NOT NULL DEFAULT '',
    source TEXT NOT NULL DEFAULT 'local',
    created_at TEXT NOT NULL
);
CREATE TABLE settings (
    key TEXT PRIMARY KEY,
    value TEXT NOT NULL
);
"""

final class FixtureDB {
    let dir: URL
    let path: String
    var handle: OpaquePointer?

    init(mcpEnabled: String? = "true", seed: Bool = true) throws {
        dir = FileManager.default.temporaryDirectory
            .appendingPathComponent("devdock-readkit-fixture-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        path = dir.appendingPathComponent("devdock.sqlite").path

        var h: OpaquePointer?
        let rc = sqlite3_open_v2(path, &h, SQLITE_OPEN_CREATE | SQLITE_OPEN_READWRITE, nil)
        guard rc == SQLITE_OK, let opened = h else {
            throw ReadKitError.openFailed("Could not create fixture DB")
        }
        handle = opened
        try exec(fixtureSchemaSQL)
        if let mcpEnabled {
            try exec("INSERT OR REPLACE INTO settings (key, value) VALUES ('mcp_read_enabled', '\(mcpEnabled)');")
        }
        if seed {
            try seedSampleData()
        }
    }

    deinit {
        if let handle {
            sqlite3_close(handle)
        }
        try? FileManager.default.removeItem(at: dir)
    }

    func exec(_ sql: String) throws {
        var err: UnsafeMutablePointer<CChar>?
        let rc = sqlite3_exec(handle, sql, nil, nil, &err)
        if rc != SQLITE_OK {
            let msg = err.map { String(cString: $0) } ?? "SQL error"
            sqlite3_free(err)
            throw ReadKitError.queryFailed(msg)
        }
    }

    private func seedSampleData() throws {
        let sql = """
        INSERT INTO workspaces (id, name, icon, is_archived, created_at, updated_at) VALUES
          ('ws-personal', 'Personal', 'person.fill', 0, '2026-01-01T00:00:00.000Z', '2026-01-01T00:00:00.000Z'),
          ('ws-work', 'Work', 'briefcase.fill', 0, '2026-01-01T00:00:00.000Z', '2026-01-01T00:00:00.000Z'),
          ('ws-old', 'Legacy', 'archivebox.fill', 1, '2025-01-01T00:00:00.000Z', '2025-01-01T00:00:00.000Z');

        INSERT INTO categories (id, name, icon, created_at) VALUES
          ('cat-app', 'Desktop App', 'macwindow', '2026-01-01T00:00:00.000Z'),
          ('cat-web', 'Web', 'globe', '2026-01-01T00:00:00.000Z');

        INSERT INTO project_statuses (id, name, icon, color, is_archived, sort_order) VALUES
          ('in_progress', 'In Progress', 'hammer.fill', '#3B82F6', 0, 1),
          ('completed', 'Completed', 'checkmark.seal.fill', '#10B981', 0, 2);

        INSERT INTO ide_configurations (id, name, created_at, updated_at) VALUES
          ('ide-cursor', 'Cursor', '2026-01-01T00:00:00.000Z', '2026-01-01T00:00:00.000Z');

        INSERT INTO projects (
          id, workspace_id, category_id, name, description, directory, ide_id,
          status, is_favorite, tags_json, start_date, landing_page_url,
          created_at, updated_at, last_opened_at, open_count
        ) VALUES
          ('proj-1', 'ws-personal', 'cat-app', 'DevDock', 'Workspace organizer with 100% offline_mode\\v2', '/nonexistent/devdock', 'ide-cursor',
           'in_progress', 1, '["swift","macos"]', '2026-01-10T05:30:00.500Z', 'https://devdock.app',
           '2026-01-01T00:00:00.000Z', '2026-02-01T00:00:00.000Z', '2026-12-18T10:00:00.123Z', 42),
          ('proj-2', 'ws-work', 'cat-web', 'Portal', 'Customer portal token ghp_1234567890abcdefghij1234567890', NULL, NULL,
           'completed', 0, '["web","nextjs"]', NULL, NULL,
           '2026-01-02T00:00:00.000Z', '2026-02-02T00:00:00.000Z', '2026-12-19T01:00:00.000Z', 7),
          ('proj-3', 'ws-old', NULL, 'Archived Tool', 'Old utility', NULL, NULL,
           'completed', 0, '[]', NULL, NULL,
           '2025-01-01T00:00:00.000Z', '2025-01-01T00:00:00.000Z', NULL, 0);

        INSERT INTO project_notes (id, project_id, title, content, color, is_pinned, tags_json, created_at, updated_at) VALUES
          ('note-1', 'proj-1', 'Release Checklist', 'Prep notes\n- [ ] Build DMG\n- [x] Run tests\n- [X] Update version', '#8B5CF6', 1, '["release"]',
           '2026-02-01T00:00:00.000Z', '2026-12-18T12:00:00.456Z'),
          ('note-2', 'proj-1', 'Secrets Note', 'Use sk-proj-abcdefghijklmnopqrstuvwxyz123456 in prod', '#EF4444', 0, '["ops"]',
           '2026-02-01T00:00:00.000Z', '2026-12-17T12:00:00.000Z');

        INSERT INTO project_links (id, project_id, title, url, type, description, is_pinned, created_at) VALUES
          ('link-1', 'proj-1', 'Docs', 'https://alice:pw123@example.com/docs', 'Documentation', 'API reference', 1, '2026-02-01T00:00:00.000Z');

        INSERT INTO deployments (id, project_id, name, environment, provider, url, branch, status, last_deployed_at, created_at, updated_at) VALUES
          ('dep-1', 'proj-1', 'Prod Web', 'Production', 'Netlify', 'https://devdock.app', 'main', 'live', '2026-12-18T08:00:00.000Z', '2026-01-01T00:00:00.000Z', '2026-01-01T00:00:00.000Z');
        """
        try exec(sql)
    }
}

@Suite("ReadOnlyDatabaseReader Tests")
struct ReadOnlyDatabaseReaderTests {
    @Test("Reports missing database cleanly")
    func testMissingDatabase() {
        let missing = FileManager.default.temporaryDirectory
            .appendingPathComponent("no-such-devdock-\(UUID().uuidString).sqlite").path
        #expect(throws: ReadKitError.databaseNotFound(missing)) {
            _ = try ReadOnlyDatabaseReader(databasePath: missing)
        }
    }

    @Test("Detects missing required column via schema guard")
    func testSchemaMismatch() throws {
        let fixture = try FixtureDB(seed: false)
        try fixture.exec("DROP TABLE project_notes;")
        try fixture.exec("CREATE TABLE project_notes (id TEXT PRIMARY KEY, project_id TEXT NOT NULL);")
        do {
            _ = try ReadOnlyDatabaseReader(databasePath: fixture.path)
            Issue.record("Expected schemaMismatch error")
        } catch let error as ReadKitError {
            if case .schemaMismatch(let details) = error {
                #expect(details.contains("project_notes.title"))
            } else {
                Issue.record("Unexpected error: \(error)")
            }
        }
    }

    @Test("Rejects all reads when mcp_read_enabled is missing or not exact 'true'")
    func testConsentGate() throws {
        for flag: String? in [nil, "", "false", "TRUE", "1", "yes"] {
            let fixture = try FixtureDB(mcpEnabled: flag)
            let reader = try ReadOnlyDatabaseReader(databasePath: fixture.path)
            #expect(throws: ReadKitError.accessDisabled) { _ = try reader.listProfiles() }
            #expect(throws: ReadKitError.accessDisabled) { _ = try reader.listProjects() }
            #expect(throws: ReadKitError.accessDisabled) { _ = try reader.getProject(id: "proj-1") }
            #expect(throws: ReadKitError.accessDisabled) { _ = try reader.getProjectNotes(projectId: "proj-1") }
            #expect(throws: ReadKitError.accessDisabled) { _ = try reader.search(query: "DevDock") }
            #expect(throws: ReadKitError.accessDisabled) { _ = try reader.getRecentActivity() }
        }
    }

    @Test("Opens WAL database cleanly even after writer closes and removes -shm/-wal sidecars")
    func testWALOpenAfterWriterClosed() throws {
        let fixture = try FixtureDB()
        // Close the writer handle so SQLite checkpoints and deletes -shm/-wal sidecar files.
        if let h = fixture.handle {
            sqlite3_close(h)
            fixture.handle = nil
        }
        try? FileManager.default.removeItem(atPath: fixture.path + "-shm")
        try? FileManager.default.removeItem(atPath: fixture.path + "-wal")
        #expect(!FileManager.default.fileExists(atPath: fixture.path + "-shm"))

        let reader = try ReadOnlyDatabaseReader(databasePath: fixture.path)
        let profiles = try reader.listProfiles()
        #expect(profiles.profiles.count == 2)
    }

    @Test("Returns databaseLocked when writer holds an exclusive lock past busy_timeout")
    func testLockedDatabase() throws {
        let fixture = try FixtureDB()
        // Wait: in WAL mode readers don't block writers, so switch fixture to rollback DELETE mode
        // to reliably simulate a SQLITE_BUSY lock for a read-only connection.
        try fixture.exec("PRAGMA journal_mode = DELETE;")
        try fixture.exec("BEGIN EXCLUSIVE;")
        defer { try? fixture.exec("ROLLBACK;") }

        do {
            _ = try ReadOnlyDatabaseReader(databasePath: fixture.path)
            Issue.record("Expected databaseLocked error")
        } catch let error as ReadKitError {
            #expect(error == .databaseLocked)
        }
    }

    @Test("listProfiles excludes archived unless requested")
    func testListProfiles() throws {
        let fixture = try FixtureDB()
        let reader = try ReadOnlyDatabaseReader(databasePath: fixture.path)

        let active = try reader.listProfiles()
        #expect(active.profiles.count == 2)
        #expect(active.profiles.map(\.name) == ["Personal", "Work"])
        #expect(active.profiles[0].projectCount == 1)

        let all = try reader.listProfiles(includeArchived: true)
        #expect(all.profiles.count == 3)
        #expect(all.profiles.contains(where: { $0.name == "Legacy" && $0.isArchived }))
    }

    @Test("listProjects filters by id/name, favorites, query, pagination")
    func testListProjectsFiltersAndPagination() throws {
        let fixture = try FixtureDB()
        let reader = try ReadOnlyDatabaseReader(databasePath: fixture.path)

        let byProfileName = try reader.listProjects(filter: ProjectQueryFilter(profile: "personal"))
        #expect(byProfileName.projects.map(\.id) == ["proj-1"])

        let byStatusName = try reader.listProjects(filter: ProjectQueryFilter(status: "in progress"))
        #expect(byStatusName.projects.map(\.id) == ["proj-1"])

        let byCategoryName = try reader.listProjects(filter: ProjectQueryFilter(category: "web"))
        #expect(byCategoryName.projects.map(\.id) == ["proj-2"])
        #expect(byCategoryName.projects[0].redacted == true)
        #expect(!byCategoryName.projects[0].description.contains("ghp_1234567890"))

        let favs = try reader.listProjects(filter: ProjectQueryFilter(favoritesOnly: true))
        #expect(favs.projects.map(\.id) == ["proj-1"])

        let paged = try reader.listProjects(filter: ProjectQueryFilter(limit: 1, offset: 0))
        #expect(paged.projects.count == 1)
        #expect(paged.total == 3)
        #expect(paged.truncated == true)
    }

    @Test("getProject returns links, deployments, checklist totals, UTC ISO dates, and graceful missing dir")
    func testGetProject() throws {
        let fixture = try FixtureDB()
        let reader = try ReadOnlyDatabaseReader(databasePath: fixture.path)

        let detail = try reader.getProject(id: "proj-1")
        #expect(detail.name == "DevDock")
        #expect(detail.preferredIDE?.name == "Cursor")
        #expect(detail.startDate == "2026-01-10T05:30:00Z")
        #expect(detail.lastOpenedAt == "2026-12-18T10:00:00Z")
        #expect(detail.openCount == 42)
        #expect(detail.noteCount == 2)
        #expect(detail.checklist == ChecklistTotalsDTO(open: 1, done: 2))
        #expect(detail.links.count == 1)
        #expect(detail.links[0].url == "https://example.com/docs")
        #expect(detail.links[0].redacted == true)
        #expect(detail.deployments.count == 1)
        #expect(detail.deployments[0].lastDeployedAt == "2026-12-18T08:00:00Z")
        #expect(detail.git == nil)
        #expect(detail.gitReason == "directory not found")
        #expect(detail.redacted == true)

        #expect(throws: ReadKitError.projectNotFound("nope")) {
            _ = try reader.getProject(id: "nope")
        }
    }

    @Test("getProjectNotes orders pinned first, redacts secrets, filters done, and caps at 20k chars")
    func testGetProjectNotes() throws {
        let fixture = try FixtureDB()
        let hugeBody = String(repeating: "a", count: 25_000)
        try fixture.exec("""
        INSERT INTO project_notes (id, project_id, title, content, color, is_pinned, tags_json, created_at, updated_at)
        VALUES ('note-huge', 'proj-1', 'Huge Note', '\(hugeBody)', '#3B82F6', 0, '[]', '2026-02-01T00:00:00.000Z', '2026-12-19T00:00:00.000Z');
        """)

        let reader = try ReadOnlyDatabaseReader(databasePath: fixture.path)
        let resp = try reader.getProjectNotes(projectId: "proj-1", includeDone: false)
        #expect(resp.notes.count == 3)
        #expect(resp.notes[0].id == "note-1") // pinned first
        #expect(resp.notes[0].updatedAt == "2026-12-18T12:00:00Z")
        #expect(resp.notes[0].checklistItems.count == 1)
        #expect(resp.notes[0].checklistItems[0].text == "Build DMG")

        let huge = try #require(resp.notes.first(where: { $0.id == "note-huge" }))
        #expect(huge.content.count == ReadOnlyDatabaseReader.maxNoteContentCharacters)
        #expect(huge.truncated == true)
        #expect(resp.truncated == true)

        let secretNote = try #require(resp.notes.first(where: { $0.id == "note-2" }))
        #expect(secretNote.redacted == true)
        #expect(!secretNote.content.contains("sk-proj-abcdefghijklmnopqrstuvwxyz"))
        #expect(secretNote.content.contains("[REDACTED]"))
    }

    @Test("search escapes LIKE wildcards and redacts hits")
    func testSearchLikeEscapingAndRedaction() throws {
        let fixture = try FixtureDB()
        let reader = try ReadOnlyDatabaseReader(databasePath: fixture.path)

        let literalPercent = try reader.search(query: "100%")
        #expect(literalPercent.hits.count == 1)
        #expect(literalPercent.hits[0].projectId == "proj-1")

        let literalUnderscore = try reader.search(query: "offline_mode")
        #expect(literalUnderscore.hits.count == 1)
        #expect(literalUnderscore.hits[0].projectId == "proj-1")

        let noWildcardMatch = try reader.search(query: "offlineXmode")
        #expect(noWildcardMatch.hits.isEmpty)

        let literalBackslash = try reader.search(query: "mode\\v2")
        #expect(literalBackslash.hits.count == 1)

        let secretHit = try reader.search(query: "sk-proj")
        #expect(secretHit.hits.count == 1)
        #expect(secretHit.hits[0].type == "note")
        #expect(secretHit.hits[0].redacted == true)
        #expect(!secretHit.hits[0].snippet.contains("abcdefghijklmnopqrstuvwxyz"))
    }

    @Test("getRecentActivity returns mostOpened and recentlyOpened in order")
    func testRecentActivity() throws {
        let fixture = try FixtureDB()
        let reader = try ReadOnlyDatabaseReader(databasePath: fixture.path)

        let activity = try reader.getRecentActivity(limit: 10)
        #expect(activity.mostOpened.map(\.id) == ["proj-1", "proj-2"])
        #expect(activity.recentlyOpened.map(\.id) == ["proj-2", "proj-1"])
        #expect(activity.recentlyOpened[0].lastOpenedAt == "2026-12-19T01:00:00Z")
        #expect(activity.mostOpened[0].profile.name == "Personal")
    }
}
