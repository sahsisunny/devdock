import AppKit
import DevDockCore
import SwiftUI

// MARK: - Shared App Copy (Single Source of Truth)

private struct SharedAppCopy: Decodable {
    struct AppMeta: Decodable {
        struct Links: Decodable {
            let website: String
            let github: String
            let releases: String
            let issues: String
        }
        let name: String
        let subtitle: String
        let bundleId: String
        let developer: String
        let copyright: String
        let links: Links
    }

    struct DocumentPage: Decodable {
        struct Section: Decodable {
            let title: String
            let body: String
        }
        let title: String
        let subtitle: String
        let sections: [Section]
    }

    let app: AppMeta
    let privacy: DocumentPage
    let legal: DocumentPage

    static let shared: SharedAppCopy = {
        let candidates: [URL?] = [
            Bundle.main.url(forResource: "app-copy", withExtension: "json"),
            URL(fileURLWithPath: #filePath)
                .deletingLastPathComponent()
                .deletingLastPathComponent()
                .deletingLastPathComponent()
                .appendingPathComponent("Resources/app-copy.json")
        ]
        for case let url? in candidates {
            if let data = try? Data(contentsOf: url),
               let decoded = try? JSONDecoder().decode(SharedAppCopy.self, from: data) {
                return decoded
            }
        }
        return SharedAppCopy(
            app: AppMeta(
                name: "DevDock",
                subtitle: "Developer Workspace & Project Command Center for macOS",
                bundleId: "com.sunnysahsi.devdock",
                developer: "Sunny Sahsi (@sahsisunny)",
                copyright: "Copyright © 2026 Sunny Sahsi. All rights reserved.",
                links: AppMeta.Links(
                    website: "https://sunnysahsi.com",
                    github: "https://github.com/sahsisunny/devdock",
                    releases: "https://github.com/sahsisunny/devdock/releases",
                    issues: "https://github.com/sahsisunny/devdock/issues"
                )
            ),
            privacy: DocumentPage(
                title: "Privacy Policy",
                subtitle: "Last updated December 2026 • DevDock for macOS",
                sections: []
            ),
            legal: DocumentPage(
                title: "Terms & Licenses",
                subtitle: "Terms of use, copyright, and third-party acknowledgments.",
                sections: []
            )
        )
    }()
}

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
                        Text(SharedAppCopy.shared.app.name)
                            .font(.system(size: 26, weight: .bold, design: .rounded))

                        Text("Version \(shortVersion) (\(buildNumber))")
                            .font(.system(size: 12, weight: .medium, design: .monospaced))
                            .foregroundStyle(.secondary)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 3)
                            .background(Color.primary.opacity(0.06), in: Capsule())

                        Text(SharedAppCopy.shared.app.subtitle)
                            .font(.system(size: 13))
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                            .padding(.top, 2)
                    }
                }
                .padding(.top, 16)

                SurfaceCard(padding: 18) {
                    VStack(spacing: 12) {
                        AboutDetailRow(label: "Developer", value: SharedAppCopy.shared.app.developer)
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
                            value: Bundle.main.bundleIdentifier ?? SharedAppCopy.shared.app.bundleId,
                            isMonospaced: true
                        )
                    }
                }
                .frame(maxWidth: 480)

                HStack(spacing: 10) {
                    if let update = store.availableUpdate {
                        Button {
                            store.showUpdateSheet = true
                        } label: {
                            Label("Update to v\(update.version)", systemImage: "arrow.down.circle.fill")
                        }
                        .buttonStyle(DevDockPrimaryButtonStyle())
                    } else {
                        Button {
                            Task { await store.checkForUpdates(userInitiated: true) }
                        } label: {
                            if case .checking = store.updateStatus {
                                HStack(spacing: 6) {
                                    ProgressView().controlSize(.small)
                                    Text("Checking…")
                                }
                            } else {
                                Label("Check for Updates", systemImage: "arrow.clockwise")
                            }
                        }
                        .buttonStyle(DevDockSecondaryButtonStyle())
                        .disabled({
                            if case .checking = store.updateStatus { return true }
                            return false
                        }())
                    }
                }

                HStack(spacing: 18) {
                    AboutExternalLink(title: "Website", systemImage: "globe", urlString: SharedAppCopy.shared.app.links.website)
                    AboutExternalLink(title: "GitHub", systemImage: "chevron.left.forwardslash.chevron.right", urlString: SharedAppCopy.shared.app.links.github)
                    AboutExternalLink(title: "Releases", systemImage: "shippingbox", urlString: SharedAppCopy.shared.app.links.releases)
                    AboutExternalLink(title: "Report Issue", systemImage: "exclamationmark.bubble", urlString: SharedAppCopy.shared.app.links.issues)
                }

                Text(SharedAppCopy.shared.app.copyright)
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
    private let page = SharedAppCopy.shared.privacy

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                VStack(alignment: .leading, spacing: 6) {
                    Text(page.title)
                        .font(.system(size: 26, weight: .bold, design: .rounded))
                    Text(page.subtitle)
                        .font(.system(size: 12.5))
                        .foregroundStyle(.secondary)
                }

                SurfaceCard(padding: 24) {
                    VStack(alignment: .leading, spacing: 20) {
                        ForEach(Array(page.sections.enumerated()), id: \.offset) { index, section in
                            if index > 0 {
                                Divider().opacity(0.45)
                            }
                            DocumentSection(title: section.title, body: section.body)
                        }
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
    private let page = SharedAppCopy.shared.legal

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                VStack(alignment: .leading, spacing: 6) {
                    Text(page.title)
                        .font(.system(size: 26, weight: .bold, design: .rounded))
                    Text(page.subtitle)
                        .font(.system(size: 12.5))
                        .foregroundStyle(.secondary)
                }

                SurfaceCard(padding: 24) {
                    VStack(alignment: .leading, spacing: 20) {
                        ForEach(Array(page.sections.enumerated()), id: \.offset) { index, section in
                            if index > 0 {
                                Divider().opacity(0.45)
                            }
                            DocumentSection(title: section.title, body: section.body)
                        }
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
