# DevDock

[![CI](https://github.com/sahsisunny/devdock/actions/workflows/ci.yml/badge.svg)](https://github.com/sahsisunny/devdock/actions/workflows/ci.yml)
[![Release](https://github.com/sahsisunny/devdock/actions/workflows/release.yml/badge.svg)](https://github.com/sahsisunny/devdock/actions/workflows/release.yml)

A native macOS Developer Workspace & Project Command Center built with **Swift 6**, **SwiftUI**, **SQLite**, and **Apple Intelligence**. DevDock organizes all your local projects, `.code-workspace` files, GitHub accounts, and preferred IDEs into clean Profiles — without ever touching or deleting your local code.

![DevDock Workspace](docs/screenshots/devdock-overview.png)

> **[Watch AI-Narrated Demo (MP4)](docs/demo/devdock-demo.mp4)** · **[Download Latest DMG (v1.0.0)](https://github.com/sahsisunny/devdock/releases/tag/v1.0.0)** · **[All Releases](https://github.com/sahsisunny/devdock/releases)**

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

## Installing DevDock

Download the latest macOS installer from [Releases](https://github.com/sahsisunny/devdock/releases):

1. Open the `.dmg` and drag **DevDock.app** into **Applications** (open it from **Applications**, not from inside the DMG).
2. Open **DevDock**. macOS says it can't verify the app — click **Done** (not **Move to Bin**).
3. Go to **System Settings → Privacy & Security**, scroll to **Security**, and click **Open Anyway**.
4. Confirm with Touch ID or your password, then click **Open**. This is a one-time step.

> **Note:** **Open Anyway** only appears for about an hour after a blocked launch attempt. If it's gone, try opening **DevDock** again and then check **System Settings → Privacy & Security**.
>
> **Advanced / alternative:** After moving **DevDock.app** to **Applications**, you can clear the quarantine attribute in Terminal: `xattr -dr com.apple.quarantine /Applications/DevDock.app`

### Why this warning?
DevDock is open source and not notarized because notarization requires a paid Apple Developer membership ($99/yr). macOS Gatekeeper stays fully enabled.

### Verify your download
Download `SHA256SUMS.txt` alongside the `.dmg` or `.zip` and run:

```bash
shasum -a 256 -c SHA256SUMS.txt
gh attestation verify DevDock-<VERSION>.dmg --repo sahsisunny/devdock
```

## Install with Homebrew (no first-launch warning, builds from source, needs Xcode or Command Line Tools)

Because Homebrew builds DevDock from source on your Mac, the resulting app is not quarantined and launches without the Gatekeeper warning:

```bash
brew tap sahsisunny/devdock
brew install devdock
ln -sf "$(brew --prefix devdock)/DevDock.app" /Applications/DevDock.app
```

## Build from Source

Requires **macOS 14+** (macOS 26+ recommended for on-device Apple Intelligence) and **Swift 6** / **Xcode 16+**.

```bash
swift build && swift test
```

To build the `.app` bundle and package the styled Retina `.dmg` installer locally:

```bash
./scripts/build-app.sh release 1.0.0 1
./scripts/package-dmg.sh 1.0.0
```

## CI / Release Pipelines

- **[`.github/workflows/ci.yml`](.github/workflows/ci.yml)**: Runs `swift test` on every push and pull request to `main`.
- **[`.github/workflows/release.yml`](.github/workflows/release.yml)**: Automatically runs tests, builds the release `DevDock.app`, packages `DevDock-<version>.dmg` + `DevDock-<version>-macOS.zip` + `SHA256SUMS.txt`, generates release notes from git history, and publishes a GitHub Release whenever `VERSION` is updated on `main`, a `v*` tag is pushed, or the workflow is triggered manually.

## Developer

Built by **Sunny Sahsi** · [sunnysahsi.com](https://sunnysahsi.com) · [@sahsisunny](https://github.com/sahsisunny)
