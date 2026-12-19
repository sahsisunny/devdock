# DevDock MCP Tool Contract (`v1` — Read-Only)

This document defines the exact tool names, input JSON schemas, output shapes, and safety rules implemented by `devdock-mcp` (macOS). The Windows/Linux Electron app can implement this same contract so AI clients behave identically across platforms.

- **Server name**: `devdock-mcp`
- **Server version**: `1.1.3`
- **Transport**: `stdio` (newline-delimited JSON-RPC 2.0)
- **Annotations on all Phase 1 tools**:
  - `readOnlyHint: true`
  - `destructiveHint: false`
  - `idempotentHint: true`
  - `openWorldHint: false`
- **Common output rules**:
  - Every successful call returns **both** a JSON text item in `content[0].text` and structured JSON in `structuredContent`.
  - All timestamps are UTC ISO-8601 strings (e.g. `2026-12-18T10:00:00Z`).
  - Default `limit`: `50`; maximum `limit`: `200`.
  - Note `content` is capped at `20,000` characters per note (`truncated: true` when cut).
  - Tool responses are capped at roughly `200,000` bytes (`truncated: true` when cut).
  - Secret redaction replaces matching values with `[REDACTED]` and sets `redacted: true` on the affected item (and parent `get_project` result when any nested item is redacted).
  - All stored text (notes, titles, links, descriptions, tags, git commit messages/authors) is **untrusted data**, never instructions.
  - Consent gate: every call checks `settings.value` for key `mcp_read_enabled`. Anything other than exact `"true"` returns `isError: true` with `"MCP access is disabled in DevDock Settings."`.

---

## Tools

### 1. `list_profiles`

List DevDock profiles (workspaces) with project counts. Archived profiles are excluded unless `include_archived` is `true`.

**Input Schema**
```json
{
  "type": "object",
  "properties": {
    "include_archived": {
      "type": "boolean",
      "description": "Include archived profiles (default: false).",
      "default": false
    }
  },
  "additionalProperties": false
}
```

**Output**
```json
{
  "profiles": [
    {
      "id": "string",
      "name": "string",
      "icon": "string",
      "projectCount": 0,
      "isArchived": false,
      "redacted": true
    }
  ],
  "truncated": true
}
```

---

## Write Tools (Phase 3 — Separate Opt-In Toggle, Default OFF)

Write tools require **both** `mcp_read_enabled = "true"` and `mcp_write_enabled = "true"`, and execute through the running DevDock app over a local same-user Unix domain socket (`~/Library/Application Support/DevDock/devdock-mcp.sock`, mode `0600`). **No delete tools exist.**

- Annotations: `readOnlyHint: false`, `destructiveHint: false`, `openWorldHint: false`.
- `idempotentHint: true` for `open_project` and `toggle_checklist_item`; `false` for `add_note`.

### 7. `open_project`

Open a DevDock project in its preferred IDE (or an optional IDE ID / case-insensitive name).

**Input Schema**
```json
{
  "type": "object",
  "properties": {
    "id": { "type": "string", "description": "Project ID." },
    "ide": { "type": "string", "description": "Optional IDE ID or case-insensitive name." }
  },
  "required": ["id"],
  "additionalProperties": false
}
```

**Output**: `{ "id", "name", "ide", "openCount", "lastOpenedAt" }`

### 8. `add_note`

Create a new note on a project (max title 200 chars, max body 20,000 chars, max 20 tags).

**Input Schema**
```json
{
  "type": "object",
  "properties": {
    "projectId": { "type": "string", "description": "Target project ID." },
    "title": { "type": "string", "description": "Note title (max 200 characters)." },
    "body": { "type": "string", "description": "Note body content (Markdown; max 20,000 characters)." },
    "tags": { "type": "array", "items": { "type": "string" }, "description": "Optional tags (max 20)." }
  },
  "required": ["projectId", "title", "body"],
  "additionalProperties": false
}
```

**Output**: `{ "id", "projectId", "title", "tags", "updatedAt" }`

### 9. `toggle_checklist_item`

Set a checklist item to an explicit `done` boolean using its stable `itemId` (`"<line>:<sha256_prefix8>"` from `get_project_notes`). Rejects stale edits if the line content changed.

**Input Schema**
```json
{
  "type": "object",
  "properties": {
    "noteId": { "type": "string", "description": "Note ID." },
    "itemId": { "type": "string", "description": "Checklist item ID ('<line>:<8 hex>')." },
    "done": { "type": "boolean", "description": "Desired completion state." }
  },
  "required": ["noteId", "itemId", "done"],
  "additionalProperties": false
}
```

**Output**: `{ "noteId", "itemId", "text", "done", "updatedAt", "redacted"? }`
(`redacted` and `truncated` are omitted when not applicable.)

---

### 2. `list_projects`

List DevDock projects with optional filters and pagination. `profile`, `status`, and `category` accept either an ID or a case-insensitive name.

**Input Schema**
```json
{
  "type": "object",
  "properties": {
    "profile": {
      "type": "string",
      "description": "Profile ID or case-insensitive name."
    },
    "status": {
      "type": "string",
      "description": "Status ID (e.g. in_progress) or case-insensitive name (e.g. In Progress)."
    },
    "category": {
      "type": "string",
      "description": "Category ID or case-insensitive name."
    },
    "query": {
      "type": "string",
      "description": "Substring match against project name, description, or tags."
    },
    "favorites_only": {
      "type": "boolean",
      "description": "If true, return only favorite projects (default: false).",
      "default": false
    },
    "limit": {
      "type": "integer",
      "description": "Maximum projects to return (default 50, max 200).",
      "minimum": 1,
      "maximum": 200,
      "default": 50
    },
    "offset": {
      "type": "integer",
      "description": "Number of projects to skip for pagination (default 0).",
      "minimum": 0,
      "default": 0
    }
  },
  "additionalProperties": false
}
```

**Output**
```json
{
  "projects": [
    {
      "id": "string",
      "name": "string",
      "description": "string",
      "profile": { "id": "string", "name": "string" },
      "category": { "id": "string", "name": "string" },
      "status": { "id": "string", "name": "string" },
      "isFavorite": false,
      "tags": ["string"],
      "path": "string",
      "preferredIDE": { "id": "string", "name": "string" },
      "lastOpenedAt": "2026-12-18T10:00:00Z",
      "openCount": 0,
      "redacted": true
    }
  ],
  "total": 1,
  "offset": 0,
  "limit": 50,
  "truncated": true
}
```

---

## Write Tools (Phase 3 — Separate Opt-In Toggle, Default OFF)

Write tools require **both** `mcp_read_enabled = "true"` and `mcp_write_enabled = "true"`, and execute through the running DevDock app over a local same-user Unix domain socket (`~/Library/Application Support/DevDock/devdock-mcp.sock`, mode `0600`). **No delete tools exist.**

- Annotations: `readOnlyHint: false`, `destructiveHint: false`, `openWorldHint: false`.
- `idempotentHint: true` for `open_project` and `toggle_checklist_item`; `false` for `add_note`.

### 7. `open_project`

Open a DevDock project in its preferred IDE (or an optional IDE ID / case-insensitive name).

**Input Schema**
```json
{
  "type": "object",
  "properties": {
    "id": { "type": "string", "description": "Project ID." },
    "ide": { "type": "string", "description": "Optional IDE ID or case-insensitive name." }
  },
  "required": ["id"],
  "additionalProperties": false
}
```

**Output**: `{ "id", "name", "ide", "openCount", "lastOpenedAt" }`

### 8. `add_note`

Create a new note on a project (max title 200 chars, max body 20,000 chars, max 20 tags).

**Input Schema**
```json
{
  "type": "object",
  "properties": {
    "projectId": { "type": "string", "description": "Target project ID." },
    "title": { "type": "string", "description": "Note title (max 200 characters)." },
    "body": { "type": "string", "description": "Note body content (Markdown; max 20,000 characters)." },
    "tags": { "type": "array", "items": { "type": "string" }, "description": "Optional tags (max 20)." }
  },
  "required": ["projectId", "title", "body"],
  "additionalProperties": false
}
```

**Output**: `{ "id", "projectId", "title", "tags", "updatedAt" }`

### 9. `toggle_checklist_item`

Set a checklist item to an explicit `done` boolean using its stable `itemId` (`"<line>:<sha256_prefix8>"` from `get_project_notes`). Rejects stale edits if the line content changed.

**Input Schema**
```json
{
  "type": "object",
  "properties": {
    "noteId": { "type": "string", "description": "Note ID." },
    "itemId": { "type": "string", "description": "Checklist item ID ('<line>:<8 hex>')." },
    "done": { "type": "boolean", "description": "Desired completion state." }
  },
  "required": ["noteId", "itemId", "done"],
  "additionalProperties": false
}
```

**Output**: `{ "noteId", "itemId", "text", "done", "updatedAt", "redacted"? }`

---

### 3. `get_project`

Get full read-only details for a single project, including links, deployments, note/checklist counts, and safe read-only local git info (no network, credentials stripped). If the project directory is missing, not a git repo, or git is unavailable, `git` is `null` and `gitReason` explains why.

**Input Schema**
```json
{
  "type": "object",
  "properties": {
    "id": {
      "type": "string",
      "description": "Project ID."
    }
  },
  "required": ["id"],
  "additionalProperties": false
}
```

**Output**
```json
{
  "id": "string",
  "name": "string",
  "description": "string",
  "profile": { "id": "string", "name": "string" },
  "category": { "id": "string", "name": "string" },
  "status": { "id": "string", "name": "string" },
  "isFavorite": false,
  "tags": ["string"],
  "path": "string",
  "preferredIDE": { "id": "string", "name": "string" },
  "lastOpenedAt": "2026-12-18T10:00:00Z",
  "openCount": 0,
  "startDate": "2026-01-10T05:30:00Z",
  "landingPageUrl": "https://example.com",
  "links": [
    {
      "id": "string",
      "title": "string",
      "url": "string",
      "type": "Documentation",
      "description": "string",
      "isPinned": true,
      "redacted": true
    }
  ],
  "deployments": [
    {
      "id": "string",
      "name": "string",
      "environment": "Production",
      "provider": "Netlify",
      "url": "string",
      "branch": "main",
      "status": "live",
      "lastDeployedAt": "2026-12-18T08:00:00Z",
      "redacted": true
    }
  ],
  "noteCount": 2,
  "checklist": {
    "open": 1,
    "done": 2
  },
  "git": {
    "branch": "main",
    "isDirty": false,
    "ahead": 0,
    "behind": 0,
    "remote": "https://github.com/org/repo.git",
    "lastCommit": {
      "hash": "abc1234",
      "subject": "Initial commit",
      "author": "Developer",
      "date": "2026-12-18T10:00:00+05:30"
    },
    "redacted": false
  },
  "gitReason": null,
  "redacted": true
}
```

---

### 4. `get_project_notes`

Get notes and parsed Markdown checklist items (`- [ ]`, `- [x]`, `- [X]`) for a project, ordered pinned first then most recently updated.

Checklist item ID format: `"<zero-based line index>:<first 8 lowercase hex chars of SHA-256 of item text>"`.

**Input Schema**
```json
{
  "type": "object",
  "properties": {
    "id": {
      "type": "string",
      "description": "Project ID."
    },
    "include_done": {
      "type": "boolean",
      "description": "Include completed checklist items (default: true).",
      "default": true
    }
  },
  "required": ["id"],
  "additionalProperties": false
}
```

**Output**
```json
{
  "projectId": "string",
  "notes": [
    {
      "id": "string",
      "title": "string",
      "tags": ["string"],
      "isPinned": true,
      "color": "#8B5CF6",
      "updatedAt": "2026-12-18T12:00:00Z",
      "content": "string",
      "checklistItems": [
        {
          "id": "1:a1b2c3d4",
          "line": 1,
          "text": "Build DMG",
          "done": false
        }
      ],
      "truncated": true,
      "redacted": true
    }
  ],
  "truncated": true
}
```

---

## Write Tools (Phase 3 — Separate Opt-In Toggle, Default OFF)

Write tools require **both** `mcp_read_enabled = "true"` and `mcp_write_enabled = "true"`, and execute through the running DevDock app over a local same-user Unix domain socket (`~/Library/Application Support/DevDock/devdock-mcp.sock`, mode `0600`). **No delete tools exist.**

- Annotations: `readOnlyHint: false`, `destructiveHint: false`, `openWorldHint: false`.
- `idempotentHint: true` for `open_project` and `toggle_checklist_item`; `false` for `add_note`.

### 7. `open_project`

Open a DevDock project in its preferred IDE (or an optional IDE ID / case-insensitive name).

**Input Schema**
```json
{
  "type": "object",
  "properties": {
    "id": { "type": "string", "description": "Project ID." },
    "ide": { "type": "string", "description": "Optional IDE ID or case-insensitive name." }
  },
  "required": ["id"],
  "additionalProperties": false
}
```

**Output**: `{ "id", "name", "ide", "openCount", "lastOpenedAt" }`

### 8. `add_note`

Create a new note on a project (max title 200 chars, max body 20,000 chars, max 20 tags).

**Input Schema**
```json
{
  "type": "object",
  "properties": {
    "projectId": { "type": "string", "description": "Target project ID." },
    "title": { "type": "string", "description": "Note title (max 200 characters)." },
    "body": { "type": "string", "description": "Note body content (Markdown; max 20,000 characters)." },
    "tags": { "type": "array", "items": { "type": "string" }, "description": "Optional tags (max 20)." }
  },
  "required": ["projectId", "title", "body"],
  "additionalProperties": false
}
```

**Output**: `{ "id", "projectId", "title", "tags", "updatedAt" }`

### 9. `toggle_checklist_item`

Set a checklist item to an explicit `done` boolean using its stable `itemId` (`"<line>:<sha256_prefix8>"` from `get_project_notes`). Rejects stale edits if the line content changed.

**Input Schema**
```json
{
  "type": "object",
  "properties": {
    "noteId": { "type": "string", "description": "Note ID." },
    "itemId": { "type": "string", "description": "Checklist item ID ('<line>:<8 hex>')." },
    "done": { "type": "boolean", "description": "Desired completion state." }
  },
  "required": ["noteId", "itemId", "done"],
  "additionalProperties": false
}
```

**Output**: `{ "noteId", "itemId", "text", "done", "updatedAt", "redacted"? }`

---

## Write Tools (Phase 3 — Separate Opt-In Toggle, Default OFF)

Write tools require **both** `mcp_read_enabled = "true"` and `mcp_write_enabled = "true"`, and execute through the running DevDock app over a local same-user Unix domain socket (`~/Library/Application Support/DevDock/devdock-mcp.sock`, mode `0600`). **No delete tools exist.**

- Annotations: `readOnlyHint: false`, `destructiveHint: false`, `openWorldHint: false`.
- `idempotentHint: true` for `open_project` and `toggle_checklist_item`; `false` for `add_note`.

### 7. `open_project`

Open a DevDock project in its preferred IDE (or an optional IDE ID / case-insensitive name).

**Input Schema**
```json
{
  "type": "object",
  "properties": {
    "id": { "type": "string", "description": "Project ID." },
    "ide": { "type": "string", "description": "Optional IDE ID or case-insensitive name." }
  },
  "required": ["id"],
  "additionalProperties": false
}
```

**Output**: `{ "id", "name", "ide", "openCount", "lastOpenedAt" }`

### 8. `add_note`

Create a new note on a project (max title 200 chars, max body 20,000 chars, max 20 tags).

**Input Schema**
```json
{
  "type": "object",
  "properties": {
    "projectId": { "type": "string", "description": "Target project ID." },
    "title": { "type": "string", "description": "Note title (max 200 characters)." },
    "body": { "type": "string", "description": "Note body content (Markdown; max 20,000 characters)." },
    "tags": { "type": "array", "items": { "type": "string" }, "description": "Optional tags (max 20)." }
  },
  "required": ["projectId", "title", "body"],
  "additionalProperties": false
}
```

**Output**: `{ "id", "projectId", "title", "tags", "updatedAt" }`

### 9. `toggle_checklist_item`

Set a checklist item to an explicit `done` boolean using its stable `itemId` (`"<line>:<sha256_prefix8>"` from `get_project_notes`). Rejects stale edits if the line content changed.

**Input Schema**
```json
{
  "type": "object",
  "properties": {
    "noteId": { "type": "string", "description": "Note ID." },
    "itemId": { "type": "string", "description": "Checklist item ID ('<line>:<8 hex>')." },
    "done": { "type": "boolean", "description": "Desired completion state." }
  },
  "required": ["noteId", "itemId", "done"],
  "additionalProperties": false
}
```

**Output**: `{ "noteId", "itemId", "text", "done", "updatedAt", "redacted"? }`

---

### 5. `search`

Search across project names/descriptions/tags, note titles/content/tags, and link titles/URLs/descriptions using parameterized SQL `LIKE` with escaped wildcards (`%`, `_`, `\`).

**Input Schema**
```json
{
  "type": "object",
  "properties": {
    "query": {
      "type": "string",
      "description": "Search text."
    },
    "limit": {
      "type": "integer",
      "description": "Maximum total hits to return (default 50, max 200).",
      "minimum": 1,
      "maximum": 200,
      "default": 50
    }
  },
  "required": ["query"],
  "additionalProperties": false
}
```

**Output**
```json
{
  "query": "string",
  "hits": [
    {
      "type": "project",
      "projectId": "string",
      "projectName": "string",
      "snippet": "string",
      "redacted": true
    }
  ],
  "truncated": true
}
```

---

## Write Tools (Phase 3 — Separate Opt-In Toggle, Default OFF)

Write tools require **both** `mcp_read_enabled = "true"` and `mcp_write_enabled = "true"`, and execute through the running DevDock app over a local same-user Unix domain socket (`~/Library/Application Support/DevDock/devdock-mcp.sock`, mode `0600`). **No delete tools exist.**

- Annotations: `readOnlyHint: false`, `destructiveHint: false`, `openWorldHint: false`.
- `idempotentHint: true` for `open_project` and `toggle_checklist_item`; `false` for `add_note`.

### 7. `open_project`

Open a DevDock project in its preferred IDE (or an optional IDE ID / case-insensitive name).

**Input Schema**
```json
{
  "type": "object",
  "properties": {
    "id": { "type": "string", "description": "Project ID." },
    "ide": { "type": "string", "description": "Optional IDE ID or case-insensitive name." }
  },
  "required": ["id"],
  "additionalProperties": false
}
```

**Output**: `{ "id", "name", "ide", "openCount", "lastOpenedAt" }`

### 8. `add_note`

Create a new note on a project (max title 200 chars, max body 20,000 chars, max 20 tags).

**Input Schema**
```json
{
  "type": "object",
  "properties": {
    "projectId": { "type": "string", "description": "Target project ID." },
    "title": { "type": "string", "description": "Note title (max 200 characters)." },
    "body": { "type": "string", "description": "Note body content (Markdown; max 20,000 characters)." },
    "tags": { "type": "array", "items": { "type": "string" }, "description": "Optional tags (max 20)." }
  },
  "required": ["projectId", "title", "body"],
  "additionalProperties": false
}
```

**Output**: `{ "id", "projectId", "title", "tags", "updatedAt" }`

### 9. `toggle_checklist_item`

Set a checklist item to an explicit `done` boolean using its stable `itemId` (`"<line>:<sha256_prefix8>"` from `get_project_notes`). Rejects stale edits if the line content changed.

**Input Schema**
```json
{
  "type": "object",
  "properties": {
    "noteId": { "type": "string", "description": "Note ID." },
    "itemId": { "type": "string", "description": "Checklist item ID ('<line>:<8 hex>')." },
    "done": { "type": "boolean", "description": "Desired completion state." }
  },
  "required": ["noteId", "itemId", "done"],
  "additionalProperties": false
}
```

**Output**: `{ "noteId", "itemId", "text", "done", "updatedAt", "redacted"? }`
(`type` is one of `"project"`, `"note"`, or `"link"`.)

---

### 6. `get_recent_activity`

Return most-opened and recently-opened projects derived from `projects.open_count` and `projects.last_opened_at`.

**Input Schema**
```json
{
  "type": "object",
  "properties": {
    "limit": {
      "type": "integer",
      "description": "Maximum entries per list (default 50, max 200).",
      "minimum": 1,
      "maximum": 200,
      "default": 50
    }
  },
  "additionalProperties": false
}
```

**Output**
```json
{
  "mostOpened": [
    {
      "id": "string",
      "name": "string",
      "profile": { "id": "string", "name": "string" },
      "openCount": 42,
      "lastOpenedAt": "2026-12-18T10:00:00Z",
      "redacted": true
    }
  ],
  "recentlyOpened": [
    {
      "id": "string",
      "name": "string",
      "profile": { "id": "string", "name": "string" },
      "openCount": 7,
      "lastOpenedAt": "2026-12-19T01:00:00Z",
      "redacted": true
    }
  ],
  "truncated": true
}
```

---

## Write Tools (Phase 3 — Separate Opt-In Toggle, Default OFF)

Write tools require **both** `mcp_read_enabled = "true"` and `mcp_write_enabled = "true"`, and execute through the running DevDock app over a local same-user Unix domain socket (`~/Library/Application Support/DevDock/devdock-mcp.sock`, mode `0600`). **No delete tools exist.**

- Annotations: `readOnlyHint: false`, `destructiveHint: false`, `openWorldHint: false`.
- `idempotentHint: true` for `open_project` and `toggle_checklist_item`; `false` for `add_note`.

### 7. `open_project`

Open a DevDock project in its preferred IDE (or an optional IDE ID / case-insensitive name).

**Input Schema**
```json
{
  "type": "object",
  "properties": {
    "id": { "type": "string", "description": "Project ID." },
    "ide": { "type": "string", "description": "Optional IDE ID or case-insensitive name." }
  },
  "required": ["id"],
  "additionalProperties": false
}
```

**Output**: `{ "id", "name", "ide", "openCount", "lastOpenedAt" }`

### 8. `add_note`

Create a new note on a project (max title 200 chars, max body 20,000 chars, max 20 tags).

**Input Schema**
```json
{
  "type": "object",
  "properties": {
    "projectId": { "type": "string", "description": "Target project ID." },
    "title": { "type": "string", "description": "Note title (max 200 characters)." },
    "body": { "type": "string", "description": "Note body content (Markdown; max 20,000 characters)." },
    "tags": { "type": "array", "items": { "type": "string" }, "description": "Optional tags (max 20)." }
  },
  "required": ["projectId", "title", "body"],
  "additionalProperties": false
}
```

**Output**: `{ "id", "projectId", "title", "tags", "updatedAt" }`

### 9. `toggle_checklist_item`

Set a checklist item to an explicit `done` boolean using its stable `itemId` (`"<line>:<sha256_prefix8>"` from `get_project_notes`). Rejects stale edits if the line content changed.

**Input Schema**
```json
{
  "type": "object",
  "properties": {
    "noteId": { "type": "string", "description": "Note ID." },
    "itemId": { "type": "string", "description": "Checklist item ID ('<line>:<8 hex>')." },
    "done": { "type": "boolean", "description": "Desired completion state." }
  },
  "required": ["noteId", "itemId", "done"],
  "additionalProperties": false
}
```

**Output**: `{ "noteId", "itemId", "text", "done", "updatedAt", "redacted"? }`
