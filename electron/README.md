# DevDock Desktop (Windows & Linux — Electron)

Cross-platform desktop edition of DevDock for **Windows** and **Linux**, matching the native macOS SwiftUI design, Profiles, Categories, Lifecycle Statuses, 5-tab Project Command Center (*Overview*, *Notes*, *Deployments*, *Links & Resources*, *Settings*), multi-note checklists, GitHub Actions & smart deployment suggestions, System Tray Quick Launcher, and smart IDE launcher (without Apple-only Apple Intelligence features).

Shared UI copy and defaults live in [`../Resources/app-copy.json`](../Resources/app-copy.json).

## Development

```bash
npm ci
npm run start
```

## Build & Package Distributions

```bash
npm run dist:linux   # AppImage, .deb, .rpm, .pacman, .tar.gz (x64 & arm64)
npm run dist:win     # NSIS setup.exe, portable.exe, .msi, .zip (x64 & arm64)
```

Artifacts are output to `electron/release/`. Download prebuilt `v1.1.3` binaries from the [GitHub Release](https://github.com/sahsisunny/devdock/releases/tag/v1.1.3).
