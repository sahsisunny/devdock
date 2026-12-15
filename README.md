# DevDock

[![CI](https://github.com/sahsisunny/devdock/actions/workflows/ci.yml/badge.svg)](https://github.com/sahsisunny/devdock/actions/workflows/ci.yml)
[![Release](https://github.com/sahsisunny/devdock/actions/workflows/release.yml/badge.svg)](https://github.com/sahsisunny/devdock/actions/workflows/release.yml)

A native macOS Developer Workspace & Project Command Center built with **Swift 6**, **SwiftUI**, **SQLite**, and **Apple Intelligence**. DevDock organizes all your local projects, `.code-workspace` files, GitHub accounts, and preferred IDEs into clean Profiles — without ever touching or deleting your local code.

![DevDock Workspace](docs/screenshots/devdock-overview.png)

> **[Watch AI-Narrated Demo (MP4)](docs/demo/devdock-demo.mp4)** · **[Download Latest DMG (v1.0.2)](https://github.com/sahsisunny/devdock/releases/tag/v1.0.2)** · **[All Releases](https://github.com/sahsisunny/devdock/releases)**

## Demo Video

https://github.com/sahsisunny/devdock/raw/main/docs/demo/devdock-demo.mp4

## Features

- **Profiles & `.code-workspace` Support**: Organize work into Profiles (*Personal*, *Office*, *Freelance*, etc.), attach Antigravity, Cursor, or VS Code `.code-workspace` files inside any Profile with custom icons and categories, view folder counts, and launch them in one click.
- **Project Command Center**: Per-project workspace with configurable visible tabs (*Overview*, *Repositories*, *Pull Requests*, *Issues*, *Commits*, *Deployments*, *Links & Resources*, *Settings*), read-only config details with on-demand editing, and icon-only quick actions (*Finder*, *Terminal*, *GitHub*, *Open Project*).
- **On-Device Apple Intelligence**: Suggests project descriptions, categories, tags, and domain icons locally using Apple Foundation Models (preserving your project name, with automatic heuristic fallback), plus one-click AI project briefs.
- **Multi-Account Local Git & GitHub**: Detects multiple local GitHub accounts (e.g. personal & work), lets you assign a default GitHub account per Profile or per project, and switches the active `gh` account automatically when opening a project.
- **Smart IDE Launcher & App Shortcuts**: Auto-detects installed IDEs (*Antigravity*, *Cursor*, *VS Code*, *Xcode*, *Android Studio*, or custom editors) and creates portable `.app` shortcuts you can place on your Desktop or Dock.
- **Native macOS DMG & SwiftUI Installer**: Ships as a styled Retina DMG (`dmgbuild`) plus a built-in SwiftUI Installer UI with environment readiness checks and one-click installation to `/Applications`.
- **Local Folder Organization & Backups**: Optionally organize all projects in a Profile into one unified directory, manage custom Categories and Lifecycle Statuses (with one-click preset packs), and create/restore full SQLite database backups.

## Download

Download the latest macOS installer (built on **macOS 26** with Apple Intelligence `FoundationModels` enabled) from [Releases (v1.0.2)](https://github.com/sahsisunny/devdock/releases/tag/v1.0.2):

| Platform | File | Notes |
| --- | --- | --- |
| **macOS 14+** (Apple Silicon & Universal) | [`DevDock-1.0.2.dmg`](https://github.com/sahsisunny/devdock/releases/download/v1.0.2/DevDock-1.0.2.dmg) | Native SwiftUI app. Drag **DevDock.app** to **Applications**. |
| **macOS 14+** (Portable Archive) | [`DevDock-1.0.2-macOS.zip`](https://github.com/sahsisunny/devdock/releases/download/v1.0.2/DevDock-1.0.2-macOS.zip) | Unzip and move **DevDock.app** to **Applications**. |

> **macOS Gatekeeper Note**: Because community builds are ad-hoc signed rather than Apple-notarized, if macOS Gatekeeper prompts on first launch, right-click **DevDock.app → Open**, open **System Settings → Privacy & Security → Open Anyway**, or run:
> ```bash
> xattr -cr /Applications/DevDock.app
> ```

## Build from Source

Requires **macOS 14+** (macOS 26+ recommended for on-device Apple Intelligence) and **Swift 6** / **Xcode 16+**.

```bash
swift build && swift test
```

To build the `.app` bundle and package the styled Retina `.dmg` installer locally:

```bash
./scripts/build-app.sh release 1.0.2 1
./scripts/package-dmg.sh 1.0.2
```

## CI / Release Pipelines

- **[`.github/workflows/ci.yml`](.github/workflows/ci.yml)**: Runs `swift test` on every push and pull request to `main`.
- **[`.github/workflows/release.yml`](.github/workflows/release.yml)**: Automatically runs tests, builds the release `DevDock.app`, packages `DevDock-<version>.dmg` + `DevDock-<version>-macOS.zip` + `SHA256SUMS.txt`, generates release notes from git history, and publishes a GitHub Release whenever `VERSION` is updated on `main`, a `v*` tag is pushed, or the workflow is triggered manually.

## Developer

Built by **Sunny Sahsi** · [sunnysahsi.com](https://sunnysahsi.com) · [@sahsisunny](https://github.com/sahsisunny)
