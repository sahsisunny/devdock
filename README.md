# DevDock

[![CI](https://github.com/sahsisunny/devdock/actions/workflows/ci.yml/badge.svg)](https://github.com/sahsisunny/devdock/actions/workflows/ci.yml)
[![Release](https://github.com/sahsisunny/devdock/actions/workflows/release.yml/badge.svg)](https://github.com/sahsisunny/devdock/actions/workflows/release.yml)

**Your Developer Workspace & Project Command Center** for **macOS**, **Windows**, and **Linux**.

DevDock organizes all your local projects, `.code-workspace` files, multi-account GitHub repositories, and preferred IDEs into clean Profiles — without ever touching or deleting your source code.

- **macOS (v1.1.3)**: Native Swift 6 & SwiftUI application with SQLite, macOS Keychain integration, Menu Bar Status Widget, and on-device Apple Intelligence.
- **Windows & Linux (v1.1.3)**: Matching cross-platform Electron desktop application with the same Profiles, Categories, Statuses, 5-tab Project Command Center, Interactive Notes, GitHub Actions & smart deployment suggestions, System Tray Quick Launcher, and smart IDE launcher.

![DevDock Workspace](docs/screenshots/devdock-overview.png)

> **[Download Latest Release (v1.1.3)](https://github.com/sahsisunny/devdock/releases/tag/v1.1.3)** · **[All Releases](https://github.com/sahsisunny/devdock/releases)** · **[Watch Demo (MP4)](docs/demo/devdock-demo.mp4)** · **[Website](https://devdock.sunnysahsi.com)**

## Demo Video

https://github.com/sahsisunny/devdock/raw/main/docs/demo/devdock-demo.mp4

## Features

- **Profiles & `.code-workspace` Support**: Organize work into Profiles (*Personal*, *Office*, *Freelance*, *Learning*, etc.), import Antigravity, Cursor, or VS Code `.code-workspace` files inside any Profile with custom icons and categories, view folder counts, and launch workspaces in one click.
- **Streamlined Project Command Center**: Clean 5-tab workspace (*Overview*, *Notes*, *Deployments*, *Links & Resources*, *Settings*) with activity & open-count tracking, dedicated quick actions (*IDE*, *Repository*, *Landing Page*, *Folder*, *Terminal*), and top-right auto-dismissing notifications.
- **Interactive Multi-Note Workspace**: Create multiple color-coded notes per project with templates (*Checklist*, *Setup*, *Architecture*, *Credentials/URLs*), tag filtering, search, pinning, clipboard copy, and interactive `- [ ]` checklists.
- **Smart Deployments & GitHub Actions**: View live GitHub Actions workflow runs alongside project-aware suggestions for Deployed URLs, Google Play Store, Apple App Store, TestFlight, Netlify, Vercel, Fly.io, Render, Railway, and GitHub Releases, plus a dedicated Landing Page URL per project.
- **Menu Bar & System Tray Quick Launcher**: On macOS, quick-launch any project via **Open in IDE**, **Open Repository**, or **Open Landing Page** and copy pinned notes directly from the top-right Menu Bar Status Widget; on Windows & Linux, launch IDE, Repository, or Landing Page and copy pinned notes from the OS System Tray — with deduplicated sections, profile filters, item limits, and **Selected Projects** pinning.
- **On-Device Apple Intelligence (macOS)**: Suggests project descriptions, categories, tags, and domain icons locally using Apple Foundation Models (with automatic heuristic fallback), plus one-click AI project briefs — never sending code to external AI servers.
- **Optional Read-Only AI Apps Integration / MCP (macOS)**: Off by default. Lets local MCP clients (Claude Desktop, Cursor, VS Code, LM Studio, Claude Code) read workspace metadata, notes/checklists, links, deployments, and safe git status over stdio via the bundled `devdock-mcp` helper — zero network access, zero Keychain/token exposure, secret redaction, and a local `0600` activity log. See [`docs/MCP.md`](docs/MCP.md).
- **Multi-Account Local Git & GitHub**: Connects multiple GitHub accounts via PAT or `gh` CLI, configures Local Git Identity per account, assigns default GitHub accounts per Profile or project, and inspects local Git branches, remotes, and uncommitted changes.
- **Smart Cross-Platform IDE Launcher**: Auto-detects installed editors (*Antigravity IDE*, *Cursor*, *VS Code*, *Zed*, *WebStorm*, *IntelliJ IDEA*, *Android Studio*, *Xcode* on macOS, or custom editors) and launches projects or `.code-workspace` manifests directly. On macOS, also creates standalone `.app` shortcuts.
- **Local Folder Organization & Backups**: Optionally organize all projects in a Profile into one unified directory, manage custom Categories and Lifecycle Statuses (with one-click preset packs), and export or restore full local backups anytime.

## Download & Install (v1.1.3)

Grab the package for your operating system from the **[DevDock v1.1.3 Release](https://github.com/sahsisunny/devdock/releases/tag/v1.1.3)**:

| Platform | Packages (v1.1.3) |
| --- | --- |
| **macOS** (Swift 6, macOS 14+) | [`DevDock-1.1.3.dmg`](https://github.com/sahsisunny/devdock/releases/download/v1.1.3/DevDock-1.1.3.dmg) · [`DevDock-1.1.3-macOS.zip`](https://github.com/sahsisunny/devdock/releases/download/v1.1.3/DevDock-1.1.3-macOS.zip) |
| **Windows** (x64 & ARM64) | [`DevDock-1.1.3-win-x64-setup.exe`](https://github.com/sahsisunny/devdock/releases/download/v1.1.3/DevDock-1.1.3-win-x64-setup.exe) · [`DevDock-1.1.3-win-arm64-setup.exe`](https://github.com/sahsisunny/devdock/releases/download/v1.1.3/DevDock-1.1.3-win-arm64-setup.exe) · [`DevDock-1.1.3-win-x64-portable.exe`](https://github.com/sahsisunny/devdock/releases/download/v1.1.3/DevDock-1.1.3-win-x64-portable.exe) · [`DevDock-1.1.3-win-arm64-portable.exe`](https://github.com/sahsisunny/devdock/releases/download/v1.1.3/DevDock-1.1.3-win-arm64-portable.exe) · [`DevDock-1.1.3-win-x64.msi`](https://github.com/sahsisunny/devdock/releases/download/v1.1.3/DevDock-1.1.3-win-x64.msi) · [`DevDock-1.1.3-win-x64.zip`](https://github.com/sahsisunny/devdock/releases/download/v1.1.3/DevDock-1.1.3-win-x64.zip) · [`DevDock-1.1.3-win-arm64.zip`](https://github.com/sahsisunny/devdock/releases/download/v1.1.3/DevDock-1.1.3-win-arm64.zip) |
| **Linux** (x64 & ARM64) | [`DevDock-1.1.3-linux-x86_64.AppImage`](https://github.com/sahsisunny/devdock/releases/download/v1.1.3/DevDock-1.1.3-linux-x86_64.AppImage) · [`DevDock-1.1.3-linux-arm64.AppImage`](https://github.com/sahsisunny/devdock/releases/download/v1.1.3/DevDock-1.1.3-linux-arm64.AppImage) · [`DevDock-1.1.3-linux-amd64.deb`](https://github.com/sahsisunny/devdock/releases/download/v1.1.3/DevDock-1.1.3-linux-amd64.deb) · [`DevDock-1.1.3-linux-arm64.deb`](https://github.com/sahsisunny/devdock/releases/download/v1.1.3/DevDock-1.1.3-linux-arm64.deb) · [`DevDock-1.1.3-linux-x86_64.rpm`](https://github.com/sahsisunny/devdock/releases/download/v1.1.3/DevDock-1.1.3-linux-x86_64.rpm) · [`DevDock-1.1.3-linux-aarch64.rpm`](https://github.com/sahsisunny/devdock/releases/download/v1.1.3/DevDock-1.1.3-linux-aarch64.rpm) · [`DevDock-1.1.3-linux-x64.pacman`](https://github.com/sahsisunny/devdock/releases/download/v1.1.3/DevDock-1.1.3-linux-x64.pacman) · [`DevDock-1.1.3-linux-x64.tar.gz`](https://github.com/sahsisunny/devdock/releases/download/v1.1.3/DevDock-1.1.3-linux-x64.tar.gz) · [`DevDock-1.1.3-linux-arm64.tar.gz`](https://github.com/sahsisunny/devdock/releases/download/v1.1.3/DevDock-1.1.3-linux-arm64.tar.gz) |
| **Checksums** | [`SHA256SUMS.txt`](https://github.com/sahsisunny/devdock/releases/download/v1.1.3/SHA256SUMS.txt) |

### macOS First Launch

1. Open [`DevDock-1.1.3.dmg`](https://github.com/sahsisunny/devdock/releases/download/v1.1.3/DevDock-1.1.3.dmg) and drag **DevDock.app** into **Applications** (open it from **Applications**, not from inside the DMG).
2. Open **DevDock**. macOS says it can't verify the app — click **Done** (not **Move to Bin**).
3. Go to **System Settings → Privacy & Security**, scroll to **Security**, and click **Open Anyway**.
4. Confirm with Touch ID or your password, then click **Open**. This is a one-time step.

> **Note:** **Open Anyway** only appears for about an hour after a blocked launch attempt. If it's gone, try opening **DevDock** again and then check **System Settings → Privacy & Security**.
>
> **Advanced / alternative:** After moving **DevDock.app** to **Applications**, you can clear the quarantine attribute in Terminal: `xattr -dr com.apple.quarantine /Applications/DevDock.app`

DevDock is open source and not notarized because Apple notarization requires a paid Apple Developer membership ($99/yr). macOS Gatekeeper stays fully enabled.

### Linux & Windows Quick Install

- **Ubuntu / Debian (`.deb`)**: `sudo apt install ./DevDock-1.1.3-linux-amd64.deb` (or `arm64`)
- **Fedora / RHEL / openSUSE (`.rpm`)**: `sudo dnf install ./DevDock-1.1.3-linux-x86_64.rpm` (or `aarch64`)
- **Arch / Manjaro (`.pacman`)**: `sudo pacman -U ./DevDock-1.1.3-linux-x64.pacman`
- **Universal Linux (`.AppImage`)**: `chmod +x DevDock-1.1.3-linux-x86_64.AppImage && ./DevDock-1.1.3-linux-x86_64.AppImage`
- **Windows (`setup.exe` / `.msi` / portable)**: Run `DevDock-1.1.3-win-x64-setup.exe` (or `arm64`), `DevDock-1.1.3-win-x64.msi`, or extract the portable `.exe`/`.zip`.

### Verify Your Download

Download [`SHA256SUMS.txt`](https://github.com/sahsisunny/devdock/releases/download/v1.1.3/SHA256SUMS.txt) alongside your installer and run:

```bash
shasum -a 256 -c SHA256SUMS.txt --ignore-missing
gh attestation verify DevDock-1.1.3.dmg --repo sahsisunny/devdock
```

## Build from Source

### macOS (Native Swift 6 / Xcode 16+, macOS 14+ / macOS 26+ recommended)

```bash
swift build && swift test
./scripts/build-app.sh release 1.1.3 1
./scripts/package-dmg.sh 1.1.3
```

### Windows & Linux (Electron / Node.js 22+)

```bash
cd electron
npm ci
npm run dist:linux   # or npm run dist:win
```

### Landing & Download Web App (`web/`)

```bash
cd web
npm ci
npm run dev
```

## CI / Release Pipelines

- **[`.github/workflows/ci.yml`](.github/workflows/ci.yml)**: Runs `swift test` on every push and pull request to `main`.
- **[`.github/workflows/release.yml`](.github/workflows/release.yml)**: Unified release pipeline building native macOS Swift packages (`.dmg`, `-macOS.zip`), Windows packages (`.exe`, `.msi`, `.zip` for x64 & ARM64), Linux packages (`.AppImage`, `.deb`, `.rpm`, `.pacman`, `.tar.gz` for x64 & ARM64), and `SHA256SUMS.txt` whenever `VERSION` is updated on `main`, a `v*` tag is pushed, or triggered manually.

## Developer

Built by **Sunny Sahsi** · [sunnysahsi.com](https://sunnysahsi.com) · [@sahsisunny](https://github.com/sahsisunny)
