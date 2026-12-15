import AppKit
import DevDockCore
import SwiftUI

// MARK: - About DevDock

struct AboutDevDockView: View {
    let store: DevDockStore

    private var shortVersion: String {
        (Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String) ?? "1.0"
    }

    private var buildNumber: String {
        (Bundle.main.infoDictionary?["CFBundleVersion"] as? String) ?? "1"
    }

    private var originalAppLogo: NSImage? {
        if let icnsURL = Bundle.main.url(forResource: "AppIcon", withExtension: "icns"),
           let image = NSImage(contentsOf: icnsURL) {
            return image
        }
        if let pngURL = Bundle.main.url(forResource: "AppIcon-1024", withExtension: "png"),
           let image = NSImage(contentsOf: pngURL) {
            return image
        }
        let repoLogoURL = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent("Resources/AppIcon-1024.png")
        if let image = NSImage(contentsOf: repoLogoURL) {
            return image
        }
        let installedLogoURL = URL(fileURLWithPath: "/Applications/DevDock.app/Contents/Resources/AppIcon.icns")
        if let image = NSImage(contentsOf: installedLogoURL) {
            return image
        }
        return NSApp.applicationIconImage
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 24) {
                VStack(spacing: 12) {
                    if let appIcon = originalAppLogo {
                        Image(nsImage: appIcon)
                            .resizable()
                            .aspectRatio(contentMode: .fit)
                            .frame(width: 84, height: 84)
                            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                            .shadow(color: .black.opacity(0.22), radius: 12, y: 6)
                    } else {
                        IconBadge(systemImage: "square.stack.3d.up.fill", color: .accentColor, size: 84)
                    }

                    VStack(spacing: 6) {
                        Text("DevDock")
                            .font(.system(size: 26, weight: .bold, design: .rounded))

                        Text("Version \(shortVersion) (\(buildNumber))")
                            .font(.system(size: 12, weight: .medium, design: .monospaced))
                            .foregroundStyle(.secondary)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 3)
                            .background(Color.primary.opacity(0.06), in: Capsule())

                        Text("Developer Workspace & Project Command Center for macOS")
                            .font(.system(size: 13))
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                            .padding(.top, 2)
                    }
                }
                .padding(.top, 16)

                SurfaceCard(padding: 18) {
                    VStack(spacing: 12) {
                        AboutDetailRow(label: "Developer", value: "Sunny Sahsi (@sahsisunny)")
                        Divider().opacity(0.45)
                        AboutDetailRow(
                            label: "Intelligence",
                            value: ProjectSuggestionService.isAppleIntelligenceAvailable
                                ? "Apple Intelligence (On-Device)"
                                : "Local Heuristic Mode"
                        )
                        Divider().opacity(0.45)
                        AboutDetailRow(
                            label: "Bundle ID",
                            value: Bundle.main.bundleIdentifier ?? "com.sunnysahsi.devdock",
                            isMonospaced: true
                        )
                    }
                }
                .frame(maxWidth: 480)

                HStack(spacing: 18) {
                    AboutExternalLink(title: "Website", systemImage: "globe", urlString: "https://sunnysahsi.com")
                    AboutExternalLink(title: "GitHub", systemImage: "chevron.left.forwardslash.chevron.right", urlString: "https://github.com/sahsisunny/devdock")
                    AboutExternalLink(title: "Releases", systemImage: "shippingbox", urlString: "https://github.com/sahsisunny/devdock/releases")
                    AboutExternalLink(title: "Report Issue", systemImage: "exclamationmark.bubble", urlString: "https://github.com/sahsisunny/devdock/issues")
                }

                Text("Copyright © 2026 Sunny Sahsi. All rights reserved.")
                    .font(.system(size: 11.5))
                    .foregroundStyle(.secondary)
                    .padding(.top, 4)
            }
            .frame(maxWidth: .infinity)
            .padding(.horizontal, 24)
            .padding(.vertical, 32)
        }
    }
}

private struct AboutDetailRow: View {
    let label: String
    let value: String
    var isMonospaced: Bool = false

    var body: some View {
        HStack {
            Text(label)
                .font(.system(size: 12.5, weight: .medium))
                .foregroundStyle(.secondary)
            Spacer()
            Text(value)
                .font(.system(size: 12.5, design: isMonospaced ? .monospaced : .default))
                .textSelection(.enabled)
        }
    }
}

private struct AboutExternalLink: View {
    let title: String
    let systemImage: String
    let urlString: String

    var body: some View {
        if let url = URL(string: urlString) {
            Link(destination: url) {
                Label(title, systemImage: systemImage)
                    .font(.system(size: 12.5, weight: .medium))
                    .foregroundStyle(.secondary)
            }
            .buttonStyle(.plain)
        }
    }
}

// MARK: - Privacy & Compliance

struct PrivacyAndComplianceView: View {
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Privacy Policy")
                        .font(.system(size: 26, weight: .bold, design: .rounded))
                    Text("Last updated December 2026 • DevDock for macOS")
                        .font(.system(size: 12.5))
                        .foregroundStyle(.secondary)
                }

                SurfaceCard(padding: 24) {
                    VStack(alignment: .leading, spacing: 20) {
                        DocumentSection(
                            title: "1. Local-First Data & Zero Telemetry",
                            body: "DevDock does not collect usage analytics, crash telemetry, device fingerprints, or behavioral tracking data. No third-party tracking SDKs are included. All profiles, project metadata, tags, custom IDE configurations, and cached repository summaries are stored locally on your Mac in SQLite."
                        )

                        Divider().opacity(0.45)

                        DocumentSection(
                            title: "2. Non-Destructive Project Indexing",
                            body: "DevDock indexes folders and .code-workspace files that you explicitly add. Removing a project or profile from DevDock only removes its entry from the local database—your source code and directories on disk are never modified or deleted."
                        )

                        Divider().opacity(0.45)

                        DocumentSection(
                            title: "3. Credentials & Keychain Security",
                            body: "GitHub credentials are stored securely in the macOS Keychain or read via your authenticated local gh CLI session. Access tokens are never written to plain-text logs or shared outside your device."
                        )

                        Divider().opacity(0.45)

                        DocumentSection(
                            title: "4. On-Device Intelligence",
                            body: "Project suggestions and AI briefs run locally using Apple Foundation Models when available, or fall back to deterministic on-device heuristics. Your prompts and source code are never sent to external AI servers."
                        )

                        Divider().opacity(0.45)

                        DocumentSection(
                            title: "5. Network Access",
                            body: "DevDock only makes outbound network requests to GitHub (api.github.com and github.com) when you connect an account or explicitly refresh repository pull requests, issues, and commits."
                        )

                        Divider().opacity(0.45)

                        DocumentSection(
                            title: "6. Your Data Controls",
                            body: "You have full control over your local data. You can export a SQLite backup, inspect your Application Support folder, or wipe all DevDock data at any time from Settings."
                        )
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            .frame(maxWidth: 680, alignment: .leading)
            .frame(maxWidth: .infinity)
            .padding(.horizontal, 28)
            .padding(.vertical, 28)
        }
    }
}

// MARK: - Licenses & Terms

struct LegalAndLicensesView: View {
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Terms & Licenses")
                        .font(.system(size: 26, weight: .bold, design: .rounded))
                    Text("Terms of use, copyright, and third-party acknowledgments.")
                        .font(.system(size: 12.5))
                        .foregroundStyle(.secondary)
                }

                SurfaceCard(padding: 24) {
                    VStack(alignment: .leading, spacing: 20) {
                        DocumentSection(
                            title: "1. Terms of Use & Ownership",
                            body: "Copyright © 2026 Sunny Sahsi (@sahsisunny). All rights reserved. DevDock is provided \"as is\", without warranty of any kind, express or implied. You retain 100% ownership and responsibility for all local repositories, .code-workspace files, credentials, and deployments managed through the application."
                        )

                        Divider().opacity(0.45)

                        DocumentSection(
                            title: "2. macOS Permissions",
                            body: "File System access is used strictly to scan user-selected project folders, read .code-workspace manifests, inspect .git status, and launch your configured IDEs. Keychain access is used solely to store and retrieve personal access tokens for GitHub account switching and repository syncing."
                        )

                        Divider().opacity(0.45)

                        DocumentSection(
                            title: "3. Apple System Frameworks",
                            body: "Built with Swift 6, SwiftUI, AppKit, Security, UniformTypeIdentifiers, and Apple FoundationModels (Apple Inc.)."
                        )

                        Divider().opacity(0.45)

                        DocumentSection(
                            title: "4. Open Source Acknowledgments",
                            body: "Uses macOS system SQLite3 (libsqlite3, Public Domain) for local persistence, with optional integration for locally installed Git (GPLv2) and GitHub CLI gh (MIT License)."
                        )
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            .frame(maxWidth: 680, alignment: .leading)
            .frame(maxWidth: .infinity)
            .padding(.horizontal, 28)
            .padding(.vertical, 28)
        }
    }
}

// MARK: - Shared Document Subview

private struct DocumentSection: View {
    let title: String
    let text: String

    init(title: String, body: String) {
        self.title = title
        self.text = body
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.system(size: 14, weight: .semibold))
            Text(text)
                .font(.system(size: 13))
                .foregroundStyle(.secondary)
                .lineSpacing(3)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}
