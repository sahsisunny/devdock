import AppKit
import DevDockCore
import SwiftUI

struct UpdateSheetView: View {
    let store: DevDockStore
    @Environment(\.dismiss) private var dismiss

    private var isWorking: Bool {
        switch store.updateStatus {
        case .checking, .downloading, .verifying, .installing, .relaunching:
            return true
        default:
            return false
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            headerSection

            if let release = store.availableUpdate {
                releaseDetailsCard(release)
                statusProgressSection
                actionBar(for: release)
            } else {
                noUpdateSection
            }
        }
        .padding(24)
        .frame(width: 540)
        .dismissOnEscape()
        .background {
            LinearGradient(
                colors: [
                    Color.accentColor.opacity(0.08),
                    Color.blue.opacity(0.04),
                    Color.clear
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        }
    }

    @ViewBuilder
    private var headerSection: some View {
        HStack(spacing: 14) {
            if let appIcon = NSApp.applicationIconImage {
                Image(nsImage: appIcon)
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .frame(width: 56, height: 56)
                    .clipShape(RoundedRectangle(cornerRadius: 13, style: .continuous))
                    .shadow(color: Color.accentColor.opacity(0.24), radius: 10, y: 4)
            } else {
                IconBadge(systemImage: "arrow.down.circle.fill", color: .accentColor, size: 56)
            }

            VStack(alignment: .leading, spacing: 4) {
                if let release = store.availableUpdate {
                    HStack(spacing: 8) {
                        Text("Update Available")
                            .font(.system(size: 20, weight: .bold, design: .rounded))
                        Text("v\(store.currentAppVersion) → v\(release.version)")
                            .font(.system(size: 11, weight: .semibold, design: .monospaced))
                            .foregroundStyle(Color.accentColor)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(Color.accentColor.opacity(0.14), in: Capsule(style: .continuous))
                    }
                    Text(release.name)
                        .font(.system(size: 12.5))
                        .foregroundStyle(.secondary)
                } else {
                    Text("Software Update")
                        .font(.system(size: 20, weight: .bold, design: .rounded))
                    Text("Current version v\(store.currentAppVersion)")
                        .font(.system(size: 12.5))
                        .foregroundStyle(.secondary)
                }
            }

            Spacer(minLength: 0)
        }
    }

    @ViewBuilder
    private func releaseDetailsCard(_ release: AppReleaseInfo) -> some View {
        SurfaceCard(padding: 16, cornerRadius: DevDockMetrics.cardCornerRadius) {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 12) {
                    if let assetName = release.downloadAssetName {
                        Label(assetName, systemImage: "shippingbox.fill")
                            .font(.system(size: 11.5, design: .monospaced))
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                    Spacer()
                    if let sizeBytes = release.downloadSizeBytes, sizeBytes > 0 {
                        Text(ByteCountFormatter.string(fromByteCount: sizeBytes, countStyle: .file))
                            .font(.system(size: 11.5, weight: .medium))
                            .foregroundStyle(.secondary)
                    }
                    if release.checksumsURL != nil {
                        StatusPill(title: "SHA-256", systemImage: "checkmark.shield.fill", color: .green)
                    }
                }

                Divider().opacity(0.5)

                Text("What's New")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(.secondary)

                ScrollView {
                    FormattedReleaseNotesView(
                        notes: release.releaseNotes,
                        releaseTitle: release.name
                    )
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .frame(minHeight: 110, maxHeight: 210)
            }
        }
    }

    @ViewBuilder
    private var statusProgressSection: some View {
        switch store.updateStatus {
        case .downloading(let progress, let received, let total):
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text("Downloading update…")
                        .font(.system(size: 12, weight: .medium))
                    Spacer()
                    Text(downloadProgressLabel(received: received, total: total))
                        .font(.system(size: 11.5, design: .monospaced))
                        .foregroundStyle(.secondary)
                }
                if let progress {
                    ProgressView(value: progress)
                } else {
                    ProgressView()
                        .progressViewStyle(.linear)
                }
            }
        case .verifying:
            HStack(spacing: 8) {
                ProgressView().controlSize(.small)
                Text("Verifying SHA-256 checksum…")
                    .font(.system(size: 12, weight: .medium))
            }
        case .installing:
            HStack(spacing: 8) {
                ProgressView().controlSize(.small)
                Text("Extracting and preparing DevDock.app…")
                    .font(.system(size: 12, weight: .medium))
            }
        case .relaunching(let version):
            HStack(spacing: 8) {
                Image(systemName: "checkmark.circle.fill")
                    .foregroundStyle(.green)
                Text("Installing DevDock v\(version) and relaunching…")
                    .font(.system(size: 12.5, weight: .semibold))
            }
        case .openedExternalInstaller(let fileName):
            HStack(spacing: 8) {
                Image(systemName: "checkmark.circle.fill")
                    .foregroundStyle(.green)
                Text("Opened \(fileName). Drag DevDock to Applications to finish.")
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
            }
        case .error(let message):
            HStack(alignment: .top, spacing: 8) {
                Image(systemName: "exclamationmark.triangle.fill")
                    .foregroundStyle(.orange)
                Text(message)
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        default:
            EmptyView()
        }
    }

    @ViewBuilder
    private func actionBar(for release: AppReleaseInfo) -> some View {
        HStack(spacing: 10) {
            if !isWorking {
                Button("Skip This Version") {
                    store.skipAvailableUpdate()
                }
                .buttonStyle(DevDockSecondaryButtonStyle())
            }

            Link(destination: release.releasePageURL) {
                Label("Release Page", systemImage: "arrow.up.right.square")
            }
            .buttonStyle(DevDockSecondaryButtonStyle())

            Spacer()

            Button("Later") {
                dismiss()
            }
            .buttonStyle(DevDockSecondaryButtonStyle())
            .disabled(isWorking)

            if release.downloadURL != nil {
                Button {
                    Task { await store.downloadAndInstallAvailableUpdate() }
                } label: {
                    if isWorking {
                        HStack(spacing: 6) {
                            ProgressView().controlSize(.small)
                            Text("Updating…")
                        }
                    } else {
                        Label(
                            release.isZipInstaller ? "Download & Install" : "Download Installer",
                            systemImage: "arrow.down.app.fill"
                        )
                    }
                }
                .buttonStyle(DevDockPrimaryButtonStyle())
                .disabled(isWorking)
            }
        }
    }

    @ViewBuilder
    private var noUpdateSection: some View {
        SurfaceCard(padding: 16, cornerRadius: DevDockMetrics.cardCornerRadius) {
            HStack(spacing: 12) {
                switch store.updateStatus {
                case .checking:
                    ProgressView().controlSize(.small)
                    Text("Checking GitHub Releases for new versions…")
                        .font(.system(size: 13))
                case .upToDate(let current, _):
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(.green)
                        .font(.system(size: 18))
                    VStack(alignment: .leading, spacing: 2) {
                        Text("You're up to date!")
                            .font(.system(size: 13.5, weight: .semibold))
                        Text("DevDock v\(current) is the latest release.")
                            .font(.system(size: 12))
                            .foregroundStyle(.secondary)
                    }
                case .error(let msg):
                    Image(systemName: "exclamationmark.triangle.fill")
                        .foregroundStyle(.orange)
                        .font(.system(size: 18))
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Could not check for updates")
                            .font(.system(size: 13.5, weight: .semibold))
                        Text(msg)
                            .font(.system(size: 12))
                            .foregroundStyle(.secondary)
                    }
                default:
                    Image(systemName: "arrow.clockwise.circle")
                        .foregroundStyle(.secondary)
                        .font(.system(size: 18))
                    Text("Check GitHub Releases to see if a newer version of DevDock is available.")
                        .font(.system(size: 12.5))
                        .foregroundStyle(.secondary)
                }
                Spacer()
            }
        }

        HStack {
            Spacer()
            Button("Close") {
                dismiss()
            }
            .buttonStyle(DevDockSecondaryButtonStyle())

            Button {
                Task { await store.checkForUpdates(userInitiated: true) }
            } label: {
                Label("Check Again", systemImage: "arrow.clockwise")
            }
            .buttonStyle(DevDockPrimaryButtonStyle())
            .disabled(isWorking)
        }
    }

    private func downloadProgressLabel(received: Int64, total: Int64?) -> String {
        let recStr = ByteCountFormatter.string(fromByteCount: received, countStyle: .file)
        if let total, total > 0 {
            let totStr = ByteCountFormatter.string(fromByteCount: total, countStyle: .file)
            return "\(recStr) / \(totStr)"
        }
        return recStr
    }
}

struct SoftwareUpdatesSettingsCard: View {
    let store: DevDockStore

    private var isChecking: Bool {
        if case .checking = store.updateStatus { return true }
        return false
    }

    private var isInstalling: Bool {
        switch store.updateStatus {
        case .downloading, .verifying, .installing, .relaunching:
            return true
        default:
            return false
        }
    }

    var body: some View {
        SurfaceCard(padding: 18, topAccentColor: .accentColor) {
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    SectionHeader(title: "Software Updates", systemImage: "arrow.down.circle.fill", color: .accentColor)
                    Spacer()
                    Text("v\(store.currentAppVersion)")
                        .font(.system(size: 11, weight: .semibold, design: .monospaced))
                        .foregroundStyle(.secondary)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(Color.primary.opacity(0.06), in: Capsule(style: .continuous))
                }

                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(statusTitle)
                            .font(.system(size: 13.5, weight: .medium))
                        Text(statusSubtitle)
                            .font(.system(size: 11.5))
                            .foregroundStyle(.secondary)
                    }
                    Spacer()

                    if let update = store.availableUpdate {
                        Button {
                            store.showUpdateSheet = true
                        } label: {
                            Label("Install v\(update.version)", systemImage: "arrow.down.app.fill")
                        }
                        .buttonStyle(DevDockPrimaryButtonStyle())
                        .disabled(isInstalling)
                    } else {
                        Button {
                            Task { await store.checkForUpdates(userInitiated: true) }
                        } label: {
                            if isChecking {
                                HStack(spacing: 6) {
                                    ProgressView().controlSize(.small)
                                    Text("Checking…")
                                }
                            } else {
                                Label("Check for Updates", systemImage: "arrow.clockwise")
                            }
                        }
                        .buttonStyle(DevDockSecondaryButtonStyle())
                        .disabled(isChecking || isInstalling)
                    }
                }

                if case .downloading(let progress, _, _) = store.updateStatus {
                    if let progress {
                        ProgressView(value: progress)
                    } else {
                        ProgressView().progressViewStyle(.linear)
                    }
                }

                Divider()

                Toggle(isOn: Binding(
                    get: { store.autoCheckUpdates },
                    set: { store.setAutoCheckUpdates($0) }
                )) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Automatically check for updates")
                            .font(.system(size: 13, weight: .medium))
                        Text("Checks GitHub Releases in the background when DevDock starts.")
                            .font(.system(size: 11.5))
                            .foregroundStyle(.secondary)
                    }
                }
                .toggleStyle(.switch)
            }
        }
    }

    private var statusTitle: String {
        switch store.updateStatus {
        case .checking:
            return "Checking for updates…"
        case .available(let release):
            return "DevDock v\(release.version) is available"
        case .upToDate:
            return "DevDock is up to date"
        case .downloading:
            return "Downloading update…"
        case .verifying:
            return "Verifying update integrity…"
        case .installing:
            return "Installing update…"
        case .relaunching(let version):
            return "Relaunching into v\(version)…"
        case .openedExternalInstaller(let fileName):
            return "Opened \(fileName)"
        case .error:
            return "Update check failed"
        case .idle:
            if let update = store.availableUpdate {
                return "DevDock v\(update.version) is available"
            }
            return "Check for new releases"
        }
    }

    private var statusSubtitle: String {
        switch store.updateStatus {
        case .error(let msg):
            return msg
        case .available(let release):
            return release.name
        default:
            if let checked = store.lastUpdateCheckAt {
                let rel = RelativeDateTimeFormatter().localizedString(for: checked, relativeTo: Date())
                return "Last checked \(rel)"
            }
            return "Pulls official signed & checksummed builds from GitHub Releases."
        }
    }
}

private struct FormattedReleaseNotesView: View {
    let notes: String
    let releaseTitle: String

    private var blocks: [ReleaseNotesBlock] {
        AppUpdateService.parseReleaseNotes(notes, releaseTitle: releaseTitle)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if blocks.isEmpty {
                Text("Bug fixes, refinements, and performance improvements.")
                    .font(.system(size: 12.5))
                    .foregroundStyle(.secondary)
            } else {
                ForEach(Array(blocks.enumerated()), id: \.offset) { _, block in
                    switch block {
                    case .heading(let title):
                        Text(title)
                            .font(.system(size: 12.5, weight: .semibold))
                            .foregroundStyle(.primary)
                            .padding(.top, 4)
                    case .paragraph(let text):
                        inlineMarkdownText(text)
                            .font(.system(size: 12.5))
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    case .bullet(let text, let commitHash):
                        HStack(alignment: .firstTextBaseline, spacing: 7) {
                            Circle()
                                .fill(Color.accentColor)
                                .frame(width: 5, height: 5)
                                .offset(y: -2)
                            HStack(alignment: .firstTextBaseline, spacing: 6) {
                                inlineMarkdownText(text)
                                    .font(.system(size: 12.5))
                                    .foregroundStyle(.primary)
                                    .fixedSize(horizontal: false, vertical: true)
                                if let commitHash {
                                    Text(commitHash)
                                        .font(.system(size: 10.5, design: .monospaced))
                                        .foregroundStyle(.secondary)
                                        .padding(.horizontal, 5)
                                        .padding(.vertical, 1)
                                        .background(Color.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: DevDockMetrics.chipCornerRadius, style: .continuous))
                                }
                            }
                        }
                    }
                }
            }
        }
        .textSelection(.enabled)
    }

    private func inlineMarkdownText(_ raw: String) -> Text {
        if let attr = try? AttributedString(
            markdown: raw,
            options: .init(interpretedSyntax: .inlineOnlyPreservingWhitespace)
        ) {
            return Text(attr)
        }
        return Text(raw)
    }
}
