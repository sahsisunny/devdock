import Foundation
import SQLite3

public enum ReadKitError: Error, LocalizedError, Sendable, Equatable {
    case databaseNotFound(String)
    case databaseLocked
    case openFailed(String)
    case schemaMismatch(String)
    case accessDisabled
    case writeAccessDisabled
    case projectNotFound(String)
    case queryFailed(String)

    public var errorDescription: String? {
        switch self {
        case .databaseNotFound(let path):
            return "DevDock database not found at \(path). Open DevDock once to initialize it."
        case .databaseLocked:
            return "DevDock database is temporarily locked by another writer. Please try again."
        case .openFailed(let message):
            return "Failed to open DevDock database read-only: \(message)"
        case .schemaMismatch(let details):
            return "The DevDock database version is not recognized and devdock-mcp must be updated. (\(details))"
        case .accessDisabled:
            return "MCP access is disabled in DevDock Settings."
        case .writeAccessDisabled:
            return "MCP write access is disabled in DevDock Settings."
        case .projectNotFound(let id):
            return "Project not found for id '\(id)'."
        case .queryFailed(let message):
            return "Failed to query DevDock database: \(message)"
        }
    }
}

public final class ReadOnlyDatabaseReader: @unchecked Sendable {
    public static let defaultLimit = 50
    public static let maxLimit = 200
    public static let maxNoteContentCharacters = 20_000
    public static let maxResponseBytes = 200_000
    public static let consentSettingKey = "mcp_read_enabled"
    public static let writeConsentSettingKey = "mcp_write_enabled"
    public static let busyTimeoutMilliseconds = 5000

    /// Strictly required schema subset. Never inspects or reads credential/GitHub tables.
    private static let requiredSchema: [(table: String, columns: [String])] = [
        ("workspaces", ["id", "name", "icon", "is_archived"]),
        ("categories", ["id", "name"]),
        ("project_statuses", ["id", "name"]),
        ("ide_configurations", ["id", "name"]),
        ("projects", [
            "id", "workspace_id", "category_id", "name", "description",
            "directory", "ide_id", "status", "is_favorite", "tags_json",
            "start_date", "landing_page_url", "last_opened_at", "open_count"
        ]),
        ("project_notes", [
            "id", "project_id", "title", "content", "color",
            "is_pinned", "tags_json", "updated_at"
        ]),
        ("project_links", [
            "id", "project_id", "title", "url", "type", "description", "is_pinned"
        ]),
        ("deployments", [
            "id", "project_id", "name", "environment", "provider",
            "url", "branch", "status", "last_deployed_at"
        ]),
        ("activity_logs", ["id"]),
        ("settings", ["key", "value"])
    ]

    public let databasePath: String
    private let queue = DispatchQueue(label: "com.devdock.readkit.database", qos: .userInitiated)
    private var db: OpaquePointer?

    public static func defaultDatabasePath() -> String {
        DevDockPaths.defaultDatabaseURL().path
    }

    public init(databasePath: String = ReadOnlyDatabaseReader.defaultDatabasePath()) throws {
        self.databasePath = databasePath

        guard FileManager.default.fileExists(atPath: databasePath) else {
            throw ReadKitError.databaseNotFound(databasePath)
        }

        do {
            try openAndConfigure(flags: SQLITE_OPEN_READONLY | SQLITE_OPEN_FULLMUTEX)
        } catch let error as ReadKitError {
            // A WAL-mode SQLite DB whose last writer exited cleanly has no -shm/-wal sidecar files.
            // Opening strictly SQLITE_OPEN_READONLY fails with SQLITE_CANTOPEN because SQLite cannot
            // create the -shm shared-memory index. Fall back to READWRITE (without CREATE) and
            // immediately enforce PRAGMA query_only = ON so all SQL writes remain rejected.
            if case .queryFailed(let msg) = error,
               msg.localizedCaseInsensitiveContains("unable to open database file") {
                try openAndConfigure(flags: SQLITE_OPEN_READWRITE | SQLITE_OPEN_FULLMUTEX)
            } else if case .openFailed(let msg) = error,
                      msg.localizedCaseInsensitiveContains("unable to open database file") {
                try openAndConfigure(flags: SQLITE_OPEN_READWRITE | SQLITE_OPEN_FULLMUTEX)
            } else {
                throw error
            }
        }
    }

    private func openAndConfigure(flags: Int32) throws {
        var handle: OpaquePointer?
        let openStatus = sqlite3_open_v2(databasePath, &handle, flags, nil)
        guard openStatus == SQLITE_OK, let opened = handle else {
            let message = handle.flatMap { String(cString: sqlite3_errmsg($0)) } ?? "Unknown SQLite error"
            if let handle {
                sqlite3_close(handle)
            }
            if openStatus == SQLITE_BUSY || openStatus == SQLITE_LOCKED {
                throw ReadKitError.databaseLocked
            }
            throw ReadKitError.openFailed(message)
        }

        self.db = opened
        do {
            try executePragma("PRAGMA busy_timeout = \(Self.busyTimeoutMilliseconds);")
            try executePragma("PRAGMA query_only = ON;")
            try validateSchema()
        } catch {
            sqlite3_close(opened)
            self.db = nil
            throw error
        }
    }

    deinit {
        if let db {
            sqlite3_close(db)
        }
    }

    // MARK: - Consent & Schema Validation

    /// Validates that required tables and columns exist without modifying the database.
    public func validateSchema() throws {
        try queue.sync {
            try validateSchemaUnlocked()
        }
    }

    /// Returns true strictly when `settings.value == "true"` for `mcp_read_enabled`.
    public func isReadAccessEnabled() throws -> Bool {
        try queue.sync {
            try isReadAccessEnabledUnlocked()
        }
    }

    /// Returns true strictly when `settings.value == "true"` for `mcp_write_enabled`.
    public func isWriteAccessEnabled() throws -> Bool {
        try queue.sync {
            try isSettingTrueUnlocked(key: Self.writeConsentSettingKey)
        }
    }

    private func ensureConsentUnlocked() throws {
        guard try isReadAccessEnabledUnlocked() else {
            throw ReadKitError.accessDisabled
        }
    }

    private func isReadAccessEnabledUnlocked() throws -> Bool {
        try isSettingTrueUnlocked(key: Self.consentSettingKey)
    }

    private func isSettingTrueUnlocked(key: String) throws -> Bool {
        let value = try withStatement("SELECT value FROM settings WHERE key = ?;") { stmt in
            bindText(stmt, 1, key)
            let step = sqlite3_step(stmt)
            if step == SQLITE_ROW {
                return columnText(stmt, 0)
            }
            if step == SQLITE_DONE {
                return nil
            }
            throw mapSQLiteError(step)
        }
        return value == "true"
    }

    private func validateSchemaUnlocked() throws {
        for requirement in Self.requiredSchema {
            let existingColumns = try fetchTableColumnsUnlocked(table: requirement.table)
            if existingColumns.isEmpty {
                throw ReadKitError.schemaMismatch("missing table '\(requirement.table)'")
            }
            for col in requirement.columns where !existingColumns.contains(col) {
                throw ReadKitError.schemaMismatch("missing column '\(requirement.table).\(col)'")
            }
        }
    }

    private func fetchTableColumnsUnlocked(table: String) throws -> Set<String> {
        // Table names come strictly from the static `requiredSchema` allowlist.
        var cols = Set<String>()
        try withStatement("PRAGMA table_info(\"\(table)\");") { stmt in
            while true {
                let step = sqlite3_step(stmt)
                if step == SQLITE_ROW {
                    if let name = columnText(stmt, 1) {
                        cols.insert(name)
                    }
                } else if step == SQLITE_DONE {
                    break
                } else {
                    throw mapSQLiteError(step)
                }
            }
        }
        return cols
    }

    // MARK: - Tool Queries

    public func listProfiles(includeArchived: Bool = false) throws -> ListProfilesResponse {
        try queue.sync {
            try ensureConsentUnlocked()

            let sql = includeArchived
                ? """
                  SELECT w.id, w.name, w.icon, w.is_archived, COUNT(p.id) AS project_count
                  FROM workspaces w
                  LEFT JOIN projects p ON p.workspace_id = w.id
                  GROUP BY w.id, w.name, w.icon, w.is_archived
                  ORDER BY w.name COLLATE NOCASE ASC;
                  """
                : """
                  SELECT w.id, w.name, w.icon, w.is_archived, COUNT(p.id) AS project_count
                  FROM workspaces w
                  LEFT JOIN projects p ON p.workspace_id = w.id
                  WHERE w.is_archived = 0
                  GROUP BY w.id, w.name, w.icon, w.is_archived
                  ORDER BY w.name COLLATE NOCASE ASC;
                  """

            let profiles: [ProfileDTO] = try withStatement(sql) { stmt in
                var items: [ProfileDTO] = []
                while true {
                    let step = sqlite3_step(stmt)
                    if step == SQLITE_ROW {
                        let nameRed = Redactor.redact(columnText(stmt, 1) ?? "")
                        items.append(ProfileDTO(
                            id: columnText(stmt, 0) ?? "",
                            name: nameRed.text,
                            icon: columnText(stmt, 2) ?? "folder.fill",
                            projectCount: Int(sqlite3_column_int64(stmt, 4)),
                            isArchived: sqlite3_column_int(stmt, 3) != 0,
                            redacted: nameRed.redacted ? true : nil
                        ))
                    } else if step == SQLITE_DONE {
                        break
                    } else {
                        throw mapSQLiteError(step)
                    }
                }
                return items
            }

            let capped = capArray(profiles, maxBytes: Self.maxResponseBytes)
            return ListProfilesResponse(
                profiles: capped.items,
                truncated: capped.truncated ? true : nil
            )
        }
    }

    public func listProjects(filter: ProjectQueryFilter = ProjectQueryFilter()) throws -> ListProjectsResponse {
        try queue.sync {
            try ensureConsentUnlocked()

            let effectiveLimit = clampLimit(filter.limit)
            let effectiveOffset = max(0, filter.offset)

            var whereClauses: [String] = []
            var bindings: [SQLiteBinding] = []

            if let profile = filter.profile?.trimmingCharacters(in: .whitespacesAndNewlines), !profile.isEmpty {
                whereClauses.append("(w.id = ? OR LOWER(w.name) = LOWER(?))")
                bindings.append(.text(profile))
                bindings.append(.text(profile))
            }

            if let status = filter.status?.trimmingCharacters(in: .whitespacesAndNewlines), !status.isEmpty {
                whereClauses.append("(p.status = ? OR LOWER(COALESCE(s.name, p.status)) = LOWER(?))")
                bindings.append(.text(status))
                bindings.append(.text(status))
            }

            if let category = filter.category?.trimmingCharacters(in: .whitespacesAndNewlines), !category.isEmpty {
                whereClauses.append("(c.id = ? OR LOWER(COALESCE(c.name, '')) = LOWER(?))")
                bindings.append(.text(category))
                bindings.append(.text(category))
            }

            if filter.favoritesOnly {
                whereClauses.append("p.is_favorite = 1")
            }

            if let query = filter.query?.trimmingCharacters(in: .whitespacesAndNewlines), !query.isEmpty {
                let pattern = "%\(Self.escapeLikePattern(query))%"
                whereClauses.append("(p.name LIKE ? ESCAPE '\\' OR p.description LIKE ? ESCAPE '\\' OR p.tags_json LIKE ? ESCAPE '\\')")
                bindings.append(.text(pattern))
                bindings.append(.text(pattern))
                bindings.append(.text(pattern))
            }

            let whereSQL = whereClauses.isEmpty ? "" : "WHERE " + whereClauses.joined(separator: " AND ")

            let countSQL = """
            SELECT COUNT(*)
            FROM projects p
            JOIN workspaces w ON w.id = p.workspace_id
            LEFT JOIN categories c ON c.id = p.category_id
            LEFT JOIN project_statuses s ON s.id = p.status
            \(whereSQL);
            """

            let total: Int = try withStatement(countSQL) { stmt in
                bindAll(stmt, bindings)
                let step = sqlite3_step(stmt)
                if step == SQLITE_ROW {
                    return Int(sqlite3_column_int64(stmt, 0))
                }
                if step == SQLITE_DONE {
                    return 0
                }
                throw mapSQLiteError(step)
            }

            let dataSQL = """
            SELECT
                p.id,
                p.name,
                p.description,
                w.id,
                w.name,
                c.id,
                c.name,
                p.status,
                s.name,
                p.is_favorite,
                p.tags_json,
                p.directory,
                i.id,
                i.name,
                p.last_opened_at,
                p.open_count
            FROM projects p
            JOIN workspaces w ON w.id = p.workspace_id
            LEFT JOIN categories c ON c.id = p.category_id
            LEFT JOIN project_statuses s ON s.id = p.status
            LEFT JOIN ide_configurations i ON i.id = p.ide_id
            \(whereSQL)
            ORDER BY p.is_favorite DESC, COALESCE(p.last_opened_at, '') DESC, p.name COLLATE NOCASE ASC
            LIMIT ? OFFSET ?;
            """

            let items: [ProjectSummaryDTO] = try withStatement(dataSQL) { stmt in
                var allBindings = bindings
                allBindings.append(.int(Int64(effectiveLimit)))
                allBindings.append(.int(Int64(effectiveOffset)))
                bindAll(stmt, allBindings)

                var results: [ProjectSummaryDTO] = []
                while true {
                    let step = sqlite3_step(stmt)
                    if step == SQLITE_ROW {
                        results.append(decodeProjectSummaryRow(stmt))
                    } else if step == SQLITE_DONE {
                        break
                    } else {
                        throw mapSQLiteError(step)
                    }
                }
                return results
            }

            let capped = capArray(items, maxBytes: Self.maxResponseBytes)
            let isTruncated = capped.truncated || (effectiveOffset + capped.items.count < total)
            return ListProjectsResponse(
                projects: capped.items,
                total: total,
                offset: effectiveOffset,
                limit: effectiveLimit,
                truncated: isTruncated ? true : nil
            )
        }
    }

    public func getProject(id: String) throws -> ProjectDetailDTO {
        let baseData: (
            summary: ProjectSummaryDTO,
            startDate: String?,
            landingPageUrl: String?,
            rawDirectory: String?,
            links: [ProjectLinkDTO],
            deployments: [DeploymentDTO],
            noteCount: Int,
            checklist: ChecklistTotalsDTO,
            didRedactExtra: Bool
        ) = try queue.sync {
            try ensureConsentUnlocked()

            let projectSQL = """
            SELECT
                p.id,
                p.name,
                p.description,
                w.id,
                w.name,
                c.id,
                c.name,
                p.status,
                s.name,
                p.is_favorite,
                p.tags_json,
                p.directory,
                i.id,
                i.name,
                p.last_opened_at,
                p.open_count,
                p.start_date,
                p.landing_page_url
            FROM projects p
            JOIN workspaces w ON w.id = p.workspace_id
            LEFT JOIN categories c ON c.id = p.category_id
            LEFT JOIN project_statuses s ON s.id = p.status
            LEFT JOIN ide_configurations i ON i.id = p.ide_id
            WHERE p.id = ?;
            """

            let fetched = try withStatement(projectSQL) { stmt -> (ProjectSummaryDTO, String?, String?, String?, Bool)? in
                bindText(stmt, 1, id)
                let step = sqlite3_step(stmt)
                if step == SQLITE_DONE {
                    return nil
                }
                guard step == SQLITE_ROW else {
                    throw mapSQLiteError(step)
                }
                let summary = decodeProjectSummaryRow(stmt)
                let rawDirectory = columnText(stmt, 11)
                let startDate = Self.formatUTCISO8601(columnText(stmt, 16))
                let landingRed = Redactor.redactOptional(columnText(stmt, 17))
                return (summary, startDate, landingRed.text, rawDirectory, landingRed.redacted)
            }

            guard let (summary, startDate, landingPageUrl, rawDirectory, landingRedacted) = fetched else {
                throw ReadKitError.projectNotFound(id)
            }

            let links = try fetchLinksUnlocked(projectId: id)
            let deployments = try fetchDeploymentsUnlocked(projectId: id)
            let (noteCount, openCount, doneCount) = try fetchNoteAndChecklistCountsUnlocked(projectId: id)

            let anyExtraRedacted = landingRedacted
                || links.contains(where: { $0.redacted == true })
                || deployments.contains(where: { $0.redacted == true })

            return (
                summary: summary,
                startDate: startDate,
                landingPageUrl: landingPageUrl,
                rawDirectory: rawDirectory,
                links: links,
                deployments: deployments,
                noteCount: noteCount,
                checklist: ChecklistTotalsDTO(open: openCount, done: doneCount),
                didRedactExtra: anyExtraRedacted
            )
        }

        // Run live git inspection outside the DB queue so slow git calls never block DB reads.
        let gitResult = SafeGitInspector.inspect(directory: baseData.rawDirectory)
        let redactedAny = baseData.summary.redacted == true
            || baseData.didRedactExtra
            || gitResult.git?.redacted == true

        return ProjectDetailDTO(
            id: baseData.summary.id,
            name: baseData.summary.name,
            description: baseData.summary.description,
            profile: baseData.summary.profile,
            category: baseData.summary.category,
            status: baseData.summary.status,
            isFavorite: baseData.summary.isFavorite,
            tags: baseData.summary.tags,
            path: baseData.summary.path,
            preferredIDE: baseData.summary.preferredIDE,
            lastOpenedAt: baseData.summary.lastOpenedAt,
            openCount: baseData.summary.openCount,
            startDate: baseData.startDate,
            landingPageUrl: baseData.landingPageUrl,
            links: baseData.links,
            deployments: baseData.deployments,
            noteCount: baseData.noteCount,
            checklist: baseData.checklist,
            git: gitResult.git,
            gitReason: gitResult.reason,
            redacted: redactedAny ? true : nil
        )
    }

    public func getProjectNotes(projectId: String, includeDone: Bool = true) throws -> GetProjectNotesResponse {
        try queue.sync {
            try ensureConsentUnlocked()
            guard try projectExistsUnlocked(id: projectId) else {
                throw ReadKitError.projectNotFound(projectId)
            }

            let sql = """
            SELECT id, title, content, color, is_pinned, tags_json, updated_at
            FROM project_notes
            WHERE project_id = ?
            ORDER BY is_pinned DESC, updated_at DESC;
            """

            let notes: [ProjectNoteDTO] = try withStatement(sql) { stmt in
                bindText(stmt, 1, projectId)
                var items: [ProjectNoteDTO] = []
                while true {
                    let step = sqlite3_step(stmt)
                    if step == SQLITE_ROW {
                        let noteId = columnText(stmt, 0) ?? ""
                        let rawTitle = columnText(stmt, 1) ?? ""
                        let rawContent = columnText(stmt, 2) ?? ""
                        let color = columnText(stmt, 3) ?? "#8B5CF6"
                        let isPinned = sqlite3_column_int(stmt, 4) != 0
                        let rawTags = decodeTagsJSON(columnText(stmt, 5))
                        let updatedAt = Self.formatUTCISO8601(columnText(stmt, 6)) ?? ""

                        let titleRed = Redactor.redact(rawTitle)
                        let tagsResult = redactStrings(rawTags)

                        // Parse checklist items from full content first, then redact each item text.
                        let parsedItems = NoteChecklistParser.parseChecklistItems(
                            in: rawContent,
                            includeDone: includeDone
                        )
                        var checklistRedacted = false
                        let redactedItems: [ParsedChecklistItem] = parsedItems.map { item in
                            let itemRed = Redactor.redact(item.text)
                            if itemRed.redacted { checklistRedacted = true }
                            return ParsedChecklistItem(
                                id: item.id,
                                line: item.line,
                                text: itemRed.text,
                                done: item.done
                            )
                        }

                        // Redact content before truncation so partial secrets cannot leak across boundaries.
                        let contentRed = Redactor.redact(rawContent)
                        var finalContent = contentRed.text
                        var noteTruncated = false
                        if finalContent.count > Self.maxNoteContentCharacters {
                            finalContent = String(finalContent.prefix(Self.maxNoteContentCharacters))
                            noteTruncated = true
                        }

                        let anyRedacted = titleRed.redacted || tagsResult.redacted || contentRed.redacted || checklistRedacted

                        items.append(ProjectNoteDTO(
                            id: noteId,
                            title: titleRed.text,
                            tags: tagsResult.items,
                            isPinned: isPinned,
                            color: color,
                            updatedAt: updatedAt,
                            content: finalContent,
                            checklistItems: redactedItems,
                            truncated: noteTruncated ? true : nil,
                            redacted: anyRedacted ? true : nil
                        ))
                    } else if step == SQLITE_DONE {
                        break
                    } else {
                        throw mapSQLiteError(step)
                    }
                }
                return items
            }

            let capped = capArray(notes, maxBytes: Self.maxResponseBytes)
            let anyNoteTruncated = capped.items.contains(where: { $0.truncated == true })
            return GetProjectNotesResponse(
                projectId: projectId,
                notes: capped.items,
                truncated: (capped.truncated || anyNoteTruncated) ? true : nil
            )
        }
    }

    public func search(query: String, limit: Int = defaultLimit) throws -> SearchResponse {
        try queue.sync {
            try ensureConsentUnlocked()

            let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty else {
                return SearchResponse(query: "", hits: [], truncated: nil)
            }

            let effectiveLimit = clampLimit(limit)
            let escaped = Self.escapeLikePattern(trimmed)
            let pattern = "%\(escaped)%"
            var hits: [SearchHitDTO] = []

            // 1) Projects
            if hits.count < effectiveLimit {
                let remaining = effectiveLimit - hits.count
                let sql = """
                SELECT id, name, description, tags_json
                FROM projects
                WHERE name LIKE ? ESCAPE '\\'
                   OR description LIKE ? ESCAPE '\\'
                   OR tags_json LIKE ? ESCAPE '\\'
                ORDER BY is_favorite DESC, name COLLATE NOCASE ASC
                LIMIT ?;
                """
                try withStatement(sql) { stmt in
                    bindText(stmt, 1, pattern)
                    bindText(stmt, 2, pattern)
                    bindText(stmt, 3, pattern)
                    sqlite3_bind_int(stmt, 4, Int32(remaining))
                    while true {
                        let step = sqlite3_step(stmt)
                        if step == SQLITE_ROW {
                            let pid = columnText(stmt, 0) ?? ""
                            let rawName = columnText(stmt, 1) ?? ""
                            let rawDesc = columnText(stmt, 2) ?? ""
                            let tags = decodeTagsJSON(columnText(stmt, 3))
                            let sourceText = !rawDesc.isEmpty ? rawDesc : tags.joined(separator: ", ")
                            let rawSnippet = makeSnippet(from: sourceText, matching: trimmed, fallback: rawName)
                            let nameRed = Redactor.redact(rawName)
                            let snippetRed = Redactor.redact(rawSnippet)
                            hits.append(SearchHitDTO(
                                type: "project",
                                projectId: pid,
                                projectName: nameRed.text,
                                snippet: snippetRed.text,
                                redacted: (nameRed.redacted || snippetRed.redacted) ? true : nil
                            ))
                        } else if step == SQLITE_DONE {
                            break
                        } else {
                            throw mapSQLiteError(step)
                        }
                    }
                }
            }

            // 2) Notes
            if hits.count < effectiveLimit {
                let remaining = effectiveLimit - hits.count
                let sql = """
                SELECT n.project_id, p.name, n.title, n.content, n.tags_json
                FROM project_notes n
                JOIN projects p ON p.id = n.project_id
                WHERE n.title LIKE ? ESCAPE '\\'
                   OR n.content LIKE ? ESCAPE '\\'
                   OR n.tags_json LIKE ? ESCAPE '\\'
                ORDER BY n.is_pinned DESC, n.updated_at DESC
                LIMIT ?;
                """
                try withStatement(sql) { stmt in
                    bindText(stmt, 1, pattern)
                    bindText(stmt, 2, pattern)
                    bindText(stmt, 3, pattern)
                    sqlite3_bind_int(stmt, 4, Int32(remaining))
                    while true {
                        let step = sqlite3_step(stmt)
                        if step == SQLITE_ROW {
                            let pid = columnText(stmt, 0) ?? ""
                            let rawProjectName = columnText(stmt, 1) ?? ""
                            let rawTitle = columnText(stmt, 2) ?? ""
                            let rawContent = columnText(stmt, 3) ?? ""
                            let tags = decodeTagsJSON(columnText(stmt, 4)).joined(separator: ", ")

                            // Redact before building snippet so secret context isn't sliced oddly.
                            let contentRed = Redactor.redact(rawContent)
                            let titleRed = Redactor.redact(rawTitle)
                            let projectRed = Redactor.redact(rawProjectName)
                            let tagsRed = Redactor.redact(tags)

                            let combined = [titleRed.text, contentRed.text, tagsRed.text]
                                .filter { !$0.isEmpty }
                                .joined(separator: " — ")
                            let snippet = makeSnippet(from: combined, matching: trimmed, fallback: titleRed.text)
                            let anyRedacted = contentRed.redacted || titleRed.redacted || projectRed.redacted || tagsRed.redacted

                            hits.append(SearchHitDTO(
                                type: "note",
                                projectId: pid,
                                projectName: projectRed.text,
                                snippet: snippet,
                                redacted: anyRedacted ? true : nil
                            ))
                        } else if step == SQLITE_DONE {
                            break
                        } else {
                            throw mapSQLiteError(step)
                        }
                    }
                }
            }

            // 3) Links
            if hits.count < effectiveLimit {
                let remaining = effectiveLimit - hits.count
                let sql = """
                SELECT l.project_id, p.name, l.title, l.url, l.description
                FROM project_links l
                JOIN projects p ON p.id = l.project_id
                WHERE l.title LIKE ? ESCAPE '\\'
                   OR l.url LIKE ? ESCAPE '\\'
                   OR l.description LIKE ? ESCAPE '\\'
                ORDER BY l.is_pinned DESC, l.title COLLATE NOCASE ASC
                LIMIT ?;
                """
                try withStatement(sql) { stmt in
                    bindText(stmt, 1, pattern)
                    bindText(stmt, 2, pattern)
                    bindText(stmt, 3, pattern)
                    sqlite3_bind_int(stmt, 4, Int32(remaining))
                    while true {
                        let step = sqlite3_step(stmt)
                        if step == SQLITE_ROW {
                            let pid = columnText(stmt, 0) ?? ""
                            let rawProjectName = columnText(stmt, 1) ?? ""
                            let rawTitle = columnText(stmt, 2) ?? ""
                            let rawURL = columnText(stmt, 3) ?? ""
                            let rawDesc = columnText(stmt, 4) ?? ""

                            let projectRed = Redactor.redact(rawProjectName)
                            let titleRed = Redactor.redact(rawTitle)
                            let urlRed = Redactor.stripURLCredentials(rawURL)
                            let descRed = Redactor.redact(rawDesc)
                            let anyRedacted = projectRed.redacted || titleRed.redacted || urlRed.redacted || descRed.redacted

                            let combined = [titleRed.text, urlRed.text, descRed.text]
                                .filter { !$0.isEmpty }
                                .joined(separator: " — ")
                            let snippet = makeSnippet(from: combined, matching: trimmed, fallback: titleRed.text)

                            hits.append(SearchHitDTO(
                                type: "link",
                                projectId: pid,
                                projectName: projectRed.text,
                                snippet: snippet,
                                redacted: anyRedacted ? true : nil
                            ))
                        } else if step == SQLITE_DONE {
                            break
                        } else {
                            throw mapSQLiteError(step)
                        }
                    }
                }
            }

            let capped = capArray(hits, maxBytes: Self.maxResponseBytes)
            let queryRed = Redactor.redact(trimmed)
            return SearchResponse(
                query: queryRed.text,
                hits: capped.items,
                truncated: (capped.truncated || hits.count >= effectiveLimit) ? true : nil
            )
        }
    }

    public func getRecentActivity(limit: Int = defaultLimit) throws -> RecentActivityDTO {
        try queue.sync {
            try ensureConsentUnlocked()
            let effectiveLimit = clampLimit(limit)

            let mostSQL = """
            SELECT p.id, p.name, w.id, w.name, p.open_count, p.last_opened_at
            FROM projects p
            JOIN workspaces w ON w.id = p.workspace_id
            WHERE p.open_count > 0
            ORDER BY p.open_count DESC, COALESCE(p.last_opened_at, '') DESC, p.name COLLATE NOCASE ASC
            LIMIT ?;
            """

            let recentSQL = """
            SELECT p.id, p.name, w.id, w.name, p.open_count, p.last_opened_at
            FROM projects p
            JOIN workspaces w ON w.id = p.workspace_id
            WHERE p.last_opened_at IS NOT NULL AND TRIM(p.last_opened_at) != ''
            ORDER BY p.last_opened_at DESC, p.name COLLATE NOCASE ASC
            LIMIT ?;
            """

            let mostOpened = try fetchActivityRowsUnlocked(sql: mostSQL, limit: effectiveLimit)
            let recentlyOpened = try fetchActivityRowsUnlocked(sql: recentSQL, limit: effectiveLimit)

            let cappedMost = capArray(mostOpened, maxBytes: Self.maxResponseBytes / 2)
            let cappedRecent = capArray(recentlyOpened, maxBytes: Self.maxResponseBytes / 2)
            let isTruncated = cappedMost.truncated || cappedRecent.truncated

            return RecentActivityDTO(
                mostOpened: cappedMost.items,
                recentlyOpened: cappedRecent.items,
                truncated: isTruncated ? true : nil
            )
        }
    }

    // MARK: - Internal Helpers

    private func fetchActivityRowsUnlocked(sql: String, limit: Int) throws -> [RecentProjectActivityDTO] {
        try withStatement(sql) { stmt in
            sqlite3_bind_int(stmt, 1, Int32(limit))
            var rows: [RecentProjectActivityDTO] = []
            while true {
                let step = sqlite3_step(stmt)
                if step == SQLITE_ROW {
                    let nameRed = Redactor.redact(columnText(stmt, 1) ?? "")
                    let profileNameRed = Redactor.redact(columnText(stmt, 3) ?? "")
                    let anyRedacted = nameRed.redacted || profileNameRed.redacted
                    rows.append(RecentProjectActivityDTO(
                        id: columnText(stmt, 0) ?? "",
                        name: nameRed.text,
                        profile: NamedRefDTO(
                            id: columnText(stmt, 2) ?? "",
                            name: profileNameRed.text
                        ),
                        openCount: Int(sqlite3_column_int64(stmt, 4)),
                        lastOpenedAt: Self.formatUTCISO8601(columnText(stmt, 5)),
                        redacted: anyRedacted ? true : nil
                    ))
                } else if step == SQLITE_DONE {
                    break
                } else {
                    throw mapSQLiteError(step)
                }
            }
            return rows
        }
    }

    private func decodeProjectSummaryRow(_ stmt: OpaquePointer) -> ProjectSummaryDTO {
        let nameRed = Redactor.redact(columnText(stmt, 1) ?? "")
        let descRed = Redactor.redact(columnText(stmt, 2) ?? "")
        let profileNameRed = Redactor.redact(columnText(stmt, 4) ?? "")
        let categoryId = columnText(stmt, 5)
        let categoryName = columnText(stmt, 6)
        let categoryDTO: NamedRefDTO? = categoryId.map { id in
            NamedRefDTO(id: id, name: categoryName ?? id)
        }
        let statusId = columnText(stmt, 7) ?? "idea"
        let statusName = columnText(stmt, 8) ?? statusId.replacingOccurrences(of: "_", with: " ").capitalized
        let isFavorite = sqlite3_column_int(stmt, 9) != 0
        let tagsRes = redactStrings(decodeTagsJSON(columnText(stmt, 10)))
        let pathRed = Redactor.redactOptional(columnText(stmt, 11))
        let ideId = columnText(stmt, 12)
        let ideName = columnText(stmt, 13)
        let ideDTO: NamedRefDTO? = ideId.map { id in
            NamedRefDTO(id: id, name: ideName ?? id)
        }
        let lastOpenedAt = Self.formatUTCISO8601(columnText(stmt, 14))
        let openCount = Int(sqlite3_column_int64(stmt, 15))

        let anyRedacted = nameRed.redacted
            || descRed.redacted
            || profileNameRed.redacted
            || tagsRes.redacted
            || pathRed.redacted

        return ProjectSummaryDTO(
            id: columnText(stmt, 0) ?? "",
            name: nameRed.text,
            description: descRed.text,
            profile: NamedRefDTO(id: columnText(stmt, 3) ?? "", name: profileNameRed.text),
            category: categoryDTO,
            status: NamedRefDTO(id: statusId, name: statusName),
            isFavorite: isFavorite,
            tags: tagsRes.items,
            path: pathRed.text,
            preferredIDE: ideDTO,
            lastOpenedAt: lastOpenedAt,
            openCount: openCount,
            redacted: anyRedacted ? true : nil
        )
    }

    private func projectExistsUnlocked(id: String) throws -> Bool {
        try withStatement("SELECT 1 FROM projects WHERE id = ? LIMIT 1;") { stmt in
            bindText(stmt, 1, id)
            let step = sqlite3_step(stmt)
            if step == SQLITE_ROW { return true }
            if step == SQLITE_DONE { return false }
            throw mapSQLiteError(step)
        }
    }

    private func fetchLinksUnlocked(projectId: String) throws -> [ProjectLinkDTO] {
        let sql = """
        SELECT id, title, url, type, description, is_pinned
        FROM project_links
        WHERE project_id = ?
        ORDER BY is_pinned DESC, title COLLATE NOCASE ASC;
        """
        return try withStatement(sql) { stmt in
            bindText(stmt, 1, projectId)
            var items: [ProjectLinkDTO] = []
            while true {
                let step = sqlite3_step(stmt)
                if step == SQLITE_ROW {
                    let titleRed = Redactor.redact(columnText(stmt, 1) ?? "")
                    let urlRed = Redactor.stripURLCredentials(columnText(stmt, 2) ?? "")
                    let descRed = Redactor.redact(columnText(stmt, 4) ?? "")
                    let anyRedacted = titleRed.redacted || urlRed.redacted || descRed.redacted
                    items.append(ProjectLinkDTO(
                        id: columnText(stmt, 0) ?? "",
                        title: titleRed.text,
                        url: urlRed.text,
                        type: columnText(stmt, 3) ?? "Other",
                        description: descRed.text,
                        isPinned: sqlite3_column_int(stmt, 5) != 0,
                        redacted: anyRedacted ? true : nil
                    ))
                } else if step == SQLITE_DONE {
                    break
                } else {
                    throw mapSQLiteError(step)
                }
            }
            return items
        }
    }

    private func fetchDeploymentsUnlocked(projectId: String) throws -> [DeploymentDTO] {
        let sql = """
        SELECT id, name, environment, provider, url, branch, status, last_deployed_at
        FROM deployments
        WHERE project_id = ?
        ORDER BY name COLLATE NOCASE ASC;
        """
        return try withStatement(sql) { stmt in
            bindText(stmt, 1, projectId)
            var items: [DeploymentDTO] = []
            while true {
                let step = sqlite3_step(stmt)
                if step == SQLITE_ROW {
                    let nameRed = Redactor.redact(columnText(stmt, 1) ?? "")
                    let urlRed = Redactor.stripURLCredentials(columnText(stmt, 4) ?? "")
                    let branchRed = Redactor.redactOptional(columnText(stmt, 5))
                    let anyRedacted = nameRed.redacted || urlRed.redacted || branchRed.redacted
                    items.append(DeploymentDTO(
                        id: columnText(stmt, 0) ?? "",
                        name: nameRed.text,
                        environment: columnText(stmt, 2) ?? "",
                        provider: columnText(stmt, 3) ?? "",
                        url: urlRed.text,
                        branch: branchRed.text,
                        status: columnText(stmt, 6) ?? "configured",
                        lastDeployedAt: Self.formatUTCISO8601(columnText(stmt, 7)),
                        redacted: anyRedacted ? true : nil
                    ))
                } else if step == SQLITE_DONE {
                    break
                } else {
                    throw mapSQLiteError(step)
                }
            }
            return items
        }
    }

    private func fetchNoteAndChecklistCountsUnlocked(projectId: String) throws -> (noteCount: Int, open: Int, done: Int) {
        let sql = "SELECT content FROM project_notes WHERE project_id = ?;"
        return try withStatement(sql) { stmt in
            bindText(stmt, 1, projectId)
            var noteCount = 0
            var openCount = 0
            var doneCount = 0
            while true {
                let step = sqlite3_step(stmt)
                if step == SQLITE_ROW {
                    noteCount += 1
                    let content = columnText(stmt, 0) ?? ""
                    let items = NoteChecklistParser.parseChecklistItems(in: content, includeDone: true)
                    for item in items {
                        if item.done {
                            doneCount += 1
                        } else {
                            openCount += 1
                        }
                    }
                } else if step == SQLITE_DONE {
                    break
                } else {
                    throw mapSQLiteError(step)
                }
            }
            return (noteCount, openCount, doneCount)
        }
    }

    // MARK: - SQLite Primitives

    private enum SQLiteBinding {
        case text(String)
        case int(Int64)
    }

    private func executePragma(_ sql: String) throws {
        var errMsg: UnsafeMutablePointer<CChar>?
        let status = sqlite3_exec(db, sql, nil, nil, &errMsg)
        if status != SQLITE_OK {
            let msg = errMsg.map { String(cString: $0) } ?? lastErrorMessage()
            sqlite3_free(errMsg)
            if status == SQLITE_BUSY || status == SQLITE_LOCKED {
                throw ReadKitError.databaseLocked
            }
            throw ReadKitError.openFailed(msg)
        }
    }

    private func withStatement<T>(_ sql: String, body: (OpaquePointer) throws -> T) throws -> T {
        var stmt: OpaquePointer?
        let status = sqlite3_prepare_v2(db, sql, -1, &stmt, nil)
        guard status == SQLITE_OK, let prepared = stmt else {
            throw mapSQLiteError(status)
        }
        defer { sqlite3_finalize(prepared) }
        return try body(prepared)
    }

    private func bindAll(_ stmt: OpaquePointer, _ bindings: [SQLiteBinding]) {
        for (idx, binding) in bindings.enumerated() {
            let col = Int32(idx + 1)
            switch binding {
            case .text(let value):
                bindText(stmt, col, value)
            case .int(let value):
                sqlite3_bind_int64(stmt, col, value)
            }
        }
    }

    private func bindText(_ stmt: OpaquePointer, _ index: Int32, _ value: String) {
        let transient = unsafeBitCast(-1, to: sqlite3_destructor_type.self)
        sqlite3_bind_text(stmt, index, value, -1, transient)
    }

    private func columnText(_ stmt: OpaquePointer, _ index: Int32) -> String? {
        guard let cString = sqlite3_column_text(stmt, index) else { return nil }
        return String(cString: cString)
    }

    private func lastErrorMessage() -> String {
        guard let db else { return "Database closed" }
        return String(cString: sqlite3_errmsg(db))
    }

    private func mapSQLiteError(_ status: Int32) -> ReadKitError {
        if status == SQLITE_BUSY || status == SQLITE_LOCKED {
            return .databaseLocked
        }
        return .queryFailed(lastErrorMessage())
    }

    // MARK: - Formatting & Safety Utilities

    public static func escapeLikePattern(_ input: String) -> String {
        input
            .replacingOccurrences(of: "\\", with: "\\\\")
            .replacingOccurrences(of: "%", with: "\\%")
            .replacingOccurrences(of: "_", with: "\\_")
    }

    private func clampLimit(_ raw: Int) -> Int {
        if raw <= 0 { return Self.defaultLimit }
        return min(raw, Self.maxLimit)
    }

    private func decodeTagsJSON(_ raw: String?) -> [String] {
        guard let raw, let data = raw.data(using: .utf8),
              let decoded = try? JSONDecoder().decode([String].self, from: data) else {
            return []
        }
        return decoded
    }

    private func redactStrings(_ items: [String]) -> (items: [String], redacted: Bool) {
        var didRedact = false
        let out = items.map { item -> String in
            let res = Redactor.redact(item)
            if res.redacted { didRedact = true }
            return res.text
        }
        return (out, didRedact)
    }

    private func makeSnippet(from text: String, matching query: String, fallback: String) -> String {
        let collapsed = text
            .replacingOccurrences(of: "\r\n", with: " ")
            .replacingOccurrences(of: "\n", with: " ")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        guard !collapsed.isEmpty else { return fallback }
        let maxLen = 180
        guard let range = collapsed.range(of: query, options: .caseInsensitive) else {
            return collapsed.count > maxLen ? String(collapsed.prefix(maxLen)) + "…" : collapsed
        }
        let matchStart = collapsed.distance(from: collapsed.startIndex, to: range.lowerBound)
        let startOffset = max(0, matchStart - 50)
        let startIdx = collapsed.index(collapsed.startIndex, offsetBy: startOffset)
        let endIdx = collapsed.index(startIdx, offsetBy: min(maxLen, collapsed.distance(from: startIdx, to: collapsed.endIndex)))
        let prefix = startOffset > 0 ? "…" : ""
        let suffix = endIdx < collapsed.endIndex ? "…" : ""
        return prefix + String(collapsed[startIdx..<endIdx]) + suffix
    }

    private func capArray<T: Encodable>(_ items: [T], maxBytes: Int) -> (items: [T], truncated: Bool) {
        let encoder = JSONEncoder()
        var accepted: [T] = []
        var totalBytes = 2 // "[" + "]"
        for item in items {
            let encodedSize = (try? encoder.encode(item).count) ?? 0
            let nextTotal = totalBytes + encodedSize + (accepted.isEmpty ? 0 : 1)
            if nextTotal > maxBytes && !accepted.isEmpty {
                return (accepted, true)
            }
            accepted.append(item)
            totalBytes = nextTotal
        }
        return (accepted, false)
    }

    public static func formatUTCISO8601(_ raw: String?) -> String? {
        guard let raw else { return nil }
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }

        let fractional = ISO8601DateFormatter()
        fractional.formatOptions = [.withInternetDateTime, .withFractionalSeconds]

        let standard = ISO8601DateFormatter()
        standard.formatOptions = [.withInternetDateTime]

        let outFormatter = ISO8601DateFormatter()
        outFormatter.formatOptions = [.withInternetDateTime]
        outFormatter.timeZone = TimeZone(secondsFromGMT: 0)

        if let date = fractional.date(from: trimmed) ?? standard.date(from: trimmed) {
            return outFormatter.string(from: date)
        }

        let sqliteFormatter = DateFormatter()
        sqliteFormatter.locale = Locale(identifier: "en_US_POSIX")
        sqliteFormatter.timeZone = TimeZone(secondsFromGMT: 0)
        sqliteFormatter.dateFormat = "yyyy-MM-dd HH:mm:ss"
        if let date = sqliteFormatter.date(from: trimmed) {
            return outFormatter.string(from: date)
        }

        return trimmed
    }
}
