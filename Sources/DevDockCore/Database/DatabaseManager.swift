import Foundation
import SQLite3

public enum DatabaseError: Error, LocalizedError, Sendable {
    case openFailed(String)
    case prepareFailed(String)
    case stepFailed(String)
    case invalidData(String)

    public var errorDescription: String? {
        switch self {
        case .openFailed(let msg): return "Failed to open database: \(msg)"
        case .prepareFailed(let msg): return "Failed to prepare SQL statement: \(msg)"
        case .stepFailed(let msg): return "Failed to execute SQL statement: \(msg)"
        case .invalidData(let msg): return "Invalid database data: \(msg)"
        }
    }
}

private let sqliteTransient = unsafeBitCast(-1, to: sqlite3_destructor_type.self)

public final class DatabaseManager: @unchecked Sendable {
    private var db: OpaquePointer?
    private let queue = DispatchQueue(label: "com.devdock.database", qos: .userInitiated)
    private let isoFormatter: ISO8601DateFormatter

    public let databasePath: String

    public init(databasePath: String? = nil) throws {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        self.isoFormatter = formatter

        if let customPath = databasePath {
            self.databasePath = customPath
        } else {
            let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
            let dir = appSupport.appendingPathComponent("DevDock", isDirectory: true)
            try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
            self.databasePath = dir.appendingPathComponent("devdock.sqlite").path
        }

        try open()
        try migrate()
    }

    deinit {
        if let db {
            sqlite3_close(db)
        }
    }

    private func open() throws {
        var handle: OpaquePointer?
        let flags = SQLITE_OPEN_CREATE | SQLITE_OPEN_READWRITE | SQLITE_OPEN_FULLMUTEX
        if sqlite3_open_v2(databasePath, &handle, flags, nil) != SQLITE_OK {
            let msg = handle.flatMap { String(cString: sqlite3_errmsg($0)) } ?? "Unknown error"
            throw DatabaseError.openFailed(msg)
        }
        self.db = handle
        try execute("PRAGMA busy_timeout = 5000;")
        try execute("PRAGMA foreign_keys = ON;")
        try execute("PRAGMA journal_mode = WAL;")
    }

    private func execute(_ sql: String) throws {
        var errMsg: UnsafeMutablePointer<CChar>?
        if sqlite3_exec(db, sql, nil, nil, &errMsg) != SQLITE_OK {
            let msg = errMsg.map { String(cString: $0) } ?? "Unknown SQL error"
            sqlite3_free(errMsg)
            throw DatabaseError.stepFailed(msg)
        }
    }

    private func formatDate(_ date: Date) -> String {
        isoFormatter.string(from: date)
    }

    private func parseDate(_ string: String?) -> Date? {
        guard let string, !string.isEmpty else { return nil }
        if let d = isoFormatter.date(from: string) {
            return d
        }
        let fallback = ISO8601DateFormatter()
        return fallback.date(from: string)
    }

    // MARK: - Migrations

    private func migrate() throws {
        try execute("""
        CREATE TABLE IF NOT EXISTS schema_migrations (
            version INTEGER PRIMARY KEY,
            applied_at TEXT NOT NULL
        );
        """)

        let currentVersion = try queryScalarInt("SELECT COALESCE(MAX(version), 0) FROM schema_migrations;")

        if currentVersion < 1 {
            try applyMigrationV1()
            try recordMigration(version: 1)
        }
        if currentVersion < 2 {
            try applyMigrationV2()
            try recordMigration(version: 2)
        }
        if currentVersion < 3 {
            try applyMigrationV3()
            try recordMigration(version: 3)
        }
        if currentVersion < 4 {
            try applyMigrationV4()
            try recordMigration(version: 4)
        }
        if currentVersion < 5 {
            try applyMigrationV5()
            try recordMigration(version: 5)
        }
        if currentVersion < 6 {
            try applyMigrationV6()
            try recordMigration(version: 6)
        }
        if currentVersion < 7 {
            try applyMigrationV7()
            try recordMigration(version: 7)
        }
        if currentVersion < 8 {
            try applyMigrationV8()
            try recordMigration(version: 8)
        }
        if currentVersion < 9 {
            try applyMigrationV9()
            try recordMigration(version: 9)
        }
    }

    private func applyMigrationV9() throws {
        try execute("ALTER TABLE projects ADD COLUMN landing_page_url TEXT;")
    }

    private func applyMigrationV8() throws {
        try execute("ALTER TABLE projects ADD COLUMN open_count INTEGER NOT NULL DEFAULT 0;")
        try execute("""
        UPDATE projects
        SET open_count = (
            SELECT COUNT(*)
            FROM activity_logs
            WHERE activity_logs.project_id = projects.id
              AND activity_logs.event_type = 'project_opened'
        );
        """)
        try execute("""
        CREATE TABLE IF NOT EXISTS project_notes (
            id TEXT PRIMARY KEY,
            project_id TEXT NOT NULL,
            title TEXT NOT NULL DEFAULT '',
            content TEXT NOT NULL DEFAULT '',
            color TEXT NOT NULL DEFAULT '#8B5CF6',
            is_pinned INTEGER NOT NULL DEFAULT 0,
            tags_json TEXT NOT NULL DEFAULT '[]',
            created_at TEXT NOT NULL,
            updated_at TEXT NOT NULL,
            FOREIGN KEY (project_id) REFERENCES projects(id) ON DELETE CASCADE
        );
        """)
        // Migrate existing single-text project notes into the multi-note table
        let legacySQL = "SELECT id, notes, created_at, updated_at FROM projects WHERE TRIM(notes) != '';"
        var legacyNotes: [(id: String, notes: String, createdAt: String, updatedAt: String)] = []
        try withStatement(legacySQL) { stmt in
            while sqlite3_step(stmt) == SQLITE_ROW {
                if let pid = columnText(stmt, 0),
                   let body = columnText(stmt, 1),
                   !body.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    legacyNotes.append((
                        id: pid,
                        notes: body,
                        createdAt: columnText(stmt, 2) ?? formatDate(Date()),
                        updatedAt: columnText(stmt, 3) ?? formatDate(Date())
                    ))
                }
            }
        }
        let insertSQL = """
        INSERT INTO project_notes (id, project_id, title, content, color, is_pinned, tags_json, created_at, updated_at)
        VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?);
        """
        for item in legacyNotes {
            try withStatement(insertSQL) { stmt in
                bindText(stmt, 1, UUID().uuidString)
                bindText(stmt, 2, item.id)
                bindText(stmt, 3, "Project Notes")
                bindText(stmt, 4, item.notes)
                bindText(stmt, 5, "#8B5CF6")
                sqlite3_bind_int(stmt, 6, 1)
                bindText(stmt, 7, "[]")
                bindText(stmt, 8, item.createdAt)
                bindText(stmt, 9, item.updatedAt)
                guard sqlite3_step(stmt) == SQLITE_DONE else {
                    throw DatabaseError.stepFailed(lastErrorMessage())
                }
            }
        }
    }

    private func applyMigrationV7() throws {
        try execute("ALTER TABLE ide_workspaces ADD COLUMN icon TEXT NOT NULL DEFAULT 'square.stack.3d.up.fill';")
        try execute("ALTER TABLE ide_workspaces ADD COLUMN category_id TEXT;")
    }

    private func applyMigrationV6() throws {
        try execute("""
        CREATE TABLE IF NOT EXISTS ide_workspaces (
            id TEXT PRIMARY KEY,
            profile_id TEXT NOT NULL,
            name TEXT NOT NULL,
            file_path TEXT NOT NULL,
            ide_id TEXT,
            created_at TEXT NOT NULL,
            FOREIGN KEY (profile_id) REFERENCES workspaces(id) ON DELETE CASCADE,
            FOREIGN KEY (ide_id) REFERENCES ide_configurations(id) ON DELETE SET NULL
        );
        """)
    }

    private func applyMigrationV5() throws {
        try execute("ALTER TABLE workspaces ADD COLUMN default_directory TEXT;")
    }

    private func applyMigrationV4() throws {
        try execute("ALTER TABLE projects ADD COLUMN visible_tabs_json TEXT;")
    }

    private func applyMigrationV3() throws {
        try execute("""
        CREATE TABLE IF NOT EXISTS project_statuses (
            id TEXT PRIMARY KEY,
            name TEXT NOT NULL,
            icon TEXT NOT NULL DEFAULT 'circle.fill',
            color TEXT NOT NULL DEFAULT '#3B82F6',
            is_archived INTEGER NOT NULL DEFAULT 0,
            sort_order INTEGER NOT NULL DEFAULT 100
        );
        """)
    }

    private func applyMigrationV2() throws {
        try execute("ALTER TABLE workspaces ADD COLUMN default_github_account_id TEXT REFERENCES connected_accounts(id) ON DELETE SET NULL;")
        try execute("ALTER TABLE projects ADD COLUMN github_account_id TEXT REFERENCES connected_accounts(id) ON DELETE SET NULL;")
    }

    private func recordMigration(version: Int) throws {
        try withStatement("INSERT INTO schema_migrations (version, applied_at) VALUES (?, ?);") { stmt in
            sqlite3_bind_int(stmt, 1, Int32(version))
            bindText(stmt, 2, formatDate(Date()))
            guard sqlite3_step(stmt) == SQLITE_DONE else {
                throw DatabaseError.stepFailed(lastErrorMessage())
            }
        }
    }

    private func applyMigrationV1() throws {
        let statements = [
            """
            CREATE TABLE IF NOT EXISTS workspaces (
                id TEXT PRIMARY KEY,
                name TEXT NOT NULL,
                description TEXT NOT NULL DEFAULT '',
                icon TEXT NOT NULL DEFAULT 'folder.fill',
                color TEXT NOT NULL DEFAULT '#3B82F6',
                is_archived INTEGER NOT NULL DEFAULT 0,
                show_on_global_dashboard INTEGER NOT NULL DEFAULT 1,
                created_at TEXT NOT NULL,
                updated_at TEXT NOT NULL
            );
            """,
            """
            CREATE TABLE IF NOT EXISTS categories (
                id TEXT PRIMARY KEY,
                name TEXT NOT NULL UNIQUE,
                icon TEXT NOT NULL DEFAULT 'tag.fill',
                created_at TEXT NOT NULL
            );
            """,
            """
            CREATE TABLE IF NOT EXISTS ide_configurations (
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
            """,
            """
            CREATE TABLE IF NOT EXISTS projects (
                id TEXT PRIMARY KEY,
                workspace_id TEXT NOT NULL,
                category_id TEXT,
                name TEXT NOT NULL,
                description TEXT NOT NULL DEFAULT '',
                icon TEXT NOT NULL DEFAULT 'cube.box.fill',
                directory TEXT,
                ide_id TEXT,
                status TEXT NOT NULL DEFAULT 'idea',
                is_favorite INTEGER NOT NULL DEFAULT 0,
                tags_json TEXT NOT NULL DEFAULT '[]',
                start_date TEXT,
                notes TEXT NOT NULL DEFAULT '',
                created_at TEXT NOT NULL,
                updated_at TEXT NOT NULL,
                last_opened_at TEXT,
                FOREIGN KEY (workspace_id) REFERENCES workspaces(id) ON DELETE CASCADE,
                FOREIGN KEY (category_id) REFERENCES categories(id) ON DELETE SET NULL,
                FOREIGN KEY (ide_id) REFERENCES ide_configurations(id) ON DELETE SET NULL
            );
            """,
            """
            CREATE TABLE IF NOT EXISTS connected_accounts (
                id TEXT PRIMARY KEY,
                provider TEXT NOT NULL,
                account_name TEXT NOT NULL,
                external_account_id TEXT,
                avatar_url TEXT,
                credential_reference TEXT NOT NULL,
                created_at TEXT NOT NULL,
                updated_at TEXT NOT NULL
            );
            """,
            """
            CREATE TABLE IF NOT EXISTS project_repositories (
                id TEXT PRIMARY KEY,
                project_id TEXT NOT NULL,
                connected_account_id TEXT,
                provider TEXT NOT NULL DEFAULT 'github',
                external_repository_id TEXT,
                owner TEXT NOT NULL,
                repository_name TEXT NOT NULL,
                repository_url TEXT NOT NULL,
                default_branch TEXT,
                is_primary INTEGER NOT NULL DEFAULT 0,
                last_synced_at TEXT,
                created_at TEXT NOT NULL,
                updated_at TEXT NOT NULL,
                FOREIGN KEY (project_id) REFERENCES projects(id) ON DELETE CASCADE,
                FOREIGN KEY (connected_account_id) REFERENCES connected_accounts(id) ON DELETE SET NULL
            );
            """,
            """
            CREATE TABLE IF NOT EXISTS repository_cache (
                repository_id TEXT PRIMARY KEY,
                description TEXT,
                visibility TEXT NOT NULL DEFAULT 'public',
                primary_language TEXT,
                stars_count INTEGER NOT NULL DEFAULT 0,
                forks_count INTEGER NOT NULL DEFAULT 0,
                open_issues_count INTEGER NOT NULL DEFAULT 0,
                open_pull_requests_count INTEGER NOT NULL DEFAULT 0,
                latest_commit_sha TEXT,
                latest_commit_message TEXT,
                latest_commit_author TEXT,
                latest_commit_date TEXT,
                last_updated_at TEXT,
                last_synced_at TEXT NOT NULL,
                FOREIGN KEY (repository_id) REFERENCES project_repositories(id) ON DELETE CASCADE
            );
            """,
            """
            CREATE TABLE IF NOT EXISTS pull_requests (
                id TEXT PRIMARY KEY,
                repository_id TEXT NOT NULL,
                number INTEGER NOT NULL,
                title TEXT NOT NULL,
                state TEXT NOT NULL,
                is_draft INTEGER NOT NULL DEFAULT 0,
                is_merged INTEGER NOT NULL DEFAULT 0,
                author TEXT NOT NULL,
                source_branch TEXT NOT NULL,
                target_branch TEXT NOT NULL,
                html_url TEXT NOT NULL,
                created_at TEXT NOT NULL,
                updated_at TEXT NOT NULL,
                FOREIGN KEY (repository_id) REFERENCES project_repositories(id) ON DELETE CASCADE
            );
            """,
            """
            CREATE TABLE IF NOT EXISTS issues (
                id TEXT PRIMARY KEY,
                repository_id TEXT NOT NULL,
                number INTEGER NOT NULL,
                title TEXT NOT NULL,
                state TEXT NOT NULL,
                labels_json TEXT NOT NULL DEFAULT '[]',
                assignees_json TEXT NOT NULL DEFAULT '[]',
                milestone TEXT,
                html_url TEXT NOT NULL,
                created_at TEXT NOT NULL,
                updated_at TEXT NOT NULL,
                FOREIGN KEY (repository_id) REFERENCES project_repositories(id) ON DELETE CASCADE
            );
            """,
            """
            CREATE TABLE IF NOT EXISTS commits (
                sha TEXT NOT NULL,
                repository_id TEXT NOT NULL,
                message TEXT NOT NULL,
                author TEXT NOT NULL,
                committed_at TEXT NOT NULL,
                html_url TEXT NOT NULL,
                PRIMARY KEY (sha, repository_id),
                FOREIGN KEY (repository_id) REFERENCES project_repositories(id) ON DELETE CASCADE
            );
            """,
            """
            CREATE TABLE IF NOT EXISTS deployments (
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
                updated_at TEXT NOT NULL,
                FOREIGN KEY (project_id) REFERENCES projects(id) ON DELETE CASCADE
            );
            """,
            """
            CREATE TABLE IF NOT EXISTS project_links (
                id TEXT PRIMARY KEY,
                project_id TEXT NOT NULL,
                title TEXT NOT NULL,
                url TEXT NOT NULL,
                type TEXT NOT NULL DEFAULT 'Other',
                description TEXT NOT NULL DEFAULT '',
                icon TEXT NOT NULL DEFAULT 'link',
                is_pinned INTEGER NOT NULL DEFAULT 0,
                created_at TEXT NOT NULL,
                FOREIGN KEY (project_id) REFERENCES projects(id) ON DELETE CASCADE
            );
            """,
            """
            CREATE TABLE IF NOT EXISTS activity_logs (
                id TEXT PRIMARY KEY,
                workspace_id TEXT,
                project_id TEXT,
                event_type TEXT NOT NULL,
                title TEXT NOT NULL,
                detail TEXT NOT NULL DEFAULT '',
                source TEXT NOT NULL DEFAULT 'local',
                created_at TEXT NOT NULL,
                FOREIGN KEY (workspace_id) REFERENCES workspaces(id) ON DELETE CASCADE,
                FOREIGN KEY (project_id) REFERENCES projects(id) ON DELETE CASCADE
            );
            """,
            """
            CREATE TABLE IF NOT EXISTS settings (
                key TEXT PRIMARY KEY,
                value TEXT NOT NULL
            );
            """,
            "CREATE INDEX IF NOT EXISTS idx_projects_workspace ON projects(workspace_id);",
            "CREATE INDEX IF NOT EXISTS idx_projects_status ON projects(status);",
            "CREATE INDEX IF NOT EXISTS idx_projects_category ON projects(category_id);",
            "CREATE INDEX IF NOT EXISTS idx_project_repos_project ON project_repositories(project_id);",
            "CREATE UNIQUE INDEX IF NOT EXISTS idx_project_repos_unique ON project_repositories(project_id, owner, repository_name);",
            "CREATE INDEX IF NOT EXISTS idx_deployments_project ON deployments(project_id);",
            "CREATE INDEX IF NOT EXISTS idx_links_project ON project_links(project_id);",
            "CREATE INDEX IF NOT EXISTS idx_activity_created ON activity_logs(created_at DESC);"
        ]

        for sql in statements {
            try execute(sql)
        }
    }

    // MARK: - Helpers

    private func lastErrorMessage() -> String {
        db.flatMap { String(cString: sqlite3_errmsg($0)) } ?? "Unknown SQLite error"
    }

    private func withStatement<T>(_ sql: String, body: (OpaquePointer?) throws -> T) throws -> T {
        var stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else {
            throw DatabaseError.prepareFailed("\(lastErrorMessage()) — SQL: \(sql)")
        }
        defer { sqlite3_finalize(stmt) }
        return try body(stmt)
    }

    private func queryScalarInt(_ sql: String) throws -> Int {
        try withStatement(sql) { stmt in
            guard sqlite3_step(stmt) == SQLITE_ROW else { return 0 }
            return Int(sqlite3_column_int(stmt, 0))
        }
    }

    private func bindText(_ stmt: OpaquePointer?, _ index: Int32, _ value: String?) {
        if let value {
            sqlite3_bind_text(stmt, index, value, -1, sqliteTransient)
        } else {
            sqlite3_bind_null(stmt, index)
        }
    }

    private func columnText(_ stmt: OpaquePointer?, _ index: Int32) -> String? {
        guard let cStr = sqlite3_column_text(stmt, index) else { return nil }
        return String(cString: cStr)
    }

    private func encodeJSON<T: Encodable>(_ value: T) -> String {
        guard let data = try? JSONEncoder().encode(value),
              let str = String(data: data, encoding: .utf8) else {
            return "[]"
        }
        return str
    }

    private func decodeJSON<T: Decodable>(_ string: String?, fallback: T) -> T {
        guard let string, let data = string.data(using: .utf8),
              let decoded = try? JSONDecoder().decode(T.self, from: data) else {
            return fallback
        }
        return decoded
    }

    // MARK: - Workspaces

    public func fetchWorkspaces() throws -> [Workspace] {
        try queue.sync {
            let sql = """
            SELECT id, name, description, icon, color, is_archived, show_on_global_dashboard, default_github_account_id, default_directory, created_at, updated_at
            FROM workspaces
            ORDER BY is_archived ASC, created_at ASC;
            """
            return try withStatement(sql) { stmt in
                var items: [Workspace] = []
                while sqlite3_step(stmt) == SQLITE_ROW {
                    items.append(Workspace(
                        id: columnText(stmt, 0) ?? "",
                        name: columnText(stmt, 1) ?? "",
                        description: columnText(stmt, 2) ?? "",
                        icon: columnText(stmt, 3) ?? "folder.fill",
                        colorHex: columnText(stmt, 4) ?? "#3B82F6",
                        isArchived: sqlite3_column_int(stmt, 5) != 0,
                        showOnGlobalDashboard: sqlite3_column_int(stmt, 6) != 0,
                        defaultGitHubAccountId: columnText(stmt, 7),
                        defaultDirectory: columnText(stmt, 8),
                        createdAt: parseDate(columnText(stmt, 9)) ?? Date(),
                        updatedAt: parseDate(columnText(stmt, 10)) ?? Date()
                    ))
                }
                return items
            }
        }
    }

    public func saveWorkspace(_ workspace: Workspace) throws {
        try queue.sync {
            let sql = """
            INSERT INTO workspaces (id, name, description, icon, color, is_archived, show_on_global_dashboard, default_github_account_id, default_directory, created_at, updated_at)
            VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
            ON CONFLICT(id) DO UPDATE SET
                name = excluded.name,
                description = excluded.description,
                icon = excluded.icon,
                color = excluded.color,
                is_archived = excluded.is_archived,
                show_on_global_dashboard = excluded.show_on_global_dashboard,
                default_github_account_id = excluded.default_github_account_id,
                default_directory = excluded.default_directory,
                updated_at = excluded.updated_at;
            """
            try withStatement(sql) { stmt in
                bindText(stmt, 1, workspace.id)
                bindText(stmt, 2, workspace.name)
                bindText(stmt, 3, workspace.description)
                bindText(stmt, 4, workspace.icon)
                bindText(stmt, 5, workspace.colorHex)
                sqlite3_bind_int(stmt, 6, workspace.isArchived ? 1 : 0)
                sqlite3_bind_int(stmt, 7, workspace.showOnGlobalDashboard ? 1 : 0)
                bindText(stmt, 8, workspace.defaultGitHubAccountId)
                bindText(stmt, 9, workspace.defaultDirectory)
                bindText(stmt, 10, formatDate(workspace.createdAt))
                bindText(stmt, 11, formatDate(workspace.updatedAt))
                guard sqlite3_step(stmt) == SQLITE_DONE else {
                    throw DatabaseError.stepFailed(lastErrorMessage())
                }
            }
        }
    }

    public func deleteWorkspace(id: String) throws {
        try queue.sync {
            try withStatement("DELETE FROM workspaces WHERE id = ?;") { stmt in
                bindText(stmt, 1, id)
                guard sqlite3_step(stmt) == SQLITE_DONE else {
                    throw DatabaseError.stepFailed(lastErrorMessage())
                }
            }
        }
    }

    // MARK: - IDE Workspaces (.code-workspace per Profile)

    public func fetchIDEWorkspaces() throws -> [IDEWorkspaceRecord] {
        try queue.sync {
            let sql = "SELECT id, profile_id, name, file_path, ide_id, icon, category_id, created_at FROM ide_workspaces ORDER BY created_at DESC;"
            return try withStatement(sql) { stmt in
                var items: [IDEWorkspaceRecord] = []
                while sqlite3_step(stmt) == SQLITE_ROW {
                    items.append(IDEWorkspaceRecord(
                        id: columnText(stmt, 0) ?? "",
                        profileId: columnText(stmt, 1) ?? "",
                        name: columnText(stmt, 2) ?? "",
                        filePath: columnText(stmt, 3) ?? "",
                        ideId: columnText(stmt, 4),
                        icon: columnText(stmt, 5) ?? "square.stack.3d.up.fill",
                        categoryId: columnText(stmt, 6),
                        createdAt: parseDate(columnText(stmt, 7)) ?? Date()
                    ))
                }
                return items
            }
        }
    }

    public func saveIDEWorkspace(_ record: IDEWorkspaceRecord) throws {
        try queue.sync {
            let sql = """
            INSERT INTO ide_workspaces (id, profile_id, name, file_path, ide_id, icon, category_id, created_at)
            VALUES (?, ?, ?, ?, ?, ?, ?, ?)
            ON CONFLICT(id) DO UPDATE SET
                profile_id = excluded.profile_id,
                name = excluded.name,
                file_path = excluded.file_path,
                ide_id = excluded.ide_id,
                icon = excluded.icon,
                category_id = excluded.category_id;
            """
            try withStatement(sql) { stmt in
                bindText(stmt, 1, record.id)
                bindText(stmt, 2, record.profileId)
                bindText(stmt, 3, record.name)
                bindText(stmt, 4, record.filePath)
                bindText(stmt, 5, record.ideId)
                bindText(stmt, 6, record.icon)
                bindText(stmt, 7, record.categoryId)
                bindText(stmt, 8, formatDate(record.createdAt))
                guard sqlite3_step(stmt) == SQLITE_DONE else {
                    throw DatabaseError.stepFailed(lastErrorMessage())
                }
            }
        }
    }

    public func deleteIDEWorkspace(id: String) throws {
        try queue.sync {
            try withStatement("DELETE FROM ide_workspaces WHERE id = ?;") { stmt in
                bindText(stmt, 1, id)
                guard sqlite3_step(stmt) == SQLITE_DONE else {
                    throw DatabaseError.stepFailed(lastErrorMessage())
                }
            }
        }
    }

    // MARK: - Categories

    public func fetchCategories() throws -> [ProjectCategory] {
        try queue.sync {
            let sql = "SELECT id, name, icon, created_at FROM categories ORDER BY name ASC;"
            return try withStatement(sql) { stmt in
                var items: [ProjectCategory] = []
                while sqlite3_step(stmt) == SQLITE_ROW {
                    items.append(ProjectCategory(
                        id: columnText(stmt, 0) ?? "",
                        name: columnText(stmt, 1) ?? "",
                        icon: columnText(stmt, 2) ?? "tag.fill",
                        createdAt: parseDate(columnText(stmt, 3)) ?? Date()
                    ))
                }
                return items
            }
        }
    }

    public func saveCategory(_ category: ProjectCategory) throws {
        try queue.sync {
            let sql = """
            INSERT INTO categories (id, name, icon, created_at)
            VALUES (?, ?, ?, ?)
            ON CONFLICT(id) DO UPDATE SET
                name = excluded.name,
                icon = excluded.icon;
            """
            try withStatement(sql) { stmt in
                bindText(stmt, 1, category.id)
                bindText(stmt, 2, category.name)
                bindText(stmt, 3, category.icon)
                bindText(stmt, 4, formatDate(category.createdAt))
                guard sqlite3_step(stmt) == SQLITE_DONE else {
                    throw DatabaseError.stepFailed(lastErrorMessage())
                }
            }
        }
    }

    public func deleteCategory(id: String) throws {
        try queue.sync {
            try withStatement("DELETE FROM categories WHERE id = ?;") { stmt in
                bindText(stmt, 1, id)
                guard sqlite3_step(stmt) == SQLITE_DONE else {
                    throw DatabaseError.stepFailed(lastErrorMessage())
                }
            }
        }
    }

    // MARK: - Project Statuses

    public func fetchStatuses() throws -> [ProjectStatus] {
        try queue.sync {
            let sql = "SELECT id, name, icon, color, is_archived, sort_order FROM project_statuses ORDER BY sort_order ASC, name ASC;"
            return try withStatement(sql) { stmt in
                var items: [ProjectStatus] = []
                while sqlite3_step(stmt) == SQLITE_ROW {
                    items.append(ProjectStatus(
                        id: columnText(stmt, 0) ?? "",
                        name: columnText(stmt, 1) ?? "",
                        systemImage: columnText(stmt, 2) ?? "circle.fill",
                        colorHex: columnText(stmt, 3) ?? "#3B82F6",
                        isArchived: sqlite3_column_int(stmt, 4) != 0,
                        sortOrder: Int(sqlite3_column_int(stmt, 5))
                    ))
                }
                return items
            }
        }
    }

    public func saveStatus(_ status: ProjectStatus) throws {
        try queue.sync {
            let sql = """
            INSERT INTO project_statuses (id, name, icon, color, is_archived, sort_order)
            VALUES (?, ?, ?, ?, ?, ?)
            ON CONFLICT(id) DO UPDATE SET
                name = excluded.name,
                icon = excluded.icon,
                color = excluded.color,
                is_archived = excluded.is_archived,
                sort_order = excluded.sort_order;
            """
            try withStatement(sql) { stmt in
                bindText(stmt, 1, status.id)
                bindText(stmt, 2, status.name)
                bindText(stmt, 3, status.systemImage)
                bindText(stmt, 4, status.colorHex)
                sqlite3_bind_int(stmt, 5, status.isArchived ? 1 : 0)
                sqlite3_bind_int(stmt, 6, Int32(status.sortOrder))
                guard sqlite3_step(stmt) == SQLITE_DONE else {
                    throw DatabaseError.stepFailed(lastErrorMessage())
                }
            }
        }
    }

    public func deleteStatus(id: String) throws {
        try queue.sync {
            try withStatement("DELETE FROM project_statuses WHERE id = ?;") { stmt in
                bindText(stmt, 1, id)
                guard sqlite3_step(stmt) == SQLITE_DONE else {
                    throw DatabaseError.stepFailed(lastErrorMessage())
                }
            }
        }
    }

    // MARK: - IDE Configurations

    public func fetchIDEConfigurations() throws -> [IDEConfiguration] {
        try queue.sync {
            let sql = """
            SELECT id, name, application_path, cli_command, bundle_identifier, icon_name, is_built_in, created_at, updated_at
            FROM ide_configurations
            ORDER BY is_built_in DESC, name ASC;
            """
            return try withStatement(sql) { stmt in
                var items: [IDEConfiguration] = []
                while sqlite3_step(stmt) == SQLITE_ROW {
                    items.append(IDEConfiguration(
                        id: columnText(stmt, 0) ?? "",
                        name: columnText(stmt, 1) ?? "",
                        applicationPath: columnText(stmt, 2),
                        cliCommand: columnText(stmt, 3),
                        bundleIdentifier: columnText(stmt, 4),
                        iconName: columnText(stmt, 5) ?? "chevron.left.forwardslash.chevron.right",
                        isBuiltIn: sqlite3_column_int(stmt, 6) != 0,
                        createdAt: parseDate(columnText(stmt, 7)) ?? Date(),
                        updatedAt: parseDate(columnText(stmt, 8)) ?? Date()
                    ))
                }
                return items
            }
        }
    }

    public func saveIDEConfiguration(_ ide: IDEConfiguration) throws {
        try queue.sync {
            let sql = """
            INSERT INTO ide_configurations (id, name, application_path, cli_command, bundle_identifier, icon_name, is_built_in, created_at, updated_at)
            VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)
            ON CONFLICT(id) DO UPDATE SET
                name = excluded.name,
                application_path = excluded.application_path,
                cli_command = excluded.cli_command,
                bundle_identifier = excluded.bundle_identifier,
                icon_name = excluded.icon_name,
                updated_at = excluded.updated_at;
            """
            try withStatement(sql) { stmt in
                bindText(stmt, 1, ide.id)
                bindText(stmt, 2, ide.name)
                bindText(stmt, 3, ide.applicationPath)
                bindText(stmt, 4, ide.cliCommand)
                bindText(stmt, 5, ide.bundleIdentifier)
                bindText(stmt, 6, ide.iconName)
                sqlite3_bind_int(stmt, 7, ide.isBuiltIn ? 1 : 0)
                bindText(stmt, 8, formatDate(ide.createdAt))
                bindText(stmt, 9, formatDate(ide.updatedAt))
                guard sqlite3_step(stmt) == SQLITE_DONE else {
                    throw DatabaseError.stepFailed(lastErrorMessage())
                }
            }
        }
    }

    public func deleteIDEConfiguration(id: String) throws {
        try queue.sync {
            try withStatement("DELETE FROM ide_configurations WHERE id = ?;") { stmt in
                bindText(stmt, 1, id)
                guard sqlite3_step(stmt) == SQLITE_DONE else {
                    throw DatabaseError.stepFailed(lastErrorMessage())
                }
            }
        }
    }

    // MARK: - Projects

    public func fetchProjects() throws -> [Project] {
        try queue.sync {
            let sql = """
            SELECT id, workspace_id, category_id, name, description, icon, directory, ide_id, github_account_id, status,
                   is_favorite, tags_json, visible_tabs_json, start_date, notes, landing_page_url, created_at, updated_at, last_opened_at, open_count
            FROM projects
            ORDER BY is_favorite DESC, updated_at DESC;
            """
            return try withStatement(sql) { stmt in
                var items: [Project] = []
                while sqlite3_step(stmt) == SQLITE_ROW {
                    let statusRaw = columnText(stmt, 9) ?? "idea"
                    let visibleTabsJSON = columnText(stmt, 12)
                    let visibleTabs: [String]? = visibleTabsJSON.map { decodeJSON($0, fallback: [String]()) }
                    items.append(Project(
                        id: columnText(stmt, 0) ?? "",
                        workspaceId: columnText(stmt, 1) ?? "",
                        categoryId: columnText(stmt, 2),
                        name: columnText(stmt, 3) ?? "",
                        description: columnText(stmt, 4) ?? "",
                        icon: columnText(stmt, 5) ?? "cube.box.fill",
                        directory: columnText(stmt, 6),
                        ideId: columnText(stmt, 7),
                        gitHubAccountId: columnText(stmt, 8),
                        status: ProjectStatus(rawValue: statusRaw) ?? .idea,
                        isFavorite: sqlite3_column_int(stmt, 10) != 0,
                        tags: decodeJSON(columnText(stmt, 11), fallback: [String]()),
                        visibleTabs: visibleTabs,
                        startDate: parseDate(columnText(stmt, 13)),
                        notes: columnText(stmt, 14) ?? "",
                        landingPageUrl: columnText(stmt, 15),
                        createdAt: parseDate(columnText(stmt, 16)) ?? Date(),
                        updatedAt: parseDate(columnText(stmt, 17)) ?? Date(),
                        lastOpenedAt: parseDate(columnText(stmt, 18)),
                        openCount: Int(sqlite3_column_int(stmt, 19))
                    ))
                }
                return items
            }
        }
    }

    public func saveProject(_ project: Project) throws {
        try queue.sync {
            let sql = """
            INSERT INTO projects (
                id, workspace_id, category_id, name, description, icon, directory, ide_id, github_account_id,
                status, is_favorite, tags_json, visible_tabs_json, start_date, notes, landing_page_url, created_at, updated_at, last_opened_at, open_count
            )
            VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
            ON CONFLICT(id) DO UPDATE SET
                workspace_id = excluded.workspace_id,
                category_id = excluded.category_id,
                name = excluded.name,
                description = excluded.description,
                icon = excluded.icon,
                directory = excluded.directory,
                ide_id = excluded.ide_id,
                github_account_id = excluded.github_account_id,
                status = excluded.status,
                is_favorite = excluded.is_favorite,
                tags_json = excluded.tags_json,
                visible_tabs_json = excluded.visible_tabs_json,
                start_date = excluded.start_date,
                notes = excluded.notes,
                landing_page_url = excluded.landing_page_url,
                updated_at = excluded.updated_at,
                last_opened_at = excluded.last_opened_at,
                open_count = excluded.open_count;
            """
            try withStatement(sql) { stmt in
                bindText(stmt, 1, project.id)
                bindText(stmt, 2, project.workspaceId)
                bindText(stmt, 3, project.categoryId)
                bindText(stmt, 4, project.name)
                bindText(stmt, 5, project.description)
                bindText(stmt, 6, project.icon)
                bindText(stmt, 7, project.directory)
                bindText(stmt, 8, project.ideId)
                bindText(stmt, 9, project.gitHubAccountId)
                bindText(stmt, 10, project.status.rawValue)
                sqlite3_bind_int(stmt, 11, project.isFavorite ? 1 : 0)
                bindText(stmt, 12, encodeJSON(project.tags))
                bindText(stmt, 13, project.visibleTabs.map { encodeJSON($0) })
                bindText(stmt, 14, project.startDate.map(formatDate))
                bindText(stmt, 15, project.notes)
                bindText(stmt, 16, project.landingPageUrl)
                bindText(stmt, 17, formatDate(project.createdAt))
                bindText(stmt, 18, formatDate(project.updatedAt))
                bindText(stmt, 19, project.lastOpenedAt.map(formatDate))
                sqlite3_bind_int(stmt, 20, Int32(project.openCount))
                guard sqlite3_step(stmt) == SQLITE_DONE else {
                    throw DatabaseError.stepFailed(lastErrorMessage())
                }
            }
        }
    }

    public func deleteProject(id: String) throws {
        try queue.sync {
            try withStatement("DELETE FROM projects WHERE id = ?;") { stmt in
                bindText(stmt, 1, id)
                guard sqlite3_step(stmt) == SQLITE_DONE else {
                    throw DatabaseError.stepFailed(lastErrorMessage())
                }
            }
        }
    }

    // MARK: - Project Notes

    public func fetchProjectNotes() throws -> [ProjectNote] {
        try queue.sync {
            let sql = """
            SELECT id, project_id, title, content, color, is_pinned, tags_json, created_at, updated_at
            FROM project_notes
            ORDER BY is_pinned DESC, updated_at DESC;
            """
            return try withStatement(sql) { stmt in
                var items: [ProjectNote] = []
                while sqlite3_step(stmt) == SQLITE_ROW {
                    items.append(ProjectNote(
                        id: columnText(stmt, 0) ?? "",
                        projectId: columnText(stmt, 1) ?? "",
                        title: columnText(stmt, 2) ?? "",
                        content: columnText(stmt, 3) ?? "",
                        colorHex: columnText(stmt, 4) ?? "#8B5CF6",
                        isPinned: sqlite3_column_int(stmt, 5) != 0,
                        tags: decodeJSON(columnText(stmt, 6), fallback: [String]()),
                        createdAt: parseDate(columnText(stmt, 7)) ?? Date(),
                        updatedAt: parseDate(columnText(stmt, 8)) ?? Date()
                    ))
                }
                return items
            }
        }
    }

    public func saveProjectNote(_ note: ProjectNote) throws {
        try queue.sync {
            let sql = """
            INSERT INTO project_notes (id, project_id, title, content, color, is_pinned, tags_json, created_at, updated_at)
            VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)
            ON CONFLICT(id) DO UPDATE SET
                project_id = excluded.project_id,
                title = excluded.title,
                content = excluded.content,
                color = excluded.color,
                is_pinned = excluded.is_pinned,
                tags_json = excluded.tags_json,
                updated_at = excluded.updated_at;
            """
            try withStatement(sql) { stmt in
                bindText(stmt, 1, note.id)
                bindText(stmt, 2, note.projectId)
                bindText(stmt, 3, note.title)
                bindText(stmt, 4, note.content)
                bindText(stmt, 5, note.colorHex)
                sqlite3_bind_int(stmt, 6, note.isPinned ? 1 : 0)
                bindText(stmt, 7, encodeJSON(note.tags))
                bindText(stmt, 8, formatDate(note.createdAt))
                bindText(stmt, 9, formatDate(note.updatedAt))
                guard sqlite3_step(stmt) == SQLITE_DONE else {
                    throw DatabaseError.stepFailed(lastErrorMessage())
                }
            }
        }
    }

    public func deleteProjectNote(id: String) throws {
        try queue.sync {
            try withStatement("DELETE FROM project_notes WHERE id = ?;") { stmt in
                bindText(stmt, 1, id)
                guard sqlite3_step(stmt) == SQLITE_DONE else {
                    throw DatabaseError.stepFailed(lastErrorMessage())
                }
            }
        }
    }

    // MARK: - Connected Accounts

    public func fetchConnectedAccounts() throws -> [ConnectedAccount] {
        try queue.sync {
            let sql = """
            SELECT id, provider, account_name, external_account_id, avatar_url, credential_reference, created_at, updated_at
            FROM connected_accounts
            ORDER BY created_at DESC;
            """
            return try withStatement(sql) { stmt in
                var items: [ConnectedAccount] = []
                while sqlite3_step(stmt) == SQLITE_ROW {
                    items.append(ConnectedAccount(
                        id: columnText(stmt, 0) ?? "",
                        provider: columnText(stmt, 1) ?? "github",
                        accountName: columnText(stmt, 2) ?? "",
                        externalAccountId: columnText(stmt, 3),
                        avatarUrl: columnText(stmt, 4),
                        credentialReference: columnText(stmt, 5) ?? "",
                        createdAt: parseDate(columnText(stmt, 6)) ?? Date(),
                        updatedAt: parseDate(columnText(stmt, 7)) ?? Date()
                    ))
                }
                return items
            }
        }
    }

    public func saveConnectedAccount(_ account: ConnectedAccount) throws {
        try queue.sync {
            let sql = """
            INSERT INTO connected_accounts (id, provider, account_name, external_account_id, avatar_url, credential_reference, created_at, updated_at)
            VALUES (?, ?, ?, ?, ?, ?, ?, ?)
            ON CONFLICT(id) DO UPDATE SET
                account_name = excluded.account_name,
                external_account_id = excluded.external_account_id,
                avatar_url = excluded.avatar_url,
                credential_reference = excluded.credential_reference,
                updated_at = excluded.updated_at;
            """
            try withStatement(sql) { stmt in
                bindText(stmt, 1, account.id)
                bindText(stmt, 2, account.provider)
                bindText(stmt, 3, account.accountName)
                bindText(stmt, 4, account.externalAccountId)
                bindText(stmt, 5, account.avatarUrl)
                bindText(stmt, 6, account.credentialReference)
                bindText(stmt, 7, formatDate(account.createdAt))
                bindText(stmt, 8, formatDate(account.updatedAt))
                guard sqlite3_step(stmt) == SQLITE_DONE else {
                    throw DatabaseError.stepFailed(lastErrorMessage())
                }
            }
        }
    }

    public func deleteConnectedAccount(id: String) throws {
        try queue.sync {
            try withStatement("DELETE FROM connected_accounts WHERE id = ?;") { stmt in
                bindText(stmt, 1, id)
                guard sqlite3_step(stmt) == SQLITE_DONE else {
                    throw DatabaseError.stepFailed(lastErrorMessage())
                }
            }
        }
    }

    // MARK: - Project Repositories & Cache

    public func fetchProjectRepositories() throws -> [ProjectRepository] {
        try queue.sync {
            let sql = """
            SELECT id, project_id, connected_account_id, provider, external_repository_id, owner,
                   repository_name, repository_url, default_branch, is_primary, last_synced_at, created_at, updated_at
            FROM project_repositories
            ORDER BY is_primary DESC, created_at ASC;
            """
            return try withStatement(sql) { stmt in
                var items: [ProjectRepository] = []
                while sqlite3_step(stmt) == SQLITE_ROW {
                    items.append(ProjectRepository(
                        id: columnText(stmt, 0) ?? "",
                        projectId: columnText(stmt, 1) ?? "",
                        connectedAccountId: columnText(stmt, 2),
                        provider: columnText(stmt, 3) ?? "github",
                        externalRepositoryId: columnText(stmt, 4),
                        owner: columnText(stmt, 5) ?? "",
                        repositoryName: columnText(stmt, 6) ?? "",
                        repositoryUrl: columnText(stmt, 7) ?? "",
                        defaultBranch: columnText(stmt, 8),
                        isPrimary: sqlite3_column_int(stmt, 9) != 0,
                        lastSyncedAt: parseDate(columnText(stmt, 10)),
                        createdAt: parseDate(columnText(stmt, 11)) ?? Date(),
                        updatedAt: parseDate(columnText(stmt, 12)) ?? Date()
                    ))
                }
                return items
            }
        }
    }

    public func saveProjectRepository(_ repo: ProjectRepository) throws {
        try queue.sync {
            let sql = """
            INSERT INTO project_repositories (
                id, project_id, connected_account_id, provider, external_repository_id, owner,
                repository_name, repository_url, default_branch, is_primary, last_synced_at, created_at, updated_at
            )
            VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
            ON CONFLICT(id) DO UPDATE SET
                connected_account_id = excluded.connected_account_id,
                default_branch = excluded.default_branch,
                is_primary = excluded.is_primary,
                last_synced_at = excluded.last_synced_at,
                updated_at = excluded.updated_at;
            """
            try withStatement(sql) { stmt in
                bindText(stmt, 1, repo.id)
                bindText(stmt, 2, repo.projectId)
                bindText(stmt, 3, repo.connectedAccountId)
                bindText(stmt, 4, repo.provider)
                bindText(stmt, 5, repo.externalRepositoryId)
                bindText(stmt, 6, repo.owner)
                bindText(stmt, 7, repo.repositoryName)
                bindText(stmt, 8, repo.repositoryUrl)
                bindText(stmt, 9, repo.defaultBranch)
                sqlite3_bind_int(stmt, 10, repo.isPrimary ? 1 : 0)
                bindText(stmt, 11, repo.lastSyncedAt.map(formatDate))
                bindText(stmt, 12, formatDate(repo.createdAt))
                bindText(stmt, 13, formatDate(repo.updatedAt))
                guard sqlite3_step(stmt) == SQLITE_DONE else {
                    throw DatabaseError.stepFailed(lastErrorMessage())
                }
            }
        }
    }

    public func deleteProjectRepository(id: String) throws {
        try queue.sync {
            try withStatement("DELETE FROM project_repositories WHERE id = ?;") { stmt in
                bindText(stmt, 1, id)
                guard sqlite3_step(stmt) == SQLITE_DONE else {
                    throw DatabaseError.stepFailed(lastErrorMessage())
                }
            }
        }
    }

    public func fetchRepositoryCaches() throws -> [String: RepositoryCache] {
        try queue.sync {
            let sql = """
            SELECT repository_id, description, visibility, primary_language, stars_count, forks_count,
                   open_issues_count, open_pull_requests_count, latest_commit_sha, latest_commit_message,
                   latest_commit_author, latest_commit_date, last_updated_at, last_synced_at
            FROM repository_cache;
            """
            return try withStatement(sql) { stmt in
                var map: [String: RepositoryCache] = [:]
                while sqlite3_step(stmt) == SQLITE_ROW {
                    let repoId = columnText(stmt, 0) ?? ""
                    map[repoId] = RepositoryCache(
                        repositoryId: repoId,
                        description: columnText(stmt, 1),
                        visibility: columnText(stmt, 2) ?? "public",
                        primaryLanguage: columnText(stmt, 3),
                        starsCount: Int(sqlite3_column_int(stmt, 4)),
                        forksCount: Int(sqlite3_column_int(stmt, 5)),
                        openIssuesCount: Int(sqlite3_column_int(stmt, 6)),
                        openPullRequestsCount: Int(sqlite3_column_int(stmt, 7)),
                        latestCommitSha: columnText(stmt, 8),
                        latestCommitMessage: columnText(stmt, 9),
                        latestCommitAuthor: columnText(stmt, 10),
                        latestCommitDate: parseDate(columnText(stmt, 11)),
                        lastUpdatedAt: parseDate(columnText(stmt, 12)),
                        lastSyncedAt: parseDate(columnText(stmt, 13)) ?? Date()
                    )
                }
                return map
            }
        }
    }

    public func saveRepositoryCache(_ cache: RepositoryCache) throws {
        try queue.sync {
            let sql = """
            INSERT INTO repository_cache (
                repository_id, description, visibility, primary_language, stars_count, forks_count,
                open_issues_count, open_pull_requests_count, latest_commit_sha, latest_commit_message,
                latest_commit_author, latest_commit_date, last_updated_at, last_synced_at
            )
            VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
            ON CONFLICT(repository_id) DO UPDATE SET
                description = excluded.description,
                visibility = excluded.visibility,
                primary_language = excluded.primary_language,
                stars_count = excluded.stars_count,
                forks_count = excluded.forks_count,
                open_issues_count = excluded.open_issues_count,
                open_pull_requests_count = excluded.open_pull_requests_count,
                latest_commit_sha = excluded.latest_commit_sha,
                latest_commit_message = excluded.latest_commit_message,
                latest_commit_author = excluded.latest_commit_author,
                latest_commit_date = excluded.latest_commit_date,
                last_updated_at = excluded.last_updated_at,
                last_synced_at = excluded.last_synced_at;
            """
            try withStatement(sql) { stmt in
                bindText(stmt, 1, cache.repositoryId)
                bindText(stmt, 2, cache.description)
                bindText(stmt, 3, cache.visibility)
                bindText(stmt, 4, cache.primaryLanguage)
                sqlite3_bind_int(stmt, 5, Int32(cache.starsCount))
                sqlite3_bind_int(stmt, 6, Int32(cache.forksCount))
                sqlite3_bind_int(stmt, 7, Int32(cache.openIssuesCount))
                sqlite3_bind_int(stmt, 8, Int32(cache.openPullRequestsCount))
                bindText(stmt, 9, cache.latestCommitSha)
                bindText(stmt, 10, cache.latestCommitMessage)
                bindText(stmt, 11, cache.latestCommitAuthor)
                bindText(stmt, 12, cache.latestCommitDate.map(formatDate))
                bindText(stmt, 13, cache.lastUpdatedAt.map(formatDate))
                bindText(stmt, 14, formatDate(cache.lastSyncedAt))
                guard sqlite3_step(stmt) == SQLITE_DONE else {
                    throw DatabaseError.stepFailed(lastErrorMessage())
                }
            }
        }
    }

    // MARK: - Pull Requests, Issues, Commits

    public func fetchPullRequests(repositoryId: String? = nil) throws -> [CachedPullRequest] {
        try queue.sync {
            let sql = repositoryId == nil
                ? "SELECT id, repository_id, number, title, state, is_draft, is_merged, author, source_branch, target_branch, html_url, created_at, updated_at FROM pull_requests ORDER BY updated_at DESC;"
                : "SELECT id, repository_id, number, title, state, is_draft, is_merged, author, source_branch, target_branch, html_url, created_at, updated_at FROM pull_requests WHERE repository_id = ? ORDER BY updated_at DESC;"
            return try withStatement(sql) { stmt in
                if let repositoryId {
                    bindText(stmt, 1, repositoryId)
                }
                var items: [CachedPullRequest] = []
                while sqlite3_step(stmt) == SQLITE_ROW {
                    items.append(CachedPullRequest(
                        id: columnText(stmt, 0) ?? "",
                        repositoryId: columnText(stmt, 1) ?? "",
                        number: Int(sqlite3_column_int(stmt, 2)),
                        title: columnText(stmt, 3) ?? "",
                        state: columnText(stmt, 4) ?? "open",
                        isDraft: sqlite3_column_int(stmt, 5) != 0,
                        isMerged: sqlite3_column_int(stmt, 6) != 0,
                        author: columnText(stmt, 7) ?? "",
                        sourceBranch: columnText(stmt, 8) ?? "",
                        targetBranch: columnText(stmt, 9) ?? "",
                        htmlUrl: columnText(stmt, 10) ?? "",
                        createdAt: parseDate(columnText(stmt, 11)) ?? Date(),
                        updatedAt: parseDate(columnText(stmt, 12)) ?? Date()
                    ))
                }
                return items
            }
        }
    }

    public func replacePullRequests(for repositoryId: String, items: [CachedPullRequest]) throws {
        try queue.sync {
            try withStatement("DELETE FROM pull_requests WHERE repository_id = ?;") { stmt in
                bindText(stmt, 1, repositoryId)
                guard sqlite3_step(stmt) == SQLITE_DONE else {
                    throw DatabaseError.stepFailed(lastErrorMessage())
                }
            }
            let insertSQL = """
            INSERT INTO pull_requests (id, repository_id, number, title, state, is_draft, is_merged, author, source_branch, target_branch, html_url, created_at, updated_at)
            VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?);
            """
            for pr in items {
                try withStatement(insertSQL) { stmt in
                    bindText(stmt, 1, pr.id)
                    bindText(stmt, 2, repositoryId)
                    sqlite3_bind_int(stmt, 3, Int32(pr.number))
                    bindText(stmt, 4, pr.title)
                    bindText(stmt, 5, pr.state)
                    sqlite3_bind_int(stmt, 6, pr.isDraft ? 1 : 0)
                    sqlite3_bind_int(stmt, 7, pr.isMerged ? 1 : 0)
                    bindText(stmt, 8, pr.author)
                    bindText(stmt, 9, pr.sourceBranch)
                    bindText(stmt, 10, pr.targetBranch)
                    bindText(stmt, 11, pr.htmlUrl)
                    bindText(stmt, 12, formatDate(pr.createdAt))
                    bindText(stmt, 13, formatDate(pr.updatedAt))
                    guard sqlite3_step(stmt) == SQLITE_DONE else {
                        throw DatabaseError.stepFailed(lastErrorMessage())
                    }
                }
            }
        }
    }

    public func fetchIssues(repositoryId: String? = nil) throws -> [CachedIssue] {
        try queue.sync {
            let sql = repositoryId == nil
                ? "SELECT id, repository_id, number, title, state, labels_json, assignees_json, milestone, html_url, created_at, updated_at FROM issues ORDER BY updated_at DESC;"
                : "SELECT id, repository_id, number, title, state, labels_json, assignees_json, milestone, html_url, created_at, updated_at FROM issues WHERE repository_id = ? ORDER BY updated_at DESC;"
            return try withStatement(sql) { stmt in
                if let repositoryId {
                    bindText(stmt, 1, repositoryId)
                }
                var items: [CachedIssue] = []
                while sqlite3_step(stmt) == SQLITE_ROW {
                    items.append(CachedIssue(
                        id: columnText(stmt, 0) ?? "",
                        repositoryId: columnText(stmt, 1) ?? "",
                        number: Int(sqlite3_column_int(stmt, 2)),
                        title: columnText(stmt, 3) ?? "",
                        state: columnText(stmt, 4) ?? "open",
                        labels: decodeJSON(columnText(stmt, 5), fallback: [String]()),
                        assignees: decodeJSON(columnText(stmt, 6), fallback: [String]()),
                        milestone: columnText(stmt, 7),
                        htmlUrl: columnText(stmt, 8) ?? "",
                        createdAt: parseDate(columnText(stmt, 9)) ?? Date(),
                        updatedAt: parseDate(columnText(stmt, 10)) ?? Date()
                    ))
                }
                return items
            }
        }
    }

    public func replaceIssues(for repositoryId: String, items: [CachedIssue]) throws {
        try queue.sync {
            try withStatement("DELETE FROM issues WHERE repository_id = ?;") { stmt in
                bindText(stmt, 1, repositoryId)
                guard sqlite3_step(stmt) == SQLITE_DONE else {
                    throw DatabaseError.stepFailed(lastErrorMessage())
                }
            }
            let insertSQL = """
            INSERT INTO issues (id, repository_id, number, title, state, labels_json, assignees_json, milestone, html_url, created_at, updated_at)
            VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?);
            """
            for issue in items {
                try withStatement(insertSQL) { stmt in
                    bindText(stmt, 1, issue.id)
                    bindText(stmt, 2, repositoryId)
                    sqlite3_bind_int(stmt, 3, Int32(issue.number))
                    bindText(stmt, 4, issue.title)
                    bindText(stmt, 5, issue.state)
                    bindText(stmt, 6, encodeJSON(issue.labels))
                    bindText(stmt, 7, encodeJSON(issue.assignees))
                    bindText(stmt, 8, issue.milestone)
                    bindText(stmt, 9, issue.htmlUrl)
                    bindText(stmt, 10, formatDate(issue.createdAt))
                    bindText(stmt, 11, formatDate(issue.updatedAt))
                    guard sqlite3_step(stmt) == SQLITE_DONE else {
                        throw DatabaseError.stepFailed(lastErrorMessage())
                    }
                }
            }
        }
    }

    public func fetchCommits(repositoryId: String? = nil) throws -> [CachedCommit] {
        try queue.sync {
            let sql = repositoryId == nil
                ? "SELECT sha, repository_id, message, author, committed_at, html_url FROM commits ORDER BY committed_at DESC;"
                : "SELECT sha, repository_id, message, author, committed_at, html_url FROM commits WHERE repository_id = ? ORDER BY committed_at DESC;"
            return try withStatement(sql) { stmt in
                if let repositoryId {
                    bindText(stmt, 1, repositoryId)
                }
                var items: [CachedCommit] = []
                while sqlite3_step(stmt) == SQLITE_ROW {
                    items.append(CachedCommit(
                        sha: columnText(stmt, 0) ?? "",
                        repositoryId: columnText(stmt, 1) ?? "",
                        message: columnText(stmt, 2) ?? "",
                        author: columnText(stmt, 3) ?? "",
                        committedAt: parseDate(columnText(stmt, 4)) ?? Date(),
                        htmlUrl: columnText(stmt, 5) ?? ""
                    ))
                }
                return items
            }
        }
    }

    public func replaceCommits(for repositoryId: String, items: [CachedCommit]) throws {
        try queue.sync {
            try withStatement("DELETE FROM commits WHERE repository_id = ?;") { stmt in
                bindText(stmt, 1, repositoryId)
                guard sqlite3_step(stmt) == SQLITE_DONE else {
                    throw DatabaseError.stepFailed(lastErrorMessage())
                }
            }
            let insertSQL = """
            INSERT INTO commits (sha, repository_id, message, author, committed_at, html_url)
            VALUES (?, ?, ?, ?, ?, ?);
            """
            for commit in items {
                try withStatement(insertSQL) { stmt in
                    bindText(stmt, 1, commit.sha)
                    bindText(stmt, 2, repositoryId)
                    bindText(stmt, 3, commit.message)
                    bindText(stmt, 4, commit.author)
                    bindText(stmt, 5, formatDate(commit.committedAt))
                    bindText(stmt, 6, commit.htmlUrl)
                    guard sqlite3_step(stmt) == SQLITE_DONE else {
                        throw DatabaseError.stepFailed(lastErrorMessage())
                    }
                }
            }
        }
    }

    // MARK: - Deployments

    public func fetchDeployments() throws -> [DeploymentEnvironment] {
        try queue.sync {
            let sql = """
            SELECT id, project_id, name, environment, provider, url, branch, status, last_deployed_at, notes, created_at, updated_at
            FROM deployments
            ORDER BY created_at ASC;
            """
            return try withStatement(sql) { stmt in
                var items: [DeploymentEnvironment] = []
                while sqlite3_step(stmt) == SQLITE_ROW {
                    let statusRaw = columnText(stmt, 7) ?? "configured"
                    items.append(DeploymentEnvironment(
                        id: columnText(stmt, 0) ?? "",
                        projectId: columnText(stmt, 1) ?? "",
                        name: columnText(stmt, 2) ?? "",
                        environmentType: columnText(stmt, 3) ?? "Production",
                        provider: columnText(stmt, 4) ?? "Custom URL",
                        url: columnText(stmt, 5) ?? "",
                        branch: columnText(stmt, 6),
                        status: DeploymentStatus(rawValue: statusRaw) ?? .configured,
                        lastDeployedAt: parseDate(columnText(stmt, 8)),
                        notes: columnText(stmt, 9) ?? "",
                        createdAt: parseDate(columnText(stmt, 10)) ?? Date(),
                        updatedAt: parseDate(columnText(stmt, 11)) ?? Date()
                    ))
                }
                return items
            }
        }
    }

    public func saveDeployment(_ deployment: DeploymentEnvironment) throws {
        try queue.sync {
            let sql = """
            INSERT INTO deployments (id, project_id, name, environment, provider, url, branch, status, last_deployed_at, notes, created_at, updated_at)
            VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
            ON CONFLICT(id) DO UPDATE SET
                name = excluded.name,
                environment = excluded.environment,
                provider = excluded.provider,
                url = excluded.url,
                branch = excluded.branch,
                status = excluded.status,
                last_deployed_at = excluded.last_deployed_at,
                notes = excluded.notes,
                updated_at = excluded.updated_at;
            """
            try withStatement(sql) { stmt in
                bindText(stmt, 1, deployment.id)
                bindText(stmt, 2, deployment.projectId)
                bindText(stmt, 3, deployment.name)
                bindText(stmt, 4, deployment.environmentType)
                bindText(stmt, 5, deployment.provider)
                bindText(stmt, 6, deployment.url)
                bindText(stmt, 7, deployment.branch)
                bindText(stmt, 8, deployment.status.rawValue)
                bindText(stmt, 9, deployment.lastDeployedAt.map(formatDate))
                bindText(stmt, 10, deployment.notes)
                bindText(stmt, 11, formatDate(deployment.createdAt))
                bindText(stmt, 12, formatDate(deployment.updatedAt))
                guard sqlite3_step(stmt) == SQLITE_DONE else {
                    throw DatabaseError.stepFailed(lastErrorMessage())
                }
            }
        }
    }

    public func deleteDeployment(id: String) throws {
        try queue.sync {
            try withStatement("DELETE FROM deployments WHERE id = ?;") { stmt in
                bindText(stmt, 1, id)
                guard sqlite3_step(stmt) == SQLITE_DONE else {
                    throw DatabaseError.stepFailed(lastErrorMessage())
                }
            }
        }
    }

    // MARK: - Project Links

    public func fetchProjectLinks() throws -> [ProjectLink] {
        try queue.sync {
            let sql = """
            SELECT id, project_id, title, url, type, description, icon, is_pinned, created_at
            FROM project_links
            ORDER BY is_pinned DESC, created_at ASC;
            """
            return try withStatement(sql) { stmt in
                var items: [ProjectLink] = []
                while sqlite3_step(stmt) == SQLITE_ROW {
                    let typeRaw = columnText(stmt, 4) ?? "Other"
                    items.append(ProjectLink(
                        id: columnText(stmt, 0) ?? "",
                        projectId: columnText(stmt, 1) ?? "",
                        title: columnText(stmt, 2) ?? "",
                        url: columnText(stmt, 3) ?? "",
                        type: ProjectLinkType(rawValue: typeRaw) ?? .other,
                        description: columnText(stmt, 5) ?? "",
                        icon: columnText(stmt, 6),
                        isPinned: sqlite3_column_int(stmt, 7) != 0,
                        createdAt: parseDate(columnText(stmt, 8)) ?? Date()
                    ))
                }
                return items
            }
        }
    }

    public func saveProjectLink(_ link: ProjectLink) throws {
        try queue.sync {
            let sql = """
            INSERT INTO project_links (id, project_id, title, url, type, description, icon, is_pinned, created_at)
            VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)
            ON CONFLICT(id) DO UPDATE SET
                title = excluded.title,
                url = excluded.url,
                type = excluded.type,
                description = excluded.description,
                icon = excluded.icon,
                is_pinned = excluded.is_pinned;
            """
            try withStatement(sql) { stmt in
                bindText(stmt, 1, link.id)
                bindText(stmt, 2, link.projectId)
                bindText(stmt, 3, link.title)
                bindText(stmt, 4, link.url)
                bindText(stmt, 5, link.type.rawValue)
                bindText(stmt, 6, link.description)
                bindText(stmt, 7, link.icon)
                sqlite3_bind_int(stmt, 8, link.isPinned ? 1 : 0)
                bindText(stmt, 9, formatDate(link.createdAt))
                guard sqlite3_step(stmt) == SQLITE_DONE else {
                    throw DatabaseError.stepFailed(lastErrorMessage())
                }
            }
        }
    }

    public func deleteProjectLink(id: String) throws {
        try queue.sync {
            try withStatement("DELETE FROM project_links WHERE id = ?;") { stmt in
                bindText(stmt, 1, id)
                guard sqlite3_step(stmt) == SQLITE_DONE else {
                    throw DatabaseError.stepFailed(lastErrorMessage())
                }
            }
        }
    }

    // MARK: - Activity Logs

    public func fetchActivityLogs(limit: Int = 200) throws -> [ActivityLog] {
        try queue.sync {
            let sql = """
            SELECT id, workspace_id, project_id, event_type, title, detail, source, created_at
            FROM activity_logs
            ORDER BY created_at DESC
            LIMIT ?;
            """
            return try withStatement(sql) { stmt in
                sqlite3_bind_int(stmt, 1, Int32(limit))
                var items: [ActivityLog] = []
                while sqlite3_step(stmt) == SQLITE_ROW {
                    let eventRaw = columnText(stmt, 3) ?? "project_opened"
                    items.append(ActivityLog(
                        id: columnText(stmt, 0) ?? "",
                        workspaceId: columnText(stmt, 1),
                        projectId: columnText(stmt, 2),
                        eventType: ActivityEventType(rawValue: eventRaw) ?? .projectOpened,
                        title: columnText(stmt, 4) ?? "",
                        detail: columnText(stmt, 5) ?? "",
                        source: columnText(stmt, 6) ?? "local",
                        createdAt: parseDate(columnText(stmt, 7)) ?? Date()
                    ))
                }
                return items
            }
        }
    }

    public func appendActivityLog(_ log: ActivityLog) throws {
        try queue.sync {
            let sql = """
            INSERT INTO activity_logs (id, workspace_id, project_id, event_type, title, detail, source, created_at)
            VALUES (?, ?, ?, ?, ?, ?, ?, ?);
            """
            try withStatement(sql) { stmt in
                bindText(stmt, 1, log.id)
                bindText(stmt, 2, log.workspaceId)
                bindText(stmt, 3, log.projectId)
                bindText(stmt, 4, log.eventType.rawValue)
                bindText(stmt, 5, log.title)
                bindText(stmt, 6, log.detail)
                bindText(stmt, 7, log.source)
                bindText(stmt, 8, formatDate(log.createdAt))
                guard sqlite3_step(stmt) == SQLITE_DONE else {
                    throw DatabaseError.stepFailed(lastErrorMessage())
                }
            }
        }
    }

    // MARK: - Settings

    public func getSetting(forKey key: String) throws -> String? {
        try queue.sync {
            try withStatement("SELECT value FROM settings WHERE key = ?;") { stmt in
                bindText(stmt, 1, key)
                guard sqlite3_step(stmt) == SQLITE_ROW else { return nil }
                return columnText(stmt, 0)
            }
        }
    }

    public func setSetting(_ value: String, forKey key: String) throws {
        try queue.sync {
            let sql = """
            INSERT INTO settings (key, value) VALUES (?, ?)
            ON CONFLICT(key) DO UPDATE SET value = excluded.value;
            """
            try withStatement(sql) { stmt in
                bindText(stmt, 1, key)
                bindText(stmt, 2, value)
                guard sqlite3_step(stmt) == SQLITE_DONE else {
                    throw DatabaseError.stepFailed(lastErrorMessage())
                }
            }
        }
    }

    // MARK: - Maintenance, Backup & Restore

    public func deduplicateConnectedAccounts() throws -> [String] {
        try queue.sync {
            let accounts = try fetchConnectedAccountsUnlocked()
            var keptByKey: [String: ConnectedAccount] = [:]
            var duplicateCredentialRefs: [String] = []

            for account in accounts {
                let key = "\(account.provider.lowercased())::\(account.accountName.lowercased())"
                if let kept = keptByKey[key] {
                    try execute("UPDATE workspaces SET default_github_account_id = '\(escapeSQL(kept.id))' WHERE default_github_account_id = '\(escapeSQL(account.id))';")
                    try execute("UPDATE projects SET github_account_id = '\(escapeSQL(kept.id))' WHERE github_account_id = '\(escapeSQL(account.id))';")
                    try execute("UPDATE project_repositories SET connected_account_id = '\(escapeSQL(kept.id))' WHERE connected_account_id = '\(escapeSQL(account.id))';")
                    try execute("DELETE FROM connected_accounts WHERE id = '\(escapeSQL(account.id))';")
                    duplicateCredentialRefs.append(account.credentialReference)
                } else {
                    keptByKey[key] = account
                }
            }
            return duplicateCredentialRefs
        }
    }

    private func fetchConnectedAccountsUnlocked() throws -> [ConnectedAccount] {
        let sql = """
        SELECT id, provider, account_name, external_account_id, avatar_url, credential_reference, created_at, updated_at
        FROM connected_accounts
        ORDER BY created_at ASC;
        """
        return try withStatement(sql) { stmt in
            var items: [ConnectedAccount] = []
            while sqlite3_step(stmt) == SQLITE_ROW {
                items.append(ConnectedAccount(
                    id: columnText(stmt, 0) ?? "",
                    provider: columnText(stmt, 1) ?? "github",
                    accountName: columnText(stmt, 2) ?? "",
                    externalAccountId: columnText(stmt, 3),
                    avatarUrl: columnText(stmt, 4),
                    credentialReference: columnText(stmt, 5) ?? "",
                    createdAt: parseDate(columnText(stmt, 6)) ?? Date(),
                    updatedAt: parseDate(columnText(stmt, 7)) ?? Date()
                ))
            }
            return items
        }
    }

    private func escapeSQL(_ value: String) -> String {
        value.replacingOccurrences(of: "'", with: "''")
    }

    public func createBackup(to destinationURL: URL) throws {
        try queue.sync {
            try execute("PRAGMA wal_checkpoint(TRUNCATE);")
            if FileManager.default.fileExists(atPath: destinationURL.path) {
                try FileManager.default.removeItem(at: destinationURL)
            }
            try FileManager.default.copyItem(at: URL(fileURLWithPath: databasePath), to: destinationURL)
        }
    }

    public func restoreBackup(from sourceURL: URL) throws {
        try queue.sync {
            if let db {
                sqlite3_close(db)
                self.db = nil
            }
            let dbURL = URL(fileURLWithPath: databasePath)
            let shmURL = URL(fileURLWithPath: databasePath + "-shm")
            let walURL = URL(fileURLWithPath: databasePath + "-wal")
            try? FileManager.default.removeItem(at: shmURL)
            try? FileManager.default.removeItem(at: walURL)
            if FileManager.default.fileExists(atPath: dbURL.path) {
                try FileManager.default.removeItem(at: dbURL)
            }
            try FileManager.default.copyItem(at: sourceURL, to: dbURL)
            try open()
            try migrate()
        }
    }

    public func clearGitHubCache() throws {
        try queue.sync {
            try execute("DELETE FROM pull_requests;")
            try execute("DELETE FROM issues;")
            try execute("DELETE FROM commits;")
            try execute("DELETE FROM repository_cache;")
        }
    }

    public func resetAllData() throws {
        try queue.sync {
            try execute("DELETE FROM activity_logs;")
            try execute("DELETE FROM project_notes;")
            try execute("DELETE FROM project_links;")
            try execute("DELETE FROM deployments;")
            try execute("DELETE FROM commits;")
            try execute("DELETE FROM issues;")
            try execute("DELETE FROM pull_requests;")
            try execute("DELETE FROM repository_cache;")
            try execute("DELETE FROM project_repositories;")
            try execute("DELETE FROM projects;")
            try execute("DELETE FROM workspaces;")
            try execute("DELETE FROM connected_accounts;")
            try execute("DELETE FROM settings WHERE key = 'did_seed_defaults';")
        }
    }
}
