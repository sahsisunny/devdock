# Changelog

All notable changes to DevDock are documented in this file.

## [Unreleased]

## [1.1.4] - 2026-12-20

### Added
- **Menu Bar Status Widget Icons (macOS)**: Replaced the generic play and `</>` buttons with the project's actual IDE icon (`IDEIconView`), an adaptive GitHub Octocat mark (`GitHubMarkView`, falling back to a link icon for non-GitHub hosts), and a Web globe icon, with full accessibility labels and disabled state when no directory is configured.
- **Landing Page SEO & OG Image (`web/`)**: Added a dedicated `1200×630` Open Graph banner (`og-image.png`), expanded JSON-LD structured data (`WebSite` + `SoftwareApplication` `featureList` + `FAQPage`), ISR caching (`revalidate = 300`) to avoid GitHub API rate limiting, macOS 15+ Gatekeeper instructions, and OS-aware header download CTA.
- **Repository Polish & Open-Source Alignment**: Added root `LICENSE` (MIT), `CONTRIBUTING.md`, `SECURITY.md`, issue/PR templates, and `CHANGELOG.md`; removed obsolete Tauri/Rust `DevDock_PRD.md`.

### Fixed
- **Release Notes SHA-256 Lookup**: Updated `scripts/generate-release-notes.sh` to match `DevDock-<ver>.dmg` and `DevDock-<ver>-macOS.zip` by filename instead of line number, and added `--ignore-missing` to `shasum -c`.
- **Release Workflow Concurrency**: Prevented duplicate concurrent release runs when pushing `VERSION` and tags together; expanded `ci.yml` to typecheck and build Electron and Web alongside `swift test`.
- **macOS Binary Hygiene**: Wrapped `#filePath` resource fallbacks in `#if DEBUG`, added `NSHumanReadableCopyright`, `LSApplicationCategoryType`, and `CFBundleDisplayName` to `Resources/Info.plist`, reused `GitHubMarkView` in About, and updated stale fallback version strings.
- **Electron Security & Parity**: Added `http:`/`https:` allowlist to `shell.openExternal`, `setWindowOpenHandler` / `will-navigate` guards, `sandbox: true`, Content-Security-Policy, single-instance lock, safe Windows `spawn` without `shell: true`, proper Linux terminal flags, fail-closed SHA-256 update verification, `.pacman` x64 arch guard, path-boundary checks in folder organization, and renamed the misleading cache-clear action to **Disconnect All GitHub Accounts**.

## [1.1.3] - 2026-12-19
- Synced System Tray and Menu Bar section deduplication (Selected Projects, Most Opened, Favorites, Recently Opened).
- Persisted Group by Category and card layout mode (*Default*, *Compact*, *List*) across macOS and Electron.
- Adopted macOS 26 Liquid Glass styling and refined design system metrics.
- Moved Privacy Policy and Terms & Licenses to external links inside About.

## [1.1.2] - 2026-12-17
- Formatted in-app updater "What's New" notes cleanly and fixed macOS relaunch behavior.
- Synced landing page release details and download routes.

## [1.1.1] - 2026-12-17
- Aligned Swift and Electron apps with dedicated Landing Page URL quick actions and dead-code cleanup.
- Redesigned landing page for v1.1.0+ feature set.

## [1.1.0] - 2026-12-17
- Synced macOS, Electron (Windows & Linux), Web, and docs for v1.1.0.

## [1.0.0] - 2026-12-16
- Initial cross-platform release with native Swift 6 macOS app, Electron Windows & Linux builds, and automated GitHub Actions release pipeline.
