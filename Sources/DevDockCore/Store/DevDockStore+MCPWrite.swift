import DevDockReadKit
import Foundation

extension DevDockStore {
    private static let maxMCPNoteTitleChars = 200
    private static let maxMCPNoteBodyChars = 20_000
    private static let maxMCPTagsCount = 20

    public func isMCPReadEnabled() -> Bool {
        (try? database.getSetting(forKey: ReadOnlyDatabaseReader.consentSettingKey)) == "true"
    }

    public func isMCPWriteEnabled() -> Bool {
        (try? database.getSetting(forKey: ReadOnlyDatabaseReader.writeConsentSettingKey)) == "true"
    }

    /// Executes an authenticated same-user MCP write request on the main actor so DevDock remains
    /// the single writer to SQLite and SwiftUI views stay immediately in sync.
    public func handleMCPWriteRequest(_ request: MCPWriteRequest) -> MCPWriteResponse {
        // Re-verify both consent gates inside the running app on every write.
        guard isMCPReadEnabled() else {
            return MCPWriteResponse(
                ok: false,
                error: ReadKitError.accessDisabled.localizedDescription,
                errorOutcome: .disabled
            )
        }
        guard isMCPWriteEnabled() else {
            return MCPWriteResponse(
                ok: false,
                error: ReadKitError.writeAccessDisabled.localizedDescription,
                errorOutcome: .disabled
            )
        }

        switch request.action {
        case .openProject:
            return handleMCPOpenProject(request)
        case .addNote:
            return handleMCPAddNote(request)
        case .toggleChecklistItem:
            return handleMCPToggleChecklistItem(request)
        }
    }

    private func handleMCPOpenProject(_ request: MCPWriteRequest) -> MCPWriteResponse {
        guard let projectId = request.projectId?.trimmingCharacters(in: .whitespacesAndNewlines),
              !projectId.isEmpty else {
            return MCPWriteResponse(ok: false, error: "Missing required parameter 'id'.", errorOutcome: .error)
        }
        guard let project = projects.first(where: { $0.id == projectId }) else {
            return MCPWriteResponse(ok: false, error: "Project not found for id '\(projectId)'.", errorOutcome: .error)
        }

        let resolvedIDE: IDEConfiguration?
        if let ideQuery = request.ide?.trimmingCharacters(in: .whitespacesAndNewlines), !ideQuery.isEmpty {
            resolvedIDE = ideConfigurations.first(where: {
                $0.id == ideQuery || $0.name.compare(ideQuery, options: .caseInsensitive) == .orderedSame
            })
            guard resolvedIDE != nil else {
                return MCPWriteResponse(ok: false, error: "IDE not found for '\(ideQuery)'.", errorOutcome: .error)
            }
        } else {
            resolvedIDE = ideConfigurations.first(where: { $0.id == project.ideId })
        }

        do {
            // Note: intentionally does NOT switch global `gh` CLI account during MCP-triggered opens.
            try IDEService.launchProject(project, ide: resolvedIDE)
            var updated = project
            let now = Date()
            updated.lastOpenedAt = now
            updated.updatedAt = now
            updated.openCount += 1
            try database.saveProject(updated)
            try? logActivity(
                workspaceId: project.workspaceId,
                projectId: project.id,
                eventType: .projectOpened,
                title: "Opened \(project.name)",
                detail: (resolvedIDE.map { "in \($0.name)" } ?? "") + " (via MCP)"
            )
            projects = try database.fetchProjects()

            let payload = OpenProjectResultDTO(
                id: updated.id,
                name: updated.name,
                ide: resolvedIDE?.name,
                openCount: updated.openCount,
                lastOpenedAt: MCPActivityLog.formatTimestamp(now)
            )
            return encodeWriteSuccess(payload, count: 1)
        } catch {
            return MCPWriteResponse(ok: false, error: error.localizedDescription, errorOutcome: .error)
        }
    }

    private func handleMCPAddNote(_ request: MCPWriteRequest) -> MCPWriteResponse {
        guard let projectId = request.projectId?.trimmingCharacters(in: .whitespacesAndNewlines),
              !projectId.isEmpty else {
            return MCPWriteResponse(ok: false, error: "Missing required parameter 'projectId'.", errorOutcome: .error)
        }
        guard projects.contains(where: { $0.id == projectId }) else {
            return MCPWriteResponse(ok: false, error: "Project not found for id '\(projectId)'.", errorOutcome: .error)
        }

        let rawTitle = (request.title ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        let title = String(rawTitle.prefix(Self.maxMCPNoteTitleChars))
        let body = String((request.body ?? "").prefix(Self.maxMCPNoteBodyChars))
        let tags = Array((request.tags ?? []).map {
            $0.trimmingCharacters(in: .whitespacesAndNewlines)
        }.filter { !$0.isEmpty }.prefix(Self.maxMCPTagsCount))

        do {
            let created = try createNote(
                projectId: projectId,
                title: title,
                content: body,
                tags: tags
            )
            let payload = AddNoteResultDTO(
                id: created.id,
                projectId: created.projectId,
                title: created.title,
                tags: created.tags,
                updatedAt: MCPActivityLog.formatTimestamp(created.updatedAt)
            )
            return encodeWriteSuccess(payload, count: 1)
        } catch {
            return MCPWriteResponse(ok: false, error: error.localizedDescription, errorOutcome: .error)
        }
    }

    private func handleMCPToggleChecklistItem(_ request: MCPWriteRequest) -> MCPWriteResponse {
        guard let noteId = request.noteId?.trimmingCharacters(in: .whitespacesAndNewlines),
              !noteId.isEmpty else {
            return MCPWriteResponse(ok: false, error: "Missing required parameter 'noteId'.", errorOutcome: .error)
        }
        guard let itemId = request.itemId?.trimmingCharacters(in: .whitespacesAndNewlines),
              !itemId.isEmpty else {
            return MCPWriteResponse(ok: false, error: "Missing required parameter 'itemId'.", errorOutcome: .error)
        }
        guard let done = request.done else {
            return MCPWriteResponse(ok: false, error: "Missing required parameter 'done'.", errorOutcome: .error)
        }

        guard let existing = projectNotes.first(where: { $0.id == noteId }) else {
            return MCPWriteResponse(ok: false, error: "Note not found for id '\(noteId)'.", errorOutcome: .error)
        }

        switch NoteChecklistParser.settingChecklistItem(id: itemId, done: done, in: existing.content) {
        case .invalidItemID:
            return MCPWriteResponse(
                ok: false,
                error: "Invalid itemId format. Expected '<zero-based line>:<8 hex chars>'.",
                errorOutcome: .error
            )
        case .lineNotChecklist:
            return MCPWriteResponse(
                ok: false,
                error: "Checklist item not found at the specified line.",
                errorOutcome: .error
            )
        case .staleItem:
            return MCPWriteResponse(
                ok: false,
                error: "Checklist item has changed since it was last read. Call get_project_notes again.",
                errorOutcome: .error
            )
        case .updated(let newContent, let itemText, let newDone):
            var updated = existing
            updated.content = newContent
            do {
                try updateNote(updated)
                let redactedText = Redactor.redact(itemText)
                let payload = ToggleChecklistResultDTO(
                    noteId: existing.id,
                    itemId: itemId,
                    text: redactedText.text,
                    done: newDone,
                    updatedAt: MCPActivityLog.formatTimestamp(Date()),
                    redacted: redactedText.redacted ? true : nil
                )
                return encodeWriteSuccess(payload, count: 1)
            } catch {
                return MCPWriteResponse(ok: false, error: error.localizedDescription, errorOutcome: .error)
            }
        }
    }

    private func encodeWriteSuccess<T: Encodable>(_ payload: T, count: Int) -> MCPWriteResponse {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        guard let data = try? encoder.encode(payload) else {
            return MCPWriteResponse(ok: false, error: "Failed to encode write result.", errorOutcome: .error)
        }
        return MCPWriteResponse(
            ok: true,
            resultJSON: String(decoding: data, as: UTF8.self),
            resultCount: count
        )
    }
}

private struct OpenProjectResultDTO: Codable, Sendable {
    let id: String
    let name: String
    let ide: String?
    let openCount: Int
    let lastOpenedAt: String
}

private struct AddNoteResultDTO: Codable, Sendable {
    let id: String
    let projectId: String
    let title: String
    let tags: [String]
    let updatedAt: String
}

private struct ToggleChecklistResultDTO: Codable, Sendable {
    let noteId: String
    let itemId: String
    let text: String
    let done: Bool
    let updatedAt: String
    let redacted: Bool?
}
