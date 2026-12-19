# Changelog

All notable changes to DevDock are documented in this file.

## [Unreleased]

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
