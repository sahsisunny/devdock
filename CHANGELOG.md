# Changelog

All notable changes to DevDock are documented in this file.

## [Unreleased]

### Added (macOS — Phase 3 Opt-In Write Tools)
- Added separate **"Allow AI apps to make changes"** toggle (`mcp_write_enabled`, default OFF) with confirmation sheet in **Settings > AI Apps (MCP)**.
- Added `MCPWriteIPC` (in `DevDockReadKit`) and `MCPWriteSocketServer` (in `DevDockCore`) using an owner-only (`0600`) local Unix domain socket at `~/Library/Application Support/DevDock/devdock-mcp.sock` with `getpeereid` same-user verification so the running DevDock app remains the single writer to SQLite.
- Added 3 non-read-only, non-destructive write tools (never exposes delete tools): `open_project`, `add_note`, and `toggle_checklist_item` (stale-edit protected via `<line>:<sha256_prefix8>`).
- Updated `scripts/verify-mcp-stdio.sh` to validate all 9 tools (6 read-only, 3 write, 0 delete) and updated `docs/mcp-tools.md` and `web/src/app/privacy/page.tsx`.

### Added (macOS — Phase 2 AI Apps / MCP Settings & Connect UI)
- Committed `Package.resolved` for reproducible SwiftPM builds and added FIPS 180-4 multi-block SHA-256 test vectors.
- Added `MCPActivityLog` in `DevDockReadKit` (`~/Library/Application Support/DevDock/mcp-activity.log`, JSON Lines, mode `0600`, `O_APPEND` single-write, rotation at 512 KB keeping newest ~500 lines, tolerant reader). `devdock-mcp` logs every `tools/call` best-effort with timestamp, client name/version, tool, outcome (`ok`/`disabled`/`error`), and optional `resultCount` — never arguments, queries, note contents, paths, or stored error text.
- Added `MCPHelperManager` in `DevDockCore` to maintain the stable space-free helper symlink at `~/.devdock/bin/devdock-mcp` (`0700` dir, atomic replace only when changed), refuse unstable locations (`AppTranslocation`, `/Volumes/`), and run `devdock-mcp --check` with a 5-second timeout.
- Added `MCPConfigMerger` in `DevDockCore` with explicit verified client schemas for Claude Desktop, Cursor, VS Code (`servers` root key with `type: "stdio"`), and LM Studio, plus copy-only `claude mcp add` command for Claude Code. Merges only the `devdock` entry, creates a timestamped backup first, writes atomically (`0600`), refuses invalid JSON, and supports Disconnect.
- Added **Settings > AI Apps (MCP)** in `AppSettingsView` with opt-in confirmation sheet (default off), status rows & self-check, stable path / config copy buttons, per-app Connect/Disconnect preview sheets, and Recent AI activity log viewer with Clear confirmation.
- Added `scripts/verify-mcp-offline.sh` (best-effort `sandbox-exec` network-deny check) to `ci.yml` and `release.yml`.
- Updated `web/src/app/privacy/page.tsx`, landing page FAQ, `README.md`, and `docs/MCP.md` with honest MCP data-flow disclosures and verified client config paths.

### Added (macOS — Phase 1 MCP Server)
- Split `DevDockReadKit` SwiftPM library target (depends only on `Foundation` and system `sqlite3`, no `AppKit`/`Security`):
  - `NoteChecklistParser` moved from `DevDockApp` with characterization tests and stable checklist item IDs (`<line>:<sha256_prefix8>`).
  - `ReadOnlyDatabaseReader` opening `devdock.sqlite` read-only with `PRAGMA busy_timeout = 5000`, `PRAGMA query_only = ON`, schema guard, strict table allowlist, UTC ISO-8601 dates, escaped `LIKE` search, and per-call `mcp_read_enabled` consent gate (default off).
  - `Redactor` stripping/redacting common secret token formats and URL credentials.
  - `SafeGitInspector` running read-only, non-network local `git` commands with `--no-optional-locks`, `core.fsmonitor=false`, `GIT_TERMINAL_PROMPT=0`, timeouts, output cap, and credential stripping.
- Added `devdock-mcp` executable target (`DevDockMCP`) using `modelcontextprotocol/swift-sdk` `0.12.1` over `StdioTransport`, exposing 6 read-only tools: `list_profiles`, `list_projects`, `get_project`, `get_project_notes`, `search`, and `get_recent_activity`, plus `--version`, `--help`, and `--check` CLI modes.
- Added `PRAGMA busy_timeout = 5000` to `DatabaseManager` on open.
- Embedded `devdock-mcp` inside `DevDock.app/Contents/Helpers/devdock-mcp` with inside-out signing in `scripts/build-app.sh` and verification checks in `.github/workflows/release.yml`.
- Added `docs/MCP.md` and `docs/mcp-tools.md` documenting setup, privacy model, troubleshooting, and the cross-platform tool contract.

## [1.1.3] - 2026-12-19
- Previous release (see git history and GitHub Releases for earlier versions).
