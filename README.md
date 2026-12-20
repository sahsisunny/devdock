<div align="center">

<img src="Resources/AppIcon-1024.png" alt="DevDock Icon" width="96" height="96" />

# DevDock

**Your Local-First Developer Workspace & Project Command Center**
for **macOS**, **Windows**, and **Linux**.

[![CI](https://github.com/sahsisunny/devdock/actions/workflows/ci.yml/badge.svg)](https://github.com/sahsisunny/devdock/actions/workflows/ci.yml)
[![Release](https://github.com/sahsisunny/devdock/actions/workflows/release.yml/badge.svg)](https://github.com/sahsisunny/devdock/actions/workflows/release.yml)
[![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg)](LICENSE)
[![Latest Release](https://img.shields.io/github/v/release/sahsisunny/devdock?label=release)](https://github.com/sahsisunny/devdock/releases/latest)
[![Website](https://img.shields.io/badge/website-devdock.sunnysahsi.com-0ea5e9)](https://devdock.sunnysahsi.com)

**[Download v1.1.4](https://github.com/sahsisunny/devdock/releases/tag/v1.1.4)** · **[Website](https://devdock.sunnysahsi.com)** · **[Watch Demo](docs/demo/devdock-demo.mp4)** · **[Changelog](CHANGELOG.md)** · **[Report a Bug](https://github.com/sahsisunny/devdock/issues)**

</div>

---

DevDock organizes all your local repositories, `.code-workspace` files, multi-account GitHub connections, notes, deployments, and preferred IDEs into clean **Profiles** — without ever moving or deleting your source code.

- **macOS (Apple Silicon, macOS 14+)**: Native **Swift 6 & SwiftUI** app with SQLite, macOS Keychain integration, Menu Bar Status Widget, macOS 26 Liquid Glass support, standalone `.app` shortcuts, and on-device Apple Intelligence.
- **Windows & Linux (x64 & ARM64)**: Cross-platform **Electron** desktop app with matching Profiles, Categories, Statuses, 5-tab Project Command Center, Interactive Notes, GitHub Actions & smart deployment suggestions, System Tray Quick Launcher, and smart IDE launcher.

![DevDock Workspace](docs/screenshots/devdock-overview.png)

## Demo Video

https://github.com/sahsisunny/devdock/raw/main/docs/demo/devdock-demo.mp4

## Why DevDock?

- **100% Local-First & Zero Telemetry** — No accounts, no cloud sync lock-in, no tracking SDKs.
- **Non-Destructive by Design** — Removing a project or profile from DevDock only removes its index entry. Your code on disk is never deleted.
- **Built for Multi-Context Developers** — Switch cleanly between *Personal*, *Office*, *Freelance*, and *Learning* with per-profile GitHub accounts and unified folder roots.

## Features

- **Profiles & `.code-workspace` Support**: Organize work into Profiles (*Personal*, *Office*, *Freelance*, *Learning*, or custom), import Antigravity, Cursor, or VS Code `.code-workspace` files with custom icons and categories, view folder counts, and launch workspaces in one click.
- **5-Tab Project Command Center**: Focused workspace (*Overview*, *Notes*, *Deployments*, *Links & Resources*, *Settings*) with activity & open-count tracking, **Group by Category**, persistent card layout modes (*Default*, *Compact*, *List*), and quick actions (*IDE*, *Repository*, *Landing Page*, *Folder*, *Terminal*).
- **Interactive Multi-Note Workspace**: Create multiple color-coded notes per project with templates (*Checklist*, *Decision*, *Setup / Env* on macOS; *Checklist*, *Setup*, *Architecture*, *Credentials/URLs* on Electron), tag filtering, search, pinning, clipboard copy, and interactive `- [ ]` checklists.
- **Smart Deployments & GitHub Actions**: View live GitHub Actions workflow runs alongside project-aware suggestions for Deployed URLs, Google Play Store, Apple App Store, TestFlight, Netlify, Vercel, Fly.io, Render, Railway, and GitHub Releases, plus a dedicated Landing Page URL per project.
- **Menu Bar & System Tray Quick Launcher**:
  - **macOS**: Interactive top-right Menu Bar Status Widget with deduplicated sections (*Selected Projects*, *Most Opened*, *Favorites*, *Recently Opened*, *Pinned Notes*), profile filters, and three direct icon actions per project: **actual IDE icon**, **GitHub/repo icon**, and **Web landing page icon**.
  - **Windows & Linux**: Matching OS System Tray quick launcher with IDE, Repository, Landing Page, and Pinned Notes actions.
- **On-Device Apple Intelligence (macOS)**: Suggests project descriptions, categories, tags, and domain icons locally using Apple Foundation Models (with automatic heuristic fallback), plus one-click AI project briefs — zero code sent to external AI servers.
- **Multi-Account Local Git & GitHub**: Connects multiple GitHub accounts via `gh` CLI (or PAT stored in macOS Keychain on macOS), assigns default GitHub accounts per Profile or project, and inspects local Git branches, remotes, and uncommitted changes.
- **Smart Cross-Platform IDE Launcher**: Auto-detects installed editors (*Antigravity IDE*, *Cursor*, *VS Code*, *Zed*, *WebStorm*, *IntelliJ IDEA*, *Android Studio*, *Xcode* on macOS, or custom editors) and launches projects or `.code-workspace` manifests directly. On macOS, also creates standalone `.app` desktop shortcuts.
- **Local Folder Organization & Portable Backups**: Optionally organize all projects in a Profile under one root directory, customize Categories and Lifecycle Statuses (with one-click preset packs), and export or restore full local backups anytime.

## Download & Install (v1.1.4)

Grab the package for your operating system from the **[DevDock v1.1.4 Release](https://github.com/sahsisunny/devdock/releases/tag/v1.1.4)**:

| Platform | Packages (`v1.1.4`) |
| --- | --- |
| **macOS** (Apple Silicon, macOS 14+) | [`DevDock-1.1.4.dmg`](https://github.com/sahsisunny/devdock/releases/download/v1.1.4/DevDock-1.1.4.dmg) · [`DevDock-1.1.4-macOS.zip`](https://github.com/sahsisunny/devdock/releases/download/v1.1.4/DevDock-1.1.4-macOS.zip) |
| **Windows** (x64 & ARM64; `.msi` x64) | [`DevDock-1.1.4-win-x64-setup.exe`](https://github.com/sahsisunny/devdock/releases/download/v1.1.4/DevDock-1.1.4-win-x64-setup.exe) · [`DevDock-1.1.4-win-arm64-setup.exe`](https://github.com/sahsisunny/devdock/releases/download/v1.1.4/DevDock-1.1.4-win-arm64-setup.exe) · [`DevDock-1.1.4-win-x64-portable.exe`](https://github.com/sahsisunny/devdock/releases/download/v1.1.4/DevDock-1.1.4-win-x64-portable.exe) · [`DevDock-1.1.4-win-arm64-portable.exe`](https://github.com/sahsisunny/devdock/releases/download/v1.1.4/DevDock-1.1.4-win-arm64-portable.exe) · [`DevDock-1.1.4-win-x64.msi`](https://github.com/sahsisunny/devdock/releases/download/v1.1.4/DevDock-1.1.4-win-x64.msi) · [`DevDock-1.1.4-win-x64.zip`](https://github.com/sahsisunny/devdock/releases/download/v1.1.4/DevDock-1.1.4-win-x64.zip) · [`DevDock-1.1.4-win-arm64.zip`](https://github.com/sahsisunny/devdock/releases/download/v1.1.4/DevDock-1.1.4-win-arm64.zip) |
| **Linux** (x64 & ARM64; `.pacman` x64) | [`DevDock-1.1.4-linux-x86_64.AppImage`](https://github.com/sahsisunny/devdock/releases/download/v1.1.4/DevDock-1.1.4-linux-x86_64.AppImage) · [`DevDock-1.1.4-linux-arm64.AppImage`](https://github.com/sahsisunny/devdock/releases/download/v1.1.4/DevDock-1.1.4-linux-arm64.AppImage) · [`DevDock-1.1.4-linux-amd64.deb`](https://github.com/sahsisunny/devdock/releases/download/v1.1.4/DevDock-1.1.4-linux-amd64.deb) · [`DevDock-1.1.4-linux-arm64.deb`](https://github.com/sahsisunny/devdock/releases/download/v1.1.4/DevDock-1.1.4-linux-arm64.deb) · [`DevDock-1.1.4-linux-x86_64.rpm`](https://github.com/sahsisunny/devdock/releases/download/v1.1.4/DevDock-1.1.4-linux-x86_64.rpm) · [`DevDock-1.1.4-linux-aarch64.rpm`](https://github.com/sahsisunny/devdock/releases/download/v1.1.4/DevDock-1.1.4-linux-aarch64.rpm) · [`DevDock-1.1.4-linux-x64.pacman`](https://github.com/sahsisunny/devdock/releases/download/v1.1.4/DevDock-1.1.4-linux-x64.pacman) · [`DevDock-1.1.4-linux-x64.tar.gz`](https://github.com/sahsisunny/devdock/releases/download/v1.1.4/DevDock-1.1.4-linux-x64.tar.gz) · [`DevDock-1.1.4-linux-arm64.tar.gz`](https://github.com/sahsisunny/devdock/releases/download/v1.1.4/DevDock-1.1.4-linux-arm64.tar.gz) |
| **Checksums** | [`SHA256SUMS.txt`](https://github.com/sahsisunny/devdock/releases/download/v1.1.4/SHA256SUMS.txt) |

### Platform Comparison

| Capability | macOS (Swift 6) | Windows & Linux (Electron) |
| --- | --- | --- |
| Local Store | SQLite | Local JSON |
| Profiles & `.code-workspace` | Included | Included |
| 5-Tab Command Center & Notes | Included | Included |
| GitHub Actions & Smart Deployments | Included | Included |
| Quick Launcher | Menu Bar Status Widget | OS System Tray Launcher |
| On-Device Apple Intelligence | Apple Foundation Models + Heuristics | Local Heuristics |
| Standalone `.app` Shortcuts | Included | — |
| Auto-Updater | SHA-256 Verified (GitHub Releases) | SHA-256 Verified (GitHub Releases) |

### macOS First Launch

1. Open [`DevDock-1.1.4.dmg`](https://github.com/sahsisunny/devdock/releases/download/v1.1.4/DevDock-1.1.4.dmg) and drag **DevDock.app** into **Applications** (open it from **Applications**, not from inside the DMG).
2. Open **DevDock**. macOS says it can't verify the app — click **Done** (not **Move to Bin**).
3. Go to **System Settings → Privacy & Security**, scroll to **Security**, and click **Open Anyway**.
4. Confirm with Touch ID or your password, then click **Open**. This is a one-time step.

> **Note:** **Open Anyway** only appears for about an hour after a blocked launch attempt. If it's gone, try opening **DevDock** again and then check **System Settings → Privacy & Security**.
>
> **Alternative (Terminal):** After moving **DevDock.app** to **Applications**, clear the quarantine attribute with:
> `xattr -dr com.apple.quarantine /Applications/DevDock.app`

DevDock is open source and not notarized because Apple notarization requires a paid Apple Developer membership ($99/yr). macOS Gatekeeper stays fully enabled.

### Linux & Windows Quick Install

- **Ubuntu / Debian (`.deb`)**: `sudo apt install ./DevDock-1.1.4-linux-amd64.deb` (or `arm64`)
- **Fedora / RHEL / openSUSE (`.rpm`)**: `sudo dnf install ./DevDock-1.1.4-linux-x86_64.rpm` (or `aarch64`)
- **Arch / Manjaro (`.pacman`)**: `sudo pacman -U ./DevDock-1.1.4-linux-x64.pacman`
- **Universal Linux (`.AppImage`)**: `chmod +x DevDock-1.1.4-linux-x86_64.AppImage && ./DevDock-1.1.4-linux-x86_64.AppImage`
- **Windows (`setup.exe` / `.msi` / portable)**: Run `DevDock-1.1.4-win-x64-setup.exe` (or `arm64`), `DevDock-1.1.4-win-x64.msi`, or extract the portable `.exe`/`.zip`.

### Verify Your Download

Download [`SHA256SUMS.txt`](https://github.com/sahsisunny/devdock/releases/download/v1.1.4/SHA256SUMS.txt) alongside your installer and run:

```bash
shasum -a 256 -c SHA256SUMS.txt --ignore-missing
gh attestation verify DevDock-1.1.4.dmg --repo sahsisunny/devdock
```

## Build from Source

### macOS (Swift 6 / Xcode 16+, macOS 14+)

```bash
swift build && swift test
./scripts/build-app.sh release
./scripts/package-dmg.sh
```

### Windows & Linux (Electron / Node.js 22+)

```bash
cd electron
npm ci
npm run build        # typecheck + Vite bundle
npm run dist:linux   # or npm run dist:win
```

### Landing & Download Web App (`web/`)

```bash
cd web
npm ci
npm run dev
```

## Repository Layout

```text
devdock/
├── Sources/
│   ├── DevDockCore/     # Models, SQLite database, Git/GitHub/IDE/Update services, Store
│   └── DevDockApp/      # Native SwiftUI views, DesignSystem, Menu Bar Status Widget
├── Tests/               # Swift unit tests
├── electron/            # Windows & Linux desktop app (Electron + React + TypeScript)
├── web/                 # Next.js 15 landing & download site (devdock.sunnysahsi.com)
├── Resources/           # AppIcon, Info.plist, shared app-copy.json
├── scripts/             # Build, DMG packaging, and release notes scripts
└── .github/workflows/   # CI (macOS, Electron, Web) and unified Release pipelines
```

## Contributing & Security

- Read [CONTRIBUTING.md](CONTRIBUTING.md) for local setup, PR guidelines, and version-bump conventions.
- Read [SECURITY.md](SECURITY.md) for our local-first security posture and how to report vulnerabilities.
- See [CHANGELOG.md](CHANGELOG.md) for release history.

## License

Released under the [MIT License](LICENSE). Copyright © 2026 **Sunny Sahsi** · [sunnysahsi.com](https://sunnysahsi.com) · [@sahsisunny](https://github.com/sahsisunny).
