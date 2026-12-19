import AppKit
import DevDockCore
import DevDockReadKit
import SwiftUI

struct AIMCPSettingsSection: View {
    let store: DevDockStore

    @State private var isReadEnabled = false
    @State private var isWriteEnabled = false
    @State private var showEnableConfirmSheet = false
    @State private var showWriteEnableConfirmSheet = false
    @State private var symlinkStatus = MCPHelperManager.refreshStableSymlink()
    @State private var selfCheckResult: MCPSelfCheckResult? = nil
    @State private var isRunningSelfCheck = false
    @State private var clientStates: [MCPClientID: MCPClientConnectionState] = [:]
    @State private var pendingPreview: MCPConfigPreview? = nil
    @State private var actionFeedback: String? = nil
    @State private var actionIsError = false
    @State private var activityEntries: [MCPActivityEntry] = []
    @State private var showClearActivityConfirm = false
    @State private var copiedTag: String? = nil

    private var stablePath: String {
        symlinkStatus.stablePath
    }

    private var canWriteConfigs: Bool {
        symlinkStatus.locationStatus.isStable && symlinkStatus.helperExecutable
    }

    var body: some View {
        VStack(alignment: .leading, spacing: DevDockMetrics.sectionSpacing) {
            mainSettingsCard
            clientsCard
            recentActivityCard
        }
        .onAppear {
            loadAllState()
        }
        .sheet(isPresented: $showEnableConfirmSheet) {
            enableConfirmationSheet
        }
        .sheet(isPresented: $showWriteEnableConfirmSheet) {
            writeEnableConfirmationSheet
        }
        .sheet(item: Binding(
            get: { pendingPreview.map { PreviewSheetItem(preview: $0) } },
            set: { item in pendingPreview = item?.preview }
        )) { item in
            configPreviewSheet(item.preview)
        }
        .alert("Clear AI activity log?", isPresented: $showClearActivityConfirm) {
            Button("Cancel", role: .cancel) {}
            Button("Clear activity", role: .destructive) {
                clearActivityLog()
            }
        } message: {
            Text("This deletes the local mcp-activity.log file from your Mac.")
        }
    }

    // MARK: - Main Card

    private var mainSettingsCard: some View {
        SurfaceCard(padding: 18, topAccentColor: .teal) {
            VStack(alignment: .leading, spacing: 14) {
                HStack(alignment: .center, spacing: 12) {
                    SectionHeader(title: "AI Apps (MCP)", systemImage: "point.3.connected.trianglepath.dotted", color: .teal)
                    Spacer()
                    Toggle(
                        "Allow AI apps to read DevDock data",
                        isOn: Binding(
                            get: { isReadEnabled },
                            set: { newValue in
                                if newValue {
                                    showEnableConfirmSheet = true
                                } else {
                                    setReadAccessEnabled(false)
                                }
                            }
                        )
                    )
                    .toggleStyle(.switch)
                    .labelsHidden()
                    .help("Allow local AI apps to read DevDock workspace data via devdock-mcp")
                }

                VStack(alignment: .leading, spacing: 4) {
                    Text("Allow AI apps to read DevDock data")
                        .font(.system(size: 13.5, weight: .medium))
                    Text("Optional read-only access for local MCP clients over stdio. Off by default. DevDock sends nothing anywhere; cloud AI apps may send results they request to their own servers (use LM Studio to stay offline).")
                        .font(.system(size: 11.5))
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }

                Divider()

                HStack(alignment: .center, spacing: 12) {
                    VStack(alignment: .leading, spacing: 3) {
                        HStack(spacing: 6) {
                            Text("Allow AI apps to make changes")
                                .font(.system(size: 13.5, weight: .medium))
                            if isWriteEnabled && isReadEnabled {
                                StatusPill(
                                    title: MCPWriteServerController.shared.isRunning ? "Socket active" : "Stopped",
                                    systemImage: MCPWriteServerController.shared.isRunning ? "bolt.circle.fill" : "pause.circle",
                                    color: MCPWriteServerController.shared.isRunning ? .orange : .secondary
                                )
                            }
                        }
                        Text("Separate opt-in toggle (default off). Allows opening projects, adding notes, and toggling checklist items through the running DevDock app. No delete tools exist.")
                            .font(.system(size: 11.5))
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer()
                    Toggle(
                        "Allow AI apps to make changes",
                        isOn: Binding(
                            get: { isWriteEnabled },
                            set: { newValue in
                                if newValue {
                                    showWriteEnableConfirmSheet = true
                                } else {
                                    setWriteAccessEnabled(false)
                                }
                            }
                        )
                    )
                    .toggleStyle(.switch)
                    .labelsHidden()
                    .disabled(!isReadEnabled)
                    .help("Allow connected AI apps to open projects, add notes, and toggle checklist items")
                }

                if let unstableMsg = symlinkStatus.locationStatus.unstableMessage {
                    HStack(spacing: 8) {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .foregroundStyle(.orange)
                        Text(unstableMsg)
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(.primary)
                    }
                    .padding(10)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color.orange.opacity(0.12), in: RoundedRectangle(cornerRadius: 8))
                }

                Divider()

                // Status rows
                VStack(alignment: .leading, spacing: 8) {
                    statusRow(
                        title: "Helper found and executable",
                        ok: symlinkStatus.helperExists && symlinkStatus.helperExecutable,
                        okLabel: "Ready",
                        failLabel: symlinkStatus.helperExists ? "Not executable" : "Missing"
                    )
                    statusRow(
                        title: "App location",
                        ok: symlinkStatus.locationStatus.isStable,
                        okLabel: "OK",
                        failLabel: "Move to Applications"
                    )
                    HStack {
                        Text("Database schema")
                            .font(.system(size: 12.5))
                            .foregroundStyle(.secondary)
                        Spacer()
                        if let selfCheckResult {
                            StatusPill(
                                title: selfCheckResult.succeeded ? "OK" : "Check failed",
                                systemImage: selfCheckResult.succeeded ? "checkmark.circle.fill" : "xmark.circle.fill",
                                color: selfCheckResult.succeeded ? .green : .red
                            )
                        } else {
                            StatusPill(title: "Not checked", systemImage: "questionmark.circle", color: .secondary)
                        }
                        Button(isRunningSelfCheck ? "Checking…" : "Run self-check") {
                            runSelfCheck()
                        }
                        .buttonStyle(DevDockSecondaryButtonStyle(compact: true))
                        .disabled(isRunningSelfCheck || !symlinkStatus.helperExecutable)
                    }

                    if let selfCheckResult {
                        Text(selfCheckResult.output)
                            .font(.system(size: 11, design: .monospaced))
                            .foregroundStyle(selfCheckResult.succeeded ? Color.secondary : Color.red)
                            .textSelection(.enabled)
                            .padding(8)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(Color.primary.opacity(0.04), in: RoundedRectangle(cornerRadius: 6))
                    }
                }

                Divider()

                // Helper path & Copy config
                VStack(alignment: .leading, spacing: 6) {
                    Text("Helper path")
                        .font(.system(size: 12.5, weight: .medium))
                    HStack(spacing: 8) {
                        Text(stablePath)
                            .font(.system(size: 11.5, design: .monospaced))
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                            .truncationMode(.middle)
                            .textSelection(.enabled)
                        Spacer()
                        Button(copiedTag == "path" ? "Copied" : "Copy") {
                            copyToClipboard(stablePath, tag: "path")
                        }
                        .buttonStyle(DevDockSecondaryButtonStyle(compact: true))
                        .disabled(!symlinkStatus.locationStatus.isStable)

                        Button(copiedTag == "config" ? "Copied config" : "Copy config") {
                            copyToClipboard(MCPConfigMerger.genericConfigJSON(commandPath: stablePath), tag: "config")
                        }
                        .buttonStyle(DevDockSecondaryButtonStyle(compact: true))
                        .disabled(!symlinkStatus.locationStatus.isStable)
                    }
                }

                if let actionFeedback {
                    HStack(spacing: 6) {
                        Image(systemName: actionIsError ? "exclamationmark.circle.fill" : "checkmark.circle.fill")
                            .foregroundStyle(actionIsError ? .red : .green)
                        Text(actionFeedback)
                            .font(.system(size: 11.5))
                            .foregroundStyle(actionIsError ? Color.red : Color.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
        }
    }

    // MARK: - Per-Client Connect Card

    private var clientsCard: some View {
        SurfaceCard(padding: 18) {
            VStack(alignment: .leading, spacing: 12) {
                SectionHeader(title: "Connect AI Apps", systemImage: "square.stack.3d.up.fill", color: .blue)
                Text("Preview exact changes before DevDock edits any client config file. Existing servers are preserved and a timestamped backup is created first.")
                    .font(.system(size: 11.5))
                    .foregroundStyle(.secondary)

                ForEach(MCPClientSpec.all) { spec in
                    Divider()
                    clientRow(spec)
                }
            }
        }
    }

    private func clientRow(_ spec: MCPClientSpec) -> some View {
        let state = clientStates[spec.id] ?? (spec.supportsDirectConnect ? .disconnected : .copyOnly)
        return VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 10) {
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 6) {
                        Text(spec.displayName)
                            .font(.system(size: 13.5, weight: .medium))
                        if spec.isLocalOfflineFriendly {
                            StatusPill(title: "Local", systemImage: "lock.fill", color: .green)
                        }
                    }
                    if let rel = spec.configRelativePath {
                        Text("~/\(rel)")
                            .font(.system(size: 11, design: .monospaced))
                            .foregroundStyle(.secondary)
                    } else {
                        Text("Copy the CLI command below to add DevDock in Claude Code.")
                            .font(.system(size: 11))
                            .foregroundStyle(.secondary)
                    }
                }

                Spacer()

                if spec.supportsDirectConnect {
                    connectionBadge(state)

                    switch state {
                    case .connected:
                        Button("Disconnect") {
                            prepareDisconnectPreview(spec)
                        }
                        .buttonStyle(DevDockSecondaryButtonStyle(compact: true))
                        .disabled(!canWriteConfigs)
                    case .differentPath:
                        Button("Update") {
                            prepareConnectPreview(spec)
                        }
                        .buttonStyle(DevDockPrimaryButtonStyle(compact: true))
                        .disabled(!canWriteConfigs)
                        Button("Disconnect") {
                            prepareDisconnectPreview(spec)
                        }
                        .buttonStyle(DevDockSecondaryButtonStyle(compact: true))
                        .disabled(!canWriteConfigs)
                    case .disconnected:
                        Button("Connect") {
                            prepareConnectPreview(spec)
                        }
                        .buttonStyle(DevDockPrimaryButtonStyle(compact: true))
                        .disabled(!canWriteConfigs)
                    case .invalidJSON:
                        Button(copiedTag == spec.id.rawValue ? "Copied config" : "Copy config") {
                            copyToClipboard(MCPConfigMerger.configJSON(for: spec, commandPath: stablePath), tag: spec.id.rawValue)
                        }
                        .buttonStyle(DevDockSecondaryButtonStyle(compact: true))
                        .disabled(!symlinkStatus.locationStatus.isStable)
                    case .copyOnly:
                        EmptyView()
                    }
                } else {
                    let cmd = spec.claudeCodeAddCommand(commandPath: stablePath)
                    Button(copiedTag == spec.id.rawValue ? "Copied" : "Copy command") {
                        copyToClipboard(cmd, tag: spec.id.rawValue)
                    }
                    .buttonStyle(DevDockSecondaryButtonStyle(compact: true))
                    .disabled(!symlinkStatus.locationStatus.isStable)
                }
            }

            if !spec.supportsDirectConnect {
                Text(spec.claudeCodeAddCommand(commandPath: stablePath))
                    .font(.system(size: 10.5, design: .monospaced))
                    .foregroundStyle(.secondary)
                    .textSelection(.enabled)
                    .padding(6)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color.primary.opacity(0.04), in: RoundedRectangle(cornerRadius: 6))
            }

            if case .invalidJSON(let message) = state {
                Text(message)
                    .font(.system(size: 11))
                    .foregroundStyle(.red)
            }
        }
    }

    private func connectionBadge(_ state: MCPClientConnectionState) -> some View {
        switch state {
        case .connected:
            return StatusPill(title: "Connected", systemImage: "checkmark.circle.fill", color: .green)
        case .differentPath:
            return StatusPill(title: "Path changed", systemImage: "arrow.triangle.2.circlepath", color: .orange)
        case .invalidJSON:
            return StatusPill(title: "Invalid JSON", systemImage: "exclamationmark.triangle.fill", color: .red)
        case .disconnected, .copyOnly:
            return StatusPill(title: "Not connected", systemImage: "circle", color: .secondary)
        }
    }

    // MARK: - Recent Activity Card

    private var recentActivityCard: some View {
        SurfaceCard(padding: 18) {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    SectionHeader(title: "Recent AI activity", systemImage: "clock.arrow.circlepath", color: .purple)
                    Spacer()
                    Button("Refresh") {
                        activityEntries = MCPActivityLog.readRecent(limit: 50)
                    }
                    .buttonStyle(DevDockSecondaryButtonStyle(compact: true))
                    Button("Clear activity") {
                        showClearActivityConfirm = true
                    }
                    .buttonStyle(DevDockSecondaryButtonStyle(compact: true))
                    .disabled(activityEntries.isEmpty)
                }

                Text("Local log of tool name, client, time, outcome, and result count only. No note contents, queries, or paths are recorded.")
                    .font(.system(size: 11.5))
                    .foregroundStyle(.secondary)

                if activityEntries.isEmpty {
                    Text("No AI app has accessed DevDock yet.")
                        .font(.system(size: 12.5))
                        .foregroundStyle(.secondary)
                        .padding(.vertical, 8)
                } else {
                    VStack(spacing: 6) {
                        ForEach(Array(activityEntries.enumerated()), id: \.offset) { _, entry in
                            HStack(spacing: 10) {
                                Text(entry.ts)
                                    .font(.system(size: 10.5, design: .monospaced))
                                    .foregroundStyle(.secondary)
                                    .frame(width: 148, alignment: .leading)
                                Text(entry.client)
                                    .font(.system(size: 11.5))
                                    .lineLimit(1)
                                    .frame(maxWidth: 140, alignment: .leading)
                                Text(entry.tool)
                                    .font(.system(size: 11.5, weight: .medium, design: .monospaced))
                                    .lineLimit(1)
                                Spacer()
                                if let count = entry.resultCount {
                                    Text("\(count)")
                                        .font(.system(size: 11, design: .monospaced))
                                        .foregroundStyle(.secondary)
                                }
                                StatusPill(
                                    title: entry.outcome.rawValue,
                                    systemImage: entry.outcome == .ok ? "checkmark.circle.fill" : (entry.outcome == .disabled ? "lock.fill" : "xmark.circle.fill"),
                                    color: entry.outcome == .ok ? .green : (entry.outcome == .disabled ? .orange : .red)
                                )
                            }
                            .padding(.vertical, 2)
                        }
                    }
                }
            }
        }
    }

    // MARK: - Sheets

    private var enableConfirmationSheet: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 10) {
                Image(systemName: "hand.raised.fill")
                    .font(.system(size: 20))
                    .foregroundStyle(.teal)
                Text("Allow AI apps to read DevDock data?")
                    .font(.system(size: 16, weight: .semibold))
            }

            VStack(alignment: .leading, spacing: 10) {
                bullet("DevDock itself sends nothing anywhere, and the MCP helper makes no network connections.")
                bullet("Connected AI apps can read your project names, paths, notes, links, deployment URLs, and git status. They never receive tokens or credentials.")
                bullet("Cloud AI apps (Claude, ChatGPT, Cursor, etc.) may send what they read to their own servers. To keep everything on your Mac, use a local model such as LM Studio.")
                bullet("You can turn this off at any time; it takes effect on the next request.")
            }

            Divider()

            HStack {
                Spacer()
                Button("Cancel") {
                    showEnableConfirmSheet = false
                }
                .buttonStyle(DevDockSecondaryButtonStyle())
                Button("Enable") {
                    setReadAccessEnabled(true)
                    showEnableConfirmSheet = false
                }
                .buttonStyle(DevDockPrimaryButtonStyle())
            }
        }
        .padding(22)
        .frame(width: 480)
    }

    private var writeEnableConfirmationSheet: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 10) {
                Image(systemName: "pencil.and.outline")
                    .font(.system(size: 20))
                    .foregroundStyle(.orange)
                Text("Allow AI apps to make changes?")
                    .font(.system(size: 16, weight: .semibold))
            }

            VStack(alignment: .leading, spacing: 10) {
                bullet("Enables 3 write tools: open_project (launches a project in your IDE), add_note (creates a new note), and toggle_checklist_item (checks or unchecks an existing checklist item).")
                bullet("Delete tools are never exposed — AI apps cannot delete projects, notes, or files.")
                bullet("Changes go through a local Unix domain socket (permissions 0600, same user only) hosted by the running DevDock app so there is a single database writer.")
                bullet("If DevDock is quit, write calls are rejected. You can turn this switch off at any time; it takes effect immediately.")
            }

            Divider()

            HStack {
                Spacer()
                Button("Cancel") {
                    showWriteEnableConfirmSheet = false
                }
                .buttonStyle(DevDockSecondaryButtonStyle())
                Button("Enable changes") {
                    setWriteAccessEnabled(true)
                    showWriteEnableConfirmSheet = false
                }
                .buttonStyle(DevDockPrimaryButtonStyle())
            }
        }
        .padding(22)
        .frame(width: 480)
    }

    private func configPreviewSheet(_ preview: MCPConfigPreview) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(preview.isDisconnect ? "Disconnect \(preview.client.displayName)" : "Connect \(preview.client.displayName)")
                .font(.system(size: 16, weight: .semibold))
            Text(preview.configURL.path)
                .font(.system(size: 11, design: .monospaced))
                .foregroundStyle(.secondary)
                .textSelection(.enabled)

            if let backupPath = preview.backupPath {
                Text("A backup will be saved first at \(backupPath).")
                    .font(.system(size: 11.5))
                    .foregroundStyle(.secondary)
            }

            HStack(alignment: .top, spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Current")
                        .font(.system(size: 11.5, weight: .semibold))
                    ScrollView {
                        Text(preview.existingJSON)
                            .font(.system(size: 10.5, design: .monospaced))
                            .textSelection(.enabled)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(8)
                    }
                    .background(Color.primary.opacity(0.04), in: RoundedRectangle(cornerRadius: 6))
                }
                VStack(alignment: .leading, spacing: 4) {
                    Text("After change")
                        .font(.system(size: 11.5, weight: .semibold))
                    ScrollView {
                        Text(preview.proposedJSON)
                            .font(.system(size: 10.5, design: .monospaced))
                            .textSelection(.enabled)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(8)
                    }
                    .background(Color.teal.opacity(0.08), in: RoundedRectangle(cornerRadius: 6))
                }
            }
            .frame(height: 220)

            HStack {
                Spacer()
                Button("Cancel") {
                    pendingPreview = nil
                }
                .buttonStyle(DevDockSecondaryButtonStyle())
                Button(preview.isDisconnect ? "Confirm Disconnect" : "Confirm & Write") {
                    applyPreview(preview)
                }
                .buttonStyle(DevDockPrimaryButtonStyle())
                .disabled(!preview.hasChanges)
            }
        }
        .padding(22)
        .frame(width: 680)
    }

    private func statusRow(title: String, ok: Bool, okLabel: String, failLabel: String) -> some View {
        HStack {
            Text(title)
                .font(.system(size: 12.5))
                .foregroundStyle(.secondary)
            Spacer()
            StatusPill(
                title: ok ? okLabel : failLabel,
                systemImage: ok ? "checkmark.circle.fill" : "exclamationmark.triangle.fill",
                color: ok ? .green : .orange
            )
        }
    }

    private func bullet(_ text: String) -> some View {
        HStack(alignment: .top, spacing: 8) {
            Text("•")
                .font(.system(size: 13, weight: .bold))
                .foregroundStyle(.teal)
            Text(text)
                .font(.system(size: 12.5))
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    // MARK: - Actions

    private func loadAllState() {
        isReadEnabled = (try? store.database.getSetting(forKey: ReadOnlyDatabaseReader.consentSettingKey)) == "true"
        isWriteEnabled = (try? store.database.getSetting(forKey: ReadOnlyDatabaseReader.writeConsentSettingKey)) == "true"
        MCPWriteServerController.shared.sync(with: store)
        symlinkStatus = MCPHelperManager.refreshStableSymlink()
        refreshClientStates()
        activityEntries = MCPActivityLog.readRecent(limit: 50)
    }

    private func refreshClientStates() {
        var next: [MCPClientID: MCPClientConnectionState] = [:]
        for spec in MCPClientSpec.all {
            next[spec.id] = MCPConfigMerger.connectionState(for: spec, commandPath: stablePath)
        }
        clientStates = next
    }

    private func setReadAccessEnabled(_ enabled: Bool) {
        do {
            try store.database.setSetting(enabled ? "true" : "false", forKey: ReadOnlyDatabaseReader.consentSettingKey)
            isReadEnabled = enabled
            MCPWriteServerController.shared.sync(with: store)
            actionIsError = false
            actionFeedback = enabled ? "Read-only MCP access enabled." : "MCP access disabled. Takes effect on the next request."
        } catch {
            actionIsError = true
            actionFeedback = "Failed to save MCP setting: \(error.localizedDescription)"
        }
    }

    private func setWriteAccessEnabled(_ enabled: Bool) {
        do {
            try store.database.setSetting(enabled ? "true" : "false", forKey: ReadOnlyDatabaseReader.writeConsentSettingKey)
            isWriteEnabled = enabled
            MCPWriteServerController.shared.sync(with: store)
            actionIsError = false
            actionFeedback = enabled ? "MCP write access enabled (socket active while DevDock runs)." : "MCP write access disabled. Takes effect immediately."
        } catch {
            actionIsError = true
            actionFeedback = "Failed to save MCP write setting: \(error.localizedDescription)"
        }
    }

    private func runSelfCheck() {
        isRunningSelfCheck = true
        let path = stablePath
        Task {
            let result = await MCPHelperManager.runSelfCheck(helperPath: path)
            selfCheckResult = result
            isRunningSelfCheck = false
        }
    }

    private func prepareConnectPreview(_ spec: MCPClientSpec) {
        do {
            pendingPreview = try MCPConfigMerger.previewConnect(client: spec, commandPath: stablePath)
            actionFeedback = nil
        } catch {
            actionIsError = true
            actionFeedback = error.localizedDescription
        }
    }

    private func prepareDisconnectPreview(_ spec: MCPClientSpec) {
        do {
            pendingPreview = try MCPConfigMerger.previewDisconnect(client: spec)
            actionFeedback = nil
        } catch {
            actionIsError = true
            actionFeedback = error.localizedDescription
        }
    }

    private func applyPreview(_ preview: MCPConfigPreview) {
        do {
            let backup = try MCPConfigMerger.apply(preview)
            pendingPreview = nil
            refreshClientStates()
            actionIsError = false
            if let backup {
                actionFeedback = "Updated \(preview.client.displayName) config (backup saved to \(backup.lastPathComponent))."
            } else {
                actionFeedback = "Updated \(preview.client.displayName) config."
            }
        } catch {
            pendingPreview = nil
            actionIsError = true
            actionFeedback = error.localizedDescription
        }
    }

    private func clearActivityLog() {
        do {
            try MCPActivityLog.clear()
            activityEntries = []
            actionIsError = false
            actionFeedback = "Cleared AI activity log."
        } catch {
            actionIsError = true
            actionFeedback = "Failed to clear activity log: \(error.localizedDescription)"
        }
    }

    private func copyToClipboard(_ text: String, tag: String) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
        copiedTag = tag
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(1.5))
            if copiedTag == tag {
                copiedTag = nil
            }
        }
    }
}

private struct PreviewSheetItem: Identifiable {
    let id = UUID()
    let preview: MCPConfigPreview
}
