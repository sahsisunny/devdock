import AppKit
import DevDockCore
import SwiftUI

enum AppInstallerService {
    static var currentBundleURL: URL {
        Bundle.main.bundleURL
    }

    static var isRunningFromApplications: Bool {
        let path = currentBundleURL.path
        let userApps = NSHomeDirectory() + "/Applications/"
        return path.hasPrefix("/Applications/") || path.hasPrefix(userApps)
    }

    static var isRunningFromDiskImageOrDownloads: Bool {
        let path = currentBundleURL.path
        return path.hasPrefix("/Volumes/") || path.contains("/Downloads/")
    }

    static func installToApplications() async throws -> URL {
        let sourceURL = currentBundleURL
        let destinationURL = URL(fileURLWithPath: "/Applications/DevDock.app")

        return try await Task.detached(priority: .userInitiated) {
            let fm = FileManager.default
            if fm.fileExists(atPath: destinationURL.path) {
                try fm.removeItem(at: destinationURL)
            }
            try fm.copyItem(at: sourceURL, to: destinationURL)

            // Clear quarantine flag if present so relaunch is smooth
            let xattr = Process()
            xattr.executableURL = URL(fileURLWithPath: "/usr/bin/xattr")
            xattr.arguments = ["-cr", destinationURL.path]
            try? xattr.run()
            xattr.waitUntilExit()

            return destinationURL
        }.value
    }

    @MainActor
    static func relaunch(at appURL: URL) {
        let config = NSWorkspace.OpenConfiguration()
        config.createsNewApplicationInstance = true
        NSWorkspace.shared.openApplication(at: appURL, configuration: config) { _, _ in
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                NSApp.terminate(nil)
            }
        }
    }
}

struct InstallerView: View {
    let store: DevDockStore
    @Environment(\.dismiss) private var dismiss

    @State private var isInstalling = false
    @State private var installSuccess = false
    @State private var errorMessage: String? = nil

    private var appVersion: String {
        (Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String) ?? "1.0.0"
    }

    var body: some View {
        ZStack {
            LinearGradient(
                colors: [
                    Color.accentColor.opacity(0.10),
                    Color.indigo.opacity(0.06),
                    Color.clear
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .ignoresSafeArea()

            VStack(spacing: 22) {
                // Hero Header
                VStack(spacing: 12) {
                    if let appIcon = NSApp.applicationIconImage {
                        Image(nsImage: appIcon)
                            .resizable()
                            .aspectRatio(contentMode: .fit)
                            .frame(width: 76, height: 76)
                            .clipShape(RoundedRectangle(cornerRadius: 17, style: .continuous))
                            .shadow(color: Color.accentColor.opacity(0.28), radius: 16, y: 6)
                    } else {
                        IconBadge(systemImage: "terminal.fill", color: .accentColor, size: 72)
                    }

                    HStack(spacing: 8) {
                        Text("Install DevDock")
                            .font(.system(size: 24, weight: .bold, design: .rounded))
                        Text("v\(appVersion)")
                            .font(.system(size: 11, weight: .semibold, design: .monospaced))
                            .foregroundStyle(Color.accentColor)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(Color.accentColor.opacity(0.14), in: Capsule())
                    }

                    Text("Developer Workspace & Project Command Center for macOS")
                        .font(.system(size: 13))
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }

                // Responsive Environment Readiness Grid
                SurfaceCard(padding: 16, cornerRadius: DevDockMetrics.cardCornerRadius) {
                    VStack(alignment: .leading, spacing: 12) {
                        Text("Environment Check")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(.secondary)

                        LazyVGrid(columns: [GridItem(.adaptive(minimum: 200), spacing: 10)], spacing: 10) {
                            readinessRow(
                                icon: "app.badge.checkmark.fill",
                                color: AppInstallerService.isRunningFromApplications ? .green : .blue,
                                title: "Install Location",
                                detail: AppInstallerService.isRunningFromApplications ? "Already in /Applications" : "Ready for /Applications"
                            )
                            readinessRow(
                                icon: "hammer.fill",
                                color: .indigo,
                                title: "Detected IDEs",
                                detail: "\(store.installedIDEs.count) installed"
                            )
                            readinessRow(
                                icon: "person.badge.key.fill",
                                color: .teal,
                                title: "GitHub Accounts",
                                detail: store.connectedAccounts.isEmpty ? "None detected yet" : "\(store.connectedAccounts.count) connected"
                            )
                            readinessRow(
                                icon: "sparkles",
                                color: .purple,
                                title: "Apple Intelligence",
                                detail: ProjectSuggestionService.isAppleIntelligenceAvailable ? "On-device ready" : "Local heuristic"
                            )
                        }
                    }
                }

                if let errorMessage {
                    HStack(spacing: 8) {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .foregroundStyle(.orange)
                        Text(errorMessage)
                            .font(.system(size: 12))
                            .foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }

                if installSuccess {
                    HStack(spacing: 8) {
                        Image(systemName: "checkmark.circle.fill")
                            .foregroundStyle(.green)
                        Text("Installed to /Applications/DevDock.app. Launching…")
                            .font(.system(size: 12.5, weight: .semibold))
                    }
                }

                // Responsive Action Bar
                HStack(spacing: 10) {
                    Button(AppInstallerService.isRunningFromApplications ? "Close" : "Skip for Now") {
                        dismiss()
                    }
                    .buttonStyle(DevDockSecondaryButtonStyle())

                    Spacer()

                    if !AppInstallerService.isRunningFromApplications {
                        Button {
                            Task { await performInstall() }
                        } label: {
                            if isInstalling {
                                HStack(spacing: 6) {
                                    ProgressView().controlSize(.small)
                                    Text("Installing…")
                                }
                            } else {
                                Label("Install to Applications", systemImage: "arrow.down.app.fill")
                            }
                        }
                        .buttonStyle(DevDockPrimaryButtonStyle())
                        .disabled(isInstalling)
                    } else {
                        Button("Open DevDock") {
                            dismiss()
                        }
                        .buttonStyle(DevDockPrimaryButtonStyle())
                    }
                }
            }
            .padding(26)
        }
        .frame(minWidth: 460, idealWidth: 540, maxWidth: 620, minHeight: 410, idealHeight: 440)
    }

    @ViewBuilder
    private func readinessRow(icon: String, color: Color, title: String, detail: String) -> some View {
        HStack(spacing: 10) {
            IconBadge(systemImage: icon, color: color, size: 30)
            VStack(alignment: .leading, spacing: 1) {
                Text(title)
                    .font(.system(size: 12, weight: .semibold))
                Text(detail)
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            Spacer(minLength: 0)
        }
        .padding(8)
        .background(Color.primary.opacity(0.04), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
    }

    private func performInstall() async {
        isInstalling = true
        errorMessage = nil
        do {
            let installedURL = try await AppInstallerService.installToApplications()
            installSuccess = true
            AppInstallerService.relaunch(at: installedURL)
        } catch {
            errorMessage = "Could not copy automatically (\(error.localizedDescription)). Drag DevDock.app to Applications."
        }
        isInstalling = false
    }
}
