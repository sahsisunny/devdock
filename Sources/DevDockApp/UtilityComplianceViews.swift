import AppKit
import DevDockCore
import SwiftUI

// MARK: - About DevDock

struct AboutDevDockView: View {
    let store: DevDockStore
    @State private var showInstallerSheet = false

    private var shortVersion: String {
        (Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String) ?? "1.0"
    }

    private var buildNumber: String {
        (Bundle.main.infoDictionary?["CFBundleVersion"] as? String) ?? "1"
    }

    private var appSupportDir: URL? {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first?
            .appendingPathComponent("DevDock", isDirectory: true)
    }

    private var databaseSizeLabel: String {
        guard let dir = appSupportDir else { return "Unavailable" }
        let dbURL = dir.appendingPathComponent("devdock.sqlite")
        guard let attrs = try? FileManager.default.attributesOfItem(atPath: dbURL.path),
              let bytes = attrs[.size] as? Int64 else {
            return "Local SQLite"
        }
        return ByteCountFormatter.string(fromByteCount: bytes, countStyle: .file)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DevDockMetrics.sectionSpacing) {
                PageHeader(
                    title: "About DevDock",
                    subtitle: "Application details, developer info, and local environment diagnostics.",
                    icon: "info.circle.fill",
                    iconColor: .accentColor
                )

                SurfaceCard(padding: 18) {
                    VStack(alignment: .leading, spacing: 14) {
                        SectionHeader(title: "Application", systemImage: "app.badge.fill", color: .accentColor)

                        HStack(spacing: 14) {
                            if let appIcon = NSApp.applicationIconImage {
                                Image(nsImage: appIcon)
                                    .resizable()
                                    .aspectRatio(contentMode: .fit)
                                    .frame(width: 52, height: 52)
                                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                            } else {
                                IconBadge(systemImage: "square.stack.3d.up.fill", color: .accentColor, size: 52)
                            }
                            VStack(alignment: .leading, spacing: 4) {
                                HStack(spacing: 8) {
                                    Text("DevDock")
                                        .font(.system(size: 17, weight: .bold, design: .rounded))
                                    Text("v\(shortVersion) (\(buildNumber))")
                                        .font(.system(size: 11, weight: .semibold, design: .monospaced))
                                        .foregroundStyle(Color.accentColor)
                                        .padding(.horizontal, 8)
                                        .padding(.vertical, 2)
                                        .background(Color.accentColor.opacity(0.12), in: Capsule())
                                }
                                Text("Developer Workspace & Project Command Center for macOS")
                                    .font(.system(size: 12.5))
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                        }

                        Divider().opacity(0.5)

                        VStack(alignment: .leading, spacing: 9) {
                            InfoRow(label: "Bundle ID", value: Bundle.main.bundleIdentifier ?? "com.sunnysahsi.devdock", isMonospaced: true)
                            InfoRow(
                                label: "System",
                                value: "macOS \(ProcessInfo.processInfo.operatingSystemVersionString) • Swift 6, SwiftUI & SQLite"
                            )
                            InfoRow(
                                label: "Intelligence",
                                value: ProjectSuggestionService.isAppleIntelligenceAvailable
                                    ? "Apple Intelligence (On-Device Ready)"
                                    : "Local Heuristic Mode"
                            )

                            if let appSupportDir {
                                HStack {
                                    Text("App Data")
                                        .font(.system(size: 12.5, weight: .medium))
                                        .foregroundStyle(.secondary)
                                        .frame(width: 110, alignment: .leading)
                                    Text(appSupportDir.path.replacingOccurrences(of: NSHomeDirectory(), with: "~"))
                                        .font(.system(size: 11.5, design: .monospaced))
                                        .foregroundStyle(.secondary)
                                        .lineLimit(1)
                                        .truncationMode(.middle)
                                    Spacer()
                                    Button("Installer & Setup…") {
                                        showInstallerSheet = true
                                    }
                                    .buttonStyle(DevDockSecondaryButtonStyle(compact: true))
                                    Button("Reveal in Finder") {
                                        NSWorkspace.shared.activateFileViewerSelecting([appSupportDir])
                                    }
                                    .buttonStyle(DevDockSecondaryButtonStyle(compact: true))
                                }
                            }
                        }
                    }
                }

                SurfaceCard(padding: 18) {
                    VStack(alignment: .leading, spacing: 14) {
                        SectionHeader(title: "Environment Diagnostics", systemImage: "stethoscope", color: .blue)

                        HStack(spacing: 12) {
                            DiagnosticMetricTile(
                                title: "Profiles",
                                value: "\(store.workspaces.filter { !$0.isArchived }.count)",
                                icon: "folder.fill",
                                color: .blue
                            )
                            DiagnosticMetricTile(
                                title: "Projects",
                                value: "\(store.projects.count)",
                                icon: "tray.full.fill",
                                color: .indigo
                            )
                            DiagnosticMetricTile(
                                title: "GitHub Accounts",
                                value: "\(store.connectedAccounts.count)",
                                icon: "person.badge.key.fill",
                                color: .green
                            )
                            DiagnosticMetricTile(
                                title: "Database Size",
                                value: databaseSizeLabel,
                                icon: "internaldrive.fill",
                                color: .orange
                            )
                        }
                    }
                }

                SurfaceCard(padding: 18) {
                    VStack(alignment: .leading, spacing: 14) {
                        SectionHeader(title: "How DevDock Works", systemImage: "gearshape.2.fill", color: .purple)

                        ComplianceItemRow(
                            icon: "tray.2.fill",
                            color: .blue,
                            title: "1. Local-First Workspace Indexing",
                            detail: "Organizes your local project directories and .code-workspace files into Profiles inside a local SQLite database without modifying or deleting your source files."
                        )
                        Divider().opacity(0.45)
                        ComplianceItemRow(
                            icon: "macwindow.on.rectangle",
                            color: .indigo,
                            title: "2. Smart IDE Launcher & App Shortcuts",
                            detail: "Auto-detects installed editors (Antigravity, Cursor, VS Code, Xcode, Android Studio, or custom IDEs) and builds portable .app shortcuts for your Desktop or Dock."
                        )
                        Divider().opacity(0.45)
                        ComplianceItemRow(
                            icon: "arrow.triangle.branch",
                            color: .green,
                            title: "3. Multi-Account Git & GitHub Sync",
                            detail: "Detects local GitHub accounts, lets you assign defaults per Profile or project, switches `gh` CLI context automatically on launch, and fetches PRs, issues, and commits on demand."
                        )
                        Divider().opacity(0.45)
                        ComplianceItemRow(
                            icon: "apple.intelligence",
                            color: .pink,
                            title: "4. On-Device Apple Intelligence",
                            detail: "Generates project descriptions, categories, tags, icons, and briefs locally using Apple Foundation Models with automatic heuristic fallback."
                        )
                    }
                }

                SurfaceCard(padding: 18) {
                    VStack(alignment: .leading, spacing: 14) {
                        SectionHeader(title: "Developer & Git Repository", systemImage: "chevron.left.forwardslash.chevron.right", color: .teal)

                        VStack(alignment: .leading, spacing: 9) {
                            InfoRow(label: "Developer", value: "Sunny Sahsi", isBold: true)
                            InfoRow(label: "GitHub Handle", value: "@sahsisunny", isMonospaced: true)
                            InfoLinkRow(label: "Website", title: "sunnysahsi.com", urlString: "https://sunnysahsi.com")
                            InfoLinkRow(label: "GitHub Profile", title: "github.com/sahsisunny", urlString: "https://github.com/sahsisunny")

                            Divider().opacity(0.45)

                            InfoLinkRow(label: "Repository", title: "github.com/sahsisunny/devdock", urlString: "https://github.com/sahsisunny/devdock")
                            InfoRow(label: "Git Remote", value: "https://github.com/sahsisunny/devdock.git", isMonospaced: true)
                            InfoRow(label: "Default Branch", value: "main", isMonospaced: true)
                            InfoRow(label: "CI / Release", value: "GitHub Actions (ci.yml & release.yml)")
                            InfoRow(label: "Min macOS", value: "macOS 14.0+ (Apple Silicon & Universal)")
                        }

                        Divider().opacity(0.45)

                        HStack(spacing: 10) {
                            if let siteURL = URL(string: "https://sunnysahsi.com") {
                                Link(destination: siteURL) {
                                    Label("sunnysahsi.com", systemImage: "globe")
                                }
                                .buttonStyle(DevDockSecondaryButtonStyle(compact: true))
                            }
                            if let repoURL = URL(string: "https://github.com/sahsisunny/devdock") {
                                Link(destination: repoURL) {
                                    Label("Source on GitHub", systemImage: "chevron.left.forwardslash.chevron.right")
                                }
                                .buttonStyle(DevDockSecondaryButtonStyle(compact: true))
                            }
                            if let releasesURL = URL(string: "https://github.com/sahsisunny/devdock/releases") {
                                Link(destination: releasesURL) {
                                    Label("Releases", systemImage: "shippingbox")
                                }
                                .buttonStyle(DevDockSecondaryButtonStyle(compact: true))
                            }
                            if let issuesURL = URL(string: "https://github.com/sahsisunny/devdock/issues") {
                                Link(destination: issuesURL) {
                                    Label("Report Issue", systemImage: "exclamationmark.bubble")
                                }
                                .buttonStyle(DevDockSecondaryButtonStyle(compact: true))
                            }
                        }
                    }
                }
            }
            .padding(24)
        }
        .sheet(isPresented: $showInstallerSheet) {
            InstallerView(store: store)
        }
    }
}

// MARK: - Privacy & Compliance

struct PrivacyAndComplianceView: View {
    var onOpenSettings: () -> Void = {}

    private var appSupportDir: URL? {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first?
            .appendingPathComponent("DevDock", isDirectory: true)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DevDockMetrics.sectionSpacing) {
                PageHeader(
                    title: "Privacy Policy",
                    subtitle: "How DevDock handles your local code, credentials, on-device AI, and network access.",
                    icon: "checkmark.shield.fill",
                    iconColor: .green
                )

                SurfaceCard(padding: 18) {
                    VStack(alignment: .leading, spacing: 14) {
                        SectionHeader(title: "Privacy Policy & Local-First Guarantee", systemImage: "lock.shield.fill", color: .green)

                        ComplianceItemRow(
                            icon: "eye.slash.fill",
                            color: .green,
                            title: "Zero Telemetry & Zero Analytics",
                            detail: "DevDock does not collect usage analytics, crash telemetry, device fingerprints, or behavioral tracking data. No third-party tracking SDKs are included."
                        )
                        Divider().opacity(0.45)
                        ComplianceItemRow(
                            icon: "internaldrive.fill",
                            color: .blue,
                            title: "Local-Only Metadata Storage",
                            detail: "All profiles, project metadata, tags, custom IDE configurations, and cached repository summaries are stored locally on your Mac in SQLite."
                        )
                        Divider().opacity(0.45)
                        ComplianceItemRow(
                            icon: "folder.badge.gearshape",
                            color: .orange,
                            title: "Non-Destructive Project Management",
                            detail: "Removing a project or profile from DevDock only removes its index entry from the local database. Your source code and folders on disk are never deleted."
                        )
                    }
                }

                SurfaceCard(padding: 18) {
                    VStack(alignment: .leading, spacing: 14) {
                        SectionHeader(title: "Credentials & On-Device Intelligence", systemImage: "key.fill", color: .purple)

                        ComplianceItemRow(
                            icon: "key.icloud.fill",
                            color: .purple,
                            title: "macOS Keychain & Local CLI",
                            detail: "GitHub credentials are stored securely in the macOS Keychain or read via your authenticated local `gh` CLI session. Tokens are never written to plain-text logs."
                        )
                        Divider().opacity(0.45)
                        ComplianceItemRow(
                            icon: "apple.intelligence",
                            color: .pink,
                            title: "On-Device Apple Intelligence",
                            detail: "Project suggestions and AI briefs run locally using Apple Foundation Models when available, or fall back to deterministic on-device heuristics. Prompts and code are never sent to external AI servers."
                        )
                    }
                }

                SurfaceCard(padding: 18) {
                    VStack(alignment: .leading, spacing: 14) {
                        SectionHeader(title: "Network Connections Disclosure", systemImage: "network", color: .teal)

                        ComplianceItemRow(
                            icon: "arrow.up.arrow.down.circle.fill",
                            color: .teal,
                            title: "User-Initiated GitHub Requests Only",
                            detail: "DevDock only makes outbound network requests to GitHub (`api.github.com` / `github.com`) when you connect an account or refresh repository pull requests, issues, and commits."
                        )
                    }
                }

                SurfaceCard(padding: 18) {
                    VStack(alignment: .leading, spacing: 12) {
                        SectionHeader(title: "Your Data Rights & Controls", systemImage: "slider.horizontal.3", color: .secondary)

                        Text("You have full control over your local data. You can export a full SQLite backup, inspect your App Support folder, or wipe all DevDock data at any time from Settings.")
                            .font(.system(size: 12.5))
                            .foregroundStyle(.secondary)

                        HStack(spacing: 10) {
                            Button("Open Backup & Data Settings") {
                                onOpenSettings()
                            }
                            .buttonStyle(DevDockSecondaryButtonStyle(compact: true))

                            if let appSupportDir {
                                Button("Reveal App Data in Finder") {
                                    NSWorkspace.shared.activateFileViewerSelecting([appSupportDir])
                                }
                                .buttonStyle(DevDockSecondaryButtonStyle(compact: true))
                            }
                        }
                    }
                }
            }
            .padding(24)
        }
    }
}

// MARK: - Licenses & Terms

struct LegalAndLicensesView: View {
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DevDockMetrics.sectionSpacing) {
                PageHeader(
                    title: "Terms & Licenses",
                    subtitle: "Terms of use, third-party acknowledgments, and macOS permissions.",
                    icon: "doc.text.fill",
                    iconColor: .orange
                )

                SurfaceCard(padding: 18) {
                    VStack(alignment: .leading, spacing: 12) {
                        SectionHeader(title: "Terms of Use & Copyright", systemImage: "building.columns.fill", color: .orange)

                        Text("Copyright © 2026 Sunny Sahsi (@sahsisunny). All rights reserved.")
                            .font(.system(size: 13, weight: .semibold))

                        Text("DevDock is provided \"as is\", without warranty of any kind, express or implied. You retain 100% ownership and responsibility for all local repositories, `.code-workspace` files, credentials, and deployments managed through the application.")
                            .font(.system(size: 12.5))
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }

                SurfaceCard(padding: 18) {
                    VStack(alignment: .leading, spacing: 14) {
                        SectionHeader(title: "Open Source & System Frameworks", systemImage: "shippingbox.fill", color: .blue)

                        ComplianceItemRow(
                            icon: "swift",
                            color: .orange,
                            title: "Swift, SwiftUI & Apple System Frameworks",
                            detail: "Built with Swift 6, SwiftUI, AppKit, Security, UniformTypeIdentifiers, and Apple FoundationModels (Apple Inc.)."
                        )
                        Divider().opacity(0.45)
                        ComplianceItemRow(
                            icon: "cylinder.split.1x2.fill",
                            color: .blue,
                            title: "SQLite3",
                            detail: "Public Domain relational database engine used via macOS system `libsqlite3` for local persistence."
                        )
                        Divider().opacity(0.45)
                        ComplianceItemRow(
                            icon: "terminal.fill",
                            color: .secondary,
                            title: "Git & GitHub CLI (`gh`) Integration",
                            detail: "Optional integration with locally installed `git` (GPLv2) and GitHub CLI `gh` (MIT License) executables on your machine."
                        )
                    }
                }

                SurfaceCard(padding: 18) {
                    VStack(alignment: .leading, spacing: 14) {
                        SectionHeader(title: "macOS Permissions & Access", systemImage: "hand.raised.fill", color: .red)

                        ComplianceItemRow(
                            icon: "folder.fill",
                            color: .blue,
                            title: "File System Access",
                            detail: "Used strictly to scan user-selected project folders, read `.code-workspace` manifests, inspect `.git` status, and launch your configured IDEs."
                        )
                        Divider().opacity(0.45)
                        ComplianceItemRow(
                            icon: "lock.fill",
                            color: .purple,
                            title: "Keychain Access",
                            detail: "Used to securely store and retrieve personal access tokens for GitHub account switching and repository syncing."
                        )
                    }
                }
            }
            .padding(24)
        }
    }
}

// MARK: - Shared Utility Subviews

private struct InfoRow: View {
    let label: String
    let value: String
    var isBold: Bool = false
    var isMonospaced: Bool = false

    var body: some View {
        HStack {
            Text(label)
                .font(.system(size: 12.5, weight: .medium))
                .foregroundStyle(.secondary)
                .frame(width: 110, alignment: .leading)
            Text(value)
                .font(.system(size: 12.5, weight: isBold ? .semibold : .regular, design: isMonospaced ? .monospaced : .default))
                .textSelection(.enabled)
        }
    }
}

private struct InfoLinkRow: View {
    let label: String
    let title: String
    let urlString: String

    var body: some View {
        HStack {
            Text(label)
                .font(.system(size: 12.5, weight: .medium))
                .foregroundStyle(.secondary)
                .frame(width: 110, alignment: .leading)
            if let url = URL(string: urlString) {
                Link(title, destination: url)
                    .font(.system(size: 12.5, weight: .medium))
            } else {
                Text(title)
                    .font(.system(size: 12.5))
            }
        }
    }
}

private struct DiagnosticMetricTile: View {
    let title: String
    let value: String
    let icon: String
    let color: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                Image(systemName: icon)
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundStyle(color)
                Text(title)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(.secondary)
            }
            Text(value)
                .font(.system(size: 15, weight: .bold, design: .rounded))
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(Color.primary.opacity(0.035), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
    }
}

private struct ComplianceItemRow: View {
    let icon: String
    let color: Color
    let title: String
    let detail: String

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            IconBadge(systemImage: icon, color: color, size: 32)
            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(.system(size: 13.5, weight: .semibold))
                Text(detail)
                    .font(.system(size: 12.5))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}
