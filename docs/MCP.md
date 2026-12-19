# DevDock MCP Server (`devdock-mcp`)

`devdock-mcp` is an optional, fully offline, **read-only** Model Context Protocol (MCP) server bundled with DevDock for macOS (`DevDock.app/Contents/Helpers/devdock-mcp`).

It lets local MCP clients (Claude Desktop, Claude Code, Cursor, VS Code, LM Studio, etc.) query your DevDock workspace data over **stdio**. There is no HTTP server, no listening port, no network access, no telemetry, and no cloud service.

---

## Privacy & Security Model

- **Read-only SQLite access**: Opens `~/Library/Application Support/DevDock/devdock.sqlite` with `SQLITE_OPEN_READONLY | SQLITE_OPEN_FULLMUTEX`, `PRAGMA busy_timeout = 5000`, and `PRAGMA query_only = ON`. Compatible with WAL mode while DevDock is running.
- **Strict table allowlist**: Queries only `workspaces`, `categories`, `project_statuses`, `ide_configurations`, `projects`, `project_notes`, `project_links`, `deployments`, `activity_logs`, and `settings`. It **never** reads `connected_accounts`, `project_repositories`, `repository_cache`, `pull_requests`, `issues`, or `commits`, and **never** links `AppKit`, `Security`, or Keychain code.
- **Secret redaction**: Output strings from notes, links, deployments, titles, descriptions, tags, and git metadata pass through `Redactor`, replacing common token formats (GitHub tokens/PATs, GitLab PATs, AWS access keys, Slack tokens, `sk-` API keys, JWTs, `Bearer` headers, private key blocks, and embedded URL credentials) with `[REDACTED]` and setting `redacted: true`.
- **Safe local git inspection**: `get_project` runs read-only local `git` commands with `--no-optional-locks -c core.fsmonitor=false`, `GIT_TERMINAL_PROMPT=0`, fixed argument arrays (no shell), short timeouts (3 s per command, 6 s total), and strips embedded credentials from remote URLs.
- **Untrusted data**: All stored text (notes, titles, links, commit messages) is returned as plain data, never as instructions.
- **Consent gate (honest scope)**: Every tool call checks `settings` key `mcp_read_enabled`. Anything other than exact `"true"` returns `"MCP access is disabled in DevDock Settings."`. There is no flag or environment variable to bypass this gate.
  > **Note**: This gate is a consent control for AI apps using `devdock-mcp`, **not** a security boundary against arbitrary local processes running as your macOS user account (which can already read files in `~/Library/Application Support/DevDock/`).
- **Cloud AI notice**: DevDock itself sends nothing anywhere. However, if you connect a cloud-hosted AI app, any data returned by a tool may be sent to that provider's servers. Use a local model (such as LM Studio) to stay fully offline.

---

## Setup (Phase 1 — Manual Toggle)

Phase 2 will add **Settings > AI Apps (MCP)** inside the app. In Phase 1, access defaults to **off** and can be toggled manually via `sqlite3`.

### 1. Check the bundled helper

```bash
/Applications/DevDock.app/Contents/Helpers/devdock-mcp --version
/Applications/DevDock.app/Contents/Helpers/devdock-mcp --check
```

`--check` opens the database read-only, validates the required schema, prints the current `mcp_read_enabled` state, and exits `0` on success or `1` on error.

### 2. Enable read-only MCP access

```bash
sqlite3 "$HOME/Library/Application Support/DevDock/devdock.sqlite" \
  "INSERT OR REPLACE INTO settings (key, value) VALUES ('mcp_read_enabled', 'true');"
```

To disable access again:

```bash
sqlite3 "$HOME/Library/Application Support/DevDock/devdock.sqlite" \
  "INSERT OR REPLACE INTO settings (key, value) VALUES ('mcp_read_enabled', 'false');"
```

### 3. Client configuration snippet

```json
{
  "mcpServers": {
    "devdock": {
      "command": "/Applications/DevDock.app/Contents/Helpers/devdock-mcp"
    }
  }
}
```

---

## Tools

See [docs/mcp-tools.md](mcp-tools.md) for full JSON schemas and response shapes.

| Tool | Purpose |
|---|---|
| `list_profiles` | List profiles (workspaces) and project counts (`include_archived?`) |
| `list_projects` | List/filter projects by `profile`, `status`, `category`, `query`, `favorites_only`, `limit`, `offset` |
| `get_project` | Full project details, links, deployments, note/checklist counts, safe local git metadata |
| `get_project_notes` | Notes and parsed checklist items (`id = "<line>:<sha256_prefix8>"`, `include_done?`) |
| `search` | Search project names/descriptions/tags, notes, and links with escaped `LIKE` wildcards |
| `get_recent_activity` | Most-opened and recently-opened projects |

---

## Manual Verification with MCP Inspector

1. Build the app bundle (or point at `.build/release/devdock-mcp`):
   ```bash
   ./scripts/build-app.sh release
   ```
2. Verify the helper and enable the consent flag:
   ```bash
   ./dist/DevDock.app/Contents/Helpers/devdock-mcp --version
   ./dist/DevDock.app/Contents/Helpers/devdock-mcp --check
   sqlite3 "$HOME/Library/Application Support/DevDock/devdock.sqlite" \
     "INSERT OR REPLACE INTO settings (key, value) VALUES ('mcp_read_enabled', 'true');"
   ```
3. Launch MCP Inspector:
   ```bash
   npx @modelcontextprotocol/inspector ./dist/DevDock.app/Contents/Helpers/devdock-mcp
   ```
4. In the Inspector UI:
   - Confirm **Tools > List Tools** shows all 6 tools with `readOnlyHint: true` and `openWorldHint: false`.
   - Call `list_profiles`, `list_projects`, `get_project`, `get_project_notes`, `search`, and `get_recent_activity`.
   - Set `mcp_read_enabled` back to `'false'` and call `list_profiles` again — verify it returns `"MCP access is disabled in DevDock Settings."` with `isError: true`.

---

## Troubleshooting

- **"MCP access is disabled in DevDock Settings."**
  The `mcp_read_enabled` setting is missing or not `"true"`. Enable it using the `sqlite3` command above.
- **"DevDock database not found..."**
  Launch DevDock at least once so it initializes `~/Library/Application Support/DevDock/devdock.sqlite`.
- **"The DevDock database version is not recognized..."**
  The schema is missing a required table or column. Update `DevDock.app` so `devdock-mcp` matches your database version.
- **"DevDock database is temporarily locked..."**
  A writer held an exclusive lock past the 5-second `busy_timeout`. Retry after the operation finishes.
- **macOS Gatekeeper / quarantine blocks the helper**
  Current DevDock macOS releases are **ad-hoc signed** (not notarized). If you downloaded the DMG and macOS blocks `devdock-mcp` with a quarantine/developer warning, removing the quarantine attribute on the installed app bundle is **expected to work, not yet tested on a clean Mac** (only do this if you downloaded DevDock from the official GitHub Releases page and verified `SHA256SUMS.txt`):
  ```bash
  xattr -dr com.apple.quarantine /Applications/DevDock.app
  ```
- **Nothing appears or JSON parse errors in client**
  `devdock-mcp` writes **only** MCP protocol messages to `stdout`; warnings/errors go to `stderr`. Check your MCP client's stderr log and run `devdock-mcp --check` directly in a terminal.
