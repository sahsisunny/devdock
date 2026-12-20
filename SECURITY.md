# Security Policy

## Local-First Security Model

DevDock is designed to stay local-first with zero telemetry:

- All project metadata, profiles, notes, and settings are stored locally on your device.
- Removing a project or profile from DevDock never deletes or modifies your source code on disk.
- On macOS, GitHub Personal Access Tokens are stored in the **macOS Keychain**. Across platforms, DevDock can also use your authenticated local `gh` CLI session.
- Release downloads verified through the in-app updater check against `SHA256SUMS.txt` published alongside each GitHub Release.
- In Electron, the renderer runs with `contextIsolation: true`, `nodeIntegration: false`, `sandbox: true`, a strict Content-Security-Policy, and `http:`/`https:` allowlisted external link opening.

## Supported Versions

| Version | Supported |
| --- | --- |
| `1.1.x` (latest) | Yes |
| `< 1.1.0` | No — please upgrade to the latest release |

## Reporting a Vulnerability

If you discover a security issue, please do **not** open a public GitHub issue with exploit details.

Instead, report it privately via **GitHub Security Advisories** on this repository:
https://github.com/sahsisunny/devdock/security/advisories/new

Include:
1. Affected platform & DevDock version (macOS, Windows, Linux, or Web).
2. Steps to reproduce or a minimal proof of concept.
3. Expected vs. actual impact.

We'll acknowledge receipt promptly and coordinate a fix before public disclosure.
