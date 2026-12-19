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

## Setup (macOS App UI)

1. Move **DevDock.app** into `/Applications` (or `~/Applications`) and open it. Do **not** run it directly from a DMG (`/Volumes/`) or an `AppTranslocation` path — DevDock detects unstable locations, skips creating the helper symlink, and disables Connect buttons until moved.
2. On launch, DevDock creates/updates a stable symlink at:
   ```text
   ~/Library/Application Support/DevDock/bin/devdock-mcp
   ```
   pointing to the bundled `Contents/Helpers/devdock-mcp` (directory permissions `0700`).
3. Open **Settings > AI Apps (MCP)**:
   - Review the status rows (*Helper found and executable*, *App location*, *Database schema*) and click **Run self-check**.
   - Toggle **Allow AI apps to read DevDock data** ON and confirm in the plain-language disclosure sheet. Access is **off by default** and turning it off takes effect on the next request.
   - Use **Copy** (stable helper path), **Copy config** (generic `mcpServers` JSON), or the per-app **Connect / Disconnect** buttons (each shows a before/after preview and saves a timestamped `.bak.<timestamp>` backup first).
   - Inspect or clear local tool-call history under **Recent AI activity** (`~/Library/Application Support/DevDock/mcp-activity.log`, permissions `0600`; stores only timestamp, client, tool name, outcome, and result count — never note contents, queries, or paths).

### Verified Client Config Paths (checked 2026-12-19)

| Client | Action | Config Path (macOS) | Root Key | Entry Shape | Official Docs |
|---|---|---|---|---|---|
| **Claude Desktop** | Connect / Disconnect | `~/Library/Application Support/Claude/claude_desktop_config.json` | `mcpServers` | `{"command": "<stable path>"}` | https://modelcontextprotocol.io/quickstart/user |
| **Cursor** | Connect / Disconnect | `~/.cursor/mcp.json` | `mcpServers` | `{"command": "<stable path>"}` | https://docs.cursor.com/context/model-context-protocol |
| **VS Code** | Connect / Disconnect | `~/Library/Application Support/Code/User/mcp.json` | `servers` | `{"type": "stdio", "command": "<stable path>"}` | https://code.visualstudio.com/docs/copilot/chat/mcp-servers |
| **LM Studio** | Connect / Disconnect | `~/.lmstudio/mcp.json` | `mcpServers` | `{"command": "<stable path>"}` | https://lmstudio.ai/docs/app/mcp |
| **Claude Code** | Copy command only | *(CLI-managed; DevDock never edits its files)* | — | `claude mcp add --transport stdio --scope user devdock -- "<stable path>"` | https://docs.anthropic.com/en/docs/claude-code/mcp |

### Manual CLI Toggle & Offline Proof

You can also inspect or toggle `mcp_read_enabled` directly with `sqlite3`:

```bash
~/Library/Application\ Support/DevDock/bin/devdock-mcp --version
~/Library/Application\ Support/DevDock/bin/devdock-mcp --check

sqlite3 "$HOME/Library/Application Support/DevDock/devdock.sqlite" \
  "INSERT OR REPLACE INTO settings (key, value) VALUES ('mcp_read_enabled', 'true');"

# Disable again:
sqlite3 "$HOME/Library/Application Support/DevDock/devdock.sqlite" \
  "INSERT OR REPLACE INTO settings (key, value) VALUES ('mcp_read_enabled', 'false');"
```

To run the best-effort offline sandbox check (note: `sandbox-exec` is deprecated by Apple, so this check skips cleanly if unavailable):

```bash
./scripts/verify-mcp-offline.sh dist/DevDock.app/Contents/Helpers/devdock-mcp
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

## Testing

In **debug builds only** (`#if DEBUG`), `DevDockPaths` honors the `DEVDOCK_DATA_DIR` environment variable when set to an absolute path, redirecting `devdock.sqlite`, `mcp-activity.log`, and the `bin/` symlink directory for isolated local testing (and printing `DEBUG: using DEVDOCK_DATA_DIR override` once to `stderr`). Relative or empty values are ignored.

**Why it does not exist in release builds**: The `DEVDOCK_DATA_DIR` code path is compiled out under `#if DEBUG` so production binaries cannot be redirected via environment variables and always use `~/Library/Application Support/DevDock`. Both `ci.yml` and `release.yml` verify that `strings` finds zero occurrences of `DEVDOCK_DATA_DIR` in the release `devdock-mcp` and `DevDock` binaries.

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
