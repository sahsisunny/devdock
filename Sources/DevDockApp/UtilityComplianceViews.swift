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

    let app: AppMeta

    static let shared: SharedAppCopy = {
        var candidates: [URL?] = [
            Bundle.main.url(forResource: "app-copy", withExtension: "json")
        ]
        #if DEBUG
        candidates.append(
            URL(fileURLWithPath: #filePath)
                .deletingLastPathComponent()
                .deletingLastPathComponent()
                .deletingLastPathComponent()
                .appendingPathComponent("Resources/app-copy.json")
        )
        #endif
        for case let url? in candidates {
            if let data = try? Data(contentsOf: url),
               let decoded = try? JSONDecoder().decode(SharedAppCopy.self, from: data) {
                return decoded
            }
        }
        return SharedAppCopy(
            app: AppMeta(
                name: "DevDock",
                subtitle: "Developer Workspace & Project Command Center",
                bundleId: "com.sunnysahsi.devdock",
                developer: "Sunny Sahsi (@sahsisunny)",
                copyright: "Copyright © 2026 Sunny Sahsi. Licensed under the MIT License.",
                links: AppMeta.Links(
                    website: "https://devdock.sunnysahsi.com",
                    github: "https://github.com/sahsisunny/devdock",
                    releases: "https://github.com/sahsisunny/devdock/releases",
                    issues: "https://github.com/sahsisunny/devdock/issues"
                )
            )
        )
    }()
}

// MARK: - Legal Web Links

private enum DevDockLegalLinks {
    static let privacy = URL(string: "https://devdock.sunnysahsi.com/privacy")!
    static let terms = URL(string: "https://devdock.sunnysahsi.com/terms")!
}

// MARK: - About DevDock

struct AboutDevDockView: View {
    let store: DevDockStore

    private var shortVersion: String {
        (Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String) ?? "1.1.4"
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
        #if DEBUG
        let repoLogoURL = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent("Resources/AppIcon-1024.png")
        if let image = NSImage(contentsOf: repoLogoURL) {
            return image
        }
        #endif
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
                            .background(Color.primary.opacity(0.06), in: Capsule(style: .continuous))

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

                SoftwareUpdatesSettingsCard(store: store)
                    .frame(maxWidth: 480)

                HStack(spacing: 10) {
                    AboutExternalLink(title: "Website", systemImage: "globe", urlString: SharedAppCopy.shared.app.links.website)
                    Button {
                        if let url = URL(string: SharedAppCopy.shared.app.links.github) {
                            NSWorkspace.shared.open(url)
                        }
                    } label: {
                        HStack(spacing: 6) {
                            GitHubMarkView(size: 13)
                            Text("GitHub")
                        }
                        .font(.system(size: 12, weight: .medium))
                    }
                    .buttonStyle(DevDockSecondaryButtonStyle(compact: true))
                    AboutExternalLink(title: "Releases", systemImage: "shippingbox", urlString: SharedAppCopy.shared.app.links.releases)
                    AboutExternalLink(title: "Report Issue", systemImage: "exclamationmark.bubble", urlString: SharedAppCopy.shared.app.links.issues)
                }

                HStack(spacing: 12) {
                    Link(destination: DevDockLegalLinks.privacy) {
                        HStack(spacing: 4) {
                            Text("Privacy Policy")
                            Image(systemName: "arrow.up.right")
                                .font(.system(size: 9.5, weight: .semibold))
                        }
                    }
                    .foregroundStyle(.secondary)

                    Text("•")
                        .foregroundStyle(.tertiary)

                    Link(destination: DevDockLegalLinks.terms) {
                        HStack(spacing: 4) {
                            Text("Terms & Licenses")
                            Image(systemName: "arrow.up.right")
                                .font(.system(size: 9.5, weight: .semibold))
                        }
                    }
                    .foregroundStyle(.secondary)
                }
                .font(.system(size: 12, weight: .medium))
                .padding(.top, 2)

                Text(SharedAppCopy.shared.app.copyright)
                    .font(.system(size: 11.5))
                    .foregroundStyle(.secondary)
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
                    .foregroundStyle(.primary)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .devDockGlass(
                        in: Capsule(style: .continuous),
                        interactive: true,
                        fallbackFill: Color.primary.opacity(0.06),
                        fallbackBorder: Color.primary.opacity(0.10)
                    )
            }
            .buttonStyle(.plain)
        }
    }
}
