import AppKit
import DevDockCore
import SwiftUI

enum CommandCenterTab: String, CaseIterable, Identifiable {
    case overview = "Overview"
    case notes = "Notes"
    case deployments = "Deployments"
    case links = "Links & Resources"
    case settings = "Settings"

    var id: String { rawValue }

    var systemImage: String {
        switch self {
        case .overview: return "square.grid.2x2"
        case .notes: return "note.text"
        case .deployments: return "cloud"
        case .links: return "link"
        case .settings: return "gearshape"
        }
    }
}

enum DeploymentSheetMode: Identifiable {
    case create
    case prefill(DeploymentEnvironment)
    case edit(DeploymentEnvironment)

    var id: String {
        switch self {
        case .create: return "create"
        case .prefill(let dep): return "prefill-\(dep.id)"
        case .edit(let dep): return "edit-\(dep.id)"
        }
    }

    var existing: DeploymentEnvironment? {
        if case .edit(let dep) = self { return dep }
        return nil
    }

    var prefillDraft: DeploymentEnvironment? {
        if case .prefill(let dep) = self { return dep }
        return nil
    }
}

enum LinkSheetMode: Identifiable {
    case create
    case edit(ProjectLink)

    var id: String {
        switch self {
        case .create: return "create"
        case .edit(let link): return "edit-\(link.id)"
        }
    }

    var existing: ProjectLink? {
        if case .edit(let link) = self { return link }
        return nil
    }
}

struct ProjectCommandCenterView: View {
    let store: DevDockStore
    let project: Project
    let onBack: () -> Void
    let onDeleted: () -> Void

    @State private var selectedTab: CommandCenterTab = .overview
    @State private var showConnectRepoSheet = false
    @State private var deploymentSheetMode: DeploymentSheetMode? = nil
    @State private var linkSheetMode: LinkSheetMode? = nil

    // Editable settings state
    @State private var isEditingProjectSettings: Bool = false
    @State private var draftName: String = ""
    @State private var draftDescription: String = ""
    @State private var draftIcon: String = "cube.box.fill"
    @State private var draftWorkspaceId: String = ""
    @State private var draftCategoryId: String? = nil
    @State private var draftStatus: ProjectStatus = .idea
    @State private var draftDirectory: String = ""
    @State private var draftIdeId: String? = nil
    @State private var draftGitHubAccountId: String? = nil
    @State private var draftTagsText: String = ""
    @State private var draftLandingPageUrl: String = ""
    @State private var showDeleteConfirm = false
    @State private var isSuggestingDetails = false
    @State private var suggestionStatusNote: String? = nil
    @State private var aiBrief: AISummaryResult? = nil
    @State private var isGeneratingBrief = false
    @State private var checkingDeploymentIds: Set<String> = []
    @State private var deploymentEnvFilter = "All"
    @State private var linkTypeFilter: ProjectLinkType? = nil
    @State private var quickLinkURL = ""
    @State private var quickLinkTitle = ""
    @State private var cachedHeaderAccent: Color? = nil

    private var liveProject: Project {
        store.projects.first(where: { $0.id == project.id }) ?? project
    }

    private var workspace: Workspace? {
        store.workspaces.first(where: { $0.id == liveProject.workspaceId })
    }

    private var category: ProjectCategory? {
        store.categories.first(where: { $0.id == liveProject.categoryId })
    }

    private var ide: IDEConfiguration? {
        store.ideConfigurations.first(where: { $0.id == liveProject.ideId })
    }

    private var projectRepos: [ProjectRepository] {
        store.repositories(for: liveProject.id)
    }

    private var primaryRepo: ProjectRepository? {
        projectRepos.first(where: { $0.isPrimary }) ?? projectRepos.first
    }

    private var projectDeployments: [DeploymentEnvironment] {
        store.deployments(for: liveProject.id)
    }

    private var projectLinks: [ProjectLink] {
        store.links(for: liveProject.id)
    }

    private var projectPRs: [CachedPullRequest] {
        let repoIds = Set(projectRepos.map(\.id))
        return store.pullRequests.filter { repoIds.contains($0.repositoryId) }
    }

    private var projectIssues: [CachedIssue] {
        let repoIds = Set(projectRepos.map(\.id))
        return store.issues.filter { repoIds.contains($0.repositoryId) }
    }

    private var projectCommits: [CachedCommit] {
        let repoIds = Set(projectRepos.map(\.id))
        return store.commits.filter { repoIds.contains($0.repositoryId) }
    }

    private var isSyncingAnyRepo: Bool {
        projectRepos.contains { store.syncingRepositoryIds.contains($0.id) }
    }

    var body: some View {
        VStack(spacing: 0) {
            headerSection
            Divider()
            tabBar
            Divider()
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    switch selectedTab {
                    case .overview:
                        overviewTab
                    case .notes:
                        notesTab
                    case .deployments:
                        deploymentsTab
                    case .links:
                        linksTab
                    case .settings:
                        settingsTab
                    }
                }
                .padding(24)
            }
        }
        .task(id: liveProject.id) {
            syncDrafts()
            await store.refreshLocalGitStatus(for: liveProject)
        }
        .task(id: liveProject.icon) {
            refreshHeaderAccent()
        }
        .onChange(of: liveProject.icon) { _, _ in
            refreshHeaderAccent()
        }
        .onChange(of: liveProject.directory) { _, _ in
            Task { await store.refreshLocalGitStatus(for: liveProject) }
        }
        .task(id: "\(liveProject.id)-\(selectedTab == .deployments)-\(projectRepos.map(\.id).joined(separator: ","))") {
            if selectedTab == .deployments,
               !projectRepos.isEmpty,
               store.workflowRunsByProjectId[liveProject.id] == nil {
                await store.fetchWorkflowRuns(for: liveProject)
            }
        }
        .sheet(isPresented: $showConnectRepoSheet) {
            ConnectRepoSheet(store: store, project: liveProject)
        }
        .sheet(item: $deploymentSheetMode) { mode in
            DeploymentEditorSheet(
                store: store,
                projectId: liveProject.id,
                existing: mode.existing,
                prefill: mode.prefillDraft
            )
        }
        .sheet(item: $linkSheetMode) { mode in
            ProjectLinkEditorSheet(store: store, projectId: liveProject.id, existing: mode.existing)
        }
        .confirmationDialog(
            "Delete \(liveProject.name)?",
            isPresented: $showDeleteConfirm,
            titleVisibility: .visible
        ) {
            Button("Delete Project Metadata", role: .destructive) {
                try? store.deleteProject(liveProject)
                onDeleted()
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("This only removes the project record from DevDock. Your local folder and GitHub repositories will not be touched.")
        }
    }

    // MARK: - Header & Tab Bar

    private var headerAccentColor: Color {
        cachedHeaderAccent ?? workspace.map { Color(hex: $0.colorHex) } ?? .accentColor
    }

    private func refreshHeaderAccent() {
        guard liveProject.icon.hasPrefix("/") else {
            cachedHeaderAccent = nil
            return
        }
        let img = liveProject.icon.hasSuffix(".app")
            ? NSWorkspace.shared.icon(forFile: liveProject.icon)
            : NSImage(contentsOfFile: liveProject.icon)
        cachedHeaderAccent = img?.dominantAccentColor()
    }

    private func copyLocalPath() {
        guard let path = liveProject.directory, !path.isEmpty else { return }
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(path, forType: .string)
        store.lastBannerMessage = DevDockStore.BannerMessage(
            title: "Copied Path",
            detail: path.replacingOccurrences(of: NSHomeDirectory(), with: "~"),
            isError: false
        )
    }

    private var headerSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            // Subtle Breadcrumb Back Navigation
            HStack(spacing: 6) {
                Button(action: onBack) {
                    HStack(spacing: 4) {
                        Image(systemName: "chevron.left")
                            .font(.system(size: 10.5, weight: .bold))
                        Text("All Projects")
                            .font(.system(size: 11.5, weight: .medium))
                    }
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .devDockGlass(
                        in: Capsule(style: .continuous),
                        interactive: true,
                        fallbackFill: Color.primary.opacity(0.05),
                        fallbackBorder: Color.primary.opacity(0.08)
                    )
                }
                .buttonStyle(.plain)
                .help("Back to Projects")

                if let workspace {
                    Text("/")
                        .font(.system(size: 11))
                        .foregroundStyle(.tertiary)
                    Text(workspace.name)
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundStyle(Color(hex: workspace.colorHex))
                }

                Text("/")
                    .font(.system(size: 11))
                    .foregroundStyle(.tertiary)
                Text(liveProject.name)
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }

            HStack(spacing: 14) {
                IconBadge(
                    systemImage: liveProject.icon,
                    color: headerAccentColor,
                    size: 44
                )

                HStack(spacing: 8) {
                    Text(liveProject.name)
                        .font(.system(size: 21, weight: .bold, design: .rounded))
                        .lineLimit(1)

                    Button {
                        try? store.toggleFavorite(liveProject)
                    } label: {
                        Image(systemName: liveProject.isFavorite ? "star.fill" : "star")
                            .foregroundStyle(liveProject.isFavorite ? .yellow : .secondary)
                    }
                    .buttonStyle(.plain)
                    .help(liveProject.isFavorite ? "Remove from Favorites" : "Add to Favorites")

                    let resolvedStatus = store.resolvedStatus(for: liveProject)
                    StatusPill(
                        title: resolvedStatus.displayName,
                        systemImage: resolvedStatus.systemImage,
                        color: Color(hex: resolvedStatus.colorHex)
                    )
                }

                Spacer()

                HStack(spacing: 8) {
                    Menu {
                        if liveProject.hasConfiguredDirectory {
                            Button {
                                store.openProjectInFinder(liveProject)
                            } label: {
                                Label("Reveal in Finder", systemImage: "folder")
                            }

                            Button {
                                store.openProjectInTerminal(liveProject)
                            } label: {
                                Label("Open in Terminal", systemImage: "terminal")
                            }

                            if liveProject.ideId != nil {
                                Button {
                                    promptAndCreateShortcut(store: store, project: liveProject)
                                } label: {
                                    Label("Create Shortcut…", systemImage: "arrow.up.forward.app")
                                }
                            }
                        }

                        if let primaryRepo, let url = URL(string: primaryRepo.repositoryUrl) {
                            Button {
                                NSWorkspace.shared.open(url)
                            } label: {
                                Label("Open Repository on GitHub", systemImage: "arrow.up.right.square")
                            }
                        }

                        if liveProject.hasConfiguredDirectory {
                            Button {
                                copyLocalPath()
                            } label: {
                                Label("Copy Local Path", systemImage: "doc.on.doc")
                            }
                        }

                        Divider()

                        Button {
                            syncDrafts()
                            selectedTab = .settings
                            isEditingProjectSettings = true
                        } label: {
                            Label("Edit Project Settings", systemImage: "slider.horizontal.3")
                        }
                    } label: {
                        Image(systemName: "ellipsis")
                            .font(.system(size: 13.5, weight: .medium))
                            .foregroundStyle(.primary)
                            .frame(width: 34, height: 34)
                            .devDockGlass(
                                in: Capsule(style: .continuous),
                                interactive: true,
                                fallbackFill: Color.primary.opacity(0.06),
                                fallbackBorder: Color.primary.opacity(0.10)
                            )
                    }
                    .menuStyle(.borderlessButton)
                    .menuIndicator(.hidden)
                    .fixedSize()
                    .help("Project Actions")

                    let landingURL = store.resolvedLandingPageURL(for: liveProject)
                    Button {
                        if landingURL != nil {
                            store.openProjectLandingPage(liveProject)
                        } else {
                            syncDrafts()
                            selectedTab = .settings
                            isEditingProjectSettings = true
                        }
                    } label: {
                        Label("Landing Page", systemImage: "globe")
                    }
                    .buttonStyle(DevDockSecondaryButtonStyle())
                    .help(landingURL != nil ? "Open Landing Page (\(landingURL!.absoluteString))" : "Set Landing Page URL in Project Settings")

                    Button {
                        store.openProjectInIDE(liveProject)
                    } label: {
                        Label("Open Project", systemImage: "play.fill")
                    }
                    .buttonStyle(DevDockPrimaryButtonStyle())
                }
            }

            if liveProject.hasConfiguredDirectory && !liveProject.isDirectoryValid {
                HStack(spacing: 10) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .foregroundStyle(.orange)
                    Text("Local directory not found: \(liveProject.directory ?? "")")
                        .font(.system(size: 12, weight: .medium))
                    Spacer()
                    Button("Fix in Settings") {
                        selectedTab = .settings
                    }
                    .buttonStyle(DevDockSecondaryButtonStyle(compact: true))
                }
                .padding(10)
                .background(Color.orange.opacity(0.12), in: RoundedRectangle(cornerRadius: DevDockMetrics.controlCornerRadius, style: .continuous))
            }
        }
        .padding(.horizontal, 24)
        .padding(.vertical, 14)
        .background(
            ZStack(alignment: .topLeading) {
                Color.clear.background(.background)
                RadialGradient(
                    colors: [headerAccentColor.opacity(0.16), headerAccentColor.opacity(0.04), .clear],
                    center: UnitPoint(x: 0.08, y: 0.65),
                    startRadius: 6,
                    endRadius: 240
                )
            }
        )
    }

    private func badgeCount(for tab: CommandCenterTab) -> Int? {
        switch tab {
        case .notes:
            let count = store.notes(for: liveProject.id).count
            return count > 0 ? count : nil
        case .deployments: return projectDeployments.isEmpty ? nil : projectDeployments.count
        case .links: return projectLinks.isEmpty ? nil : projectLinks.count
        default: return nil
        }
    }

    private var tabBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 6) {
                ForEach(CommandCenterTab.allCases) { tab in
                    let isSelected = selectedTab == tab
                    Button {
                        selectedTab = tab
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: tab.systemImage)
                                .font(.system(size: 11.5, weight: .semibold))
                            Text(tab.rawValue)
                                .font(.system(size: 12.5, weight: isSelected ? .semibold : .medium))
                            if let count = badgeCount(for: tab) {
                                Text("\(count)")
                                    .font(.system(size: 10.5, weight: .bold))
                                    .padding(.horizontal, 5)
                                    .padding(.vertical, 1)
                                    .background(
                                        (isSelected ? Color.accentColor : Color.primary).opacity(0.14),
                                        in: Capsule(style: .continuous)
                                    )
                            }
                        }
                        .foregroundStyle(isSelected ? Color.primary : .secondary)
                        .padding(.horizontal, 12)
                        .frame(height: 30)
                        .modifier(CommandCenterTabPillStyle(isSelected: isSelected))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .padding(.horizontal, 24)
        .padding(.vertical, 8)
        .background(Color(nsColor: .controlBackgroundColor).opacity(0.6))
    }

    // MARK: - 1. Overview Tab

    private var overviewTab: some View {
        let trimmedDescription = liveProject.description.trimmingCharacters(in: .whitespacesAndNewlines)

        return VStack(alignment: .leading, spacing: 16) {
            // Compact Summary & Key Details
            SurfaceCard(padding: 16, cornerRadius: DevDockMetrics.cardCornerRadius) {
                VStack(alignment: .leading, spacing: 10) {
                    if !trimmedDescription.isEmpty {
                        Text(trimmedDescription)
                            .font(.system(size: 13.5))
                            .foregroundStyle(.primary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }

                    HStack(spacing: 10) {
                        if let workspace {
                            Label(workspace.name, systemImage: workspace.icon)
                                .font(.system(size: 11.5, weight: .medium))
                                .foregroundStyle(Color(hex: workspace.colorHex))
                                .padding(.horizontal, 8)
                                .padding(.vertical, 4)
                                .background(Color(hex: workspace.colorHex).opacity(0.12), in: Capsule(style: .continuous))
                        }

                        if let ide {
                            HStack(spacing: 5) {
                                IDEIconView(ide: ide, size: 14)
                                Text(ide.name)
                                    .font(.system(size: 11.5, weight: .medium))
                                    .foregroundStyle(.secondary)
                            }
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(Color.primary.opacity(0.05), in: Capsule(style: .continuous))
                        }

                        if liveProject.hasConfiguredDirectory, let dir = liveProject.directory {
                            HStack(spacing: 5) {
                                Image(systemName: "folder")
                                    .font(.system(size: 10.5))
                                    .foregroundStyle(.secondary)
                                Text(dir.replacingOccurrences(of: NSHomeDirectory(), with: "~"))
                                    .font(.system(size: 11, design: .monospaced))
                                    .foregroundStyle(.secondary)
                                    .lineLimit(1)
                                    .truncationMode(.middle)
                            }
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(Color.primary.opacity(0.05), in: Capsule(style: .continuous))
                        }

                        Spacer(minLength: 4)

                        Text("Opened \(liveProject.openCount)×  ·  \(liveProject.lastOpenedAt.map { "Last \($0.relativeFormatted)" } ?? "Never opened")")
                            .font(.system(size: 11.5))
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                }
            }

            // Local Git, Repository, Deployments & Pinned Resources (2x2 clean grid)
            LazyVGrid(
                columns: [
                    GridItem(.flexible(), spacing: 14, alignment: .top),
                    GridItem(.flexible(), spacing: 14, alignment: .top)
                ],
                spacing: 14
            ) {
                localGitCard
                primaryRepoSummaryCard
                deploymentsOverviewCard
                pinnedResourcesOverviewCard
            }

            // Apple Intelligence Project Brief
            SurfaceCard(padding: 16, cornerRadius: DevDockMetrics.cardCornerRadius, topAccentColor: .purple) {
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        SectionHeader(title: "Apple Intelligence Brief", systemImage: "sparkles", color: .purple)
                        Spacer()
                        Button {
                            Task {
                                isGeneratingBrief = true
                                aiBrief = await ProjectSuggestionService.summarizeProjectBrief(
                                    project: liveProject,
                                    gitStatus: store.localGitStatuses[liveProject.id],
                                    openPRs: projectPRs.filter { $0.state == "open" },
                                    openIssues: projectIssues.filter { $0.state == "open" },
                                    recentCommits: projectCommits
                                )
                                isGeneratingBrief = false
                            }
                        } label: {
                            if isGeneratingBrief {
                                ProgressView().controlSize(.small)
                            } else {
                                Label(aiBrief == nil ? "Summarize Project" : "Refresh Brief", systemImage: "sparkles")
                            }
                        }
                        .buttonStyle(DevDockSecondaryButtonStyle(compact: true))
                        .disabled(isGeneratingBrief)
                    }

                    if let aiBrief {
                        Text(aiBrief.summary)
                            .font(.system(size: 13))
                            .frame(maxWidth: .infinity, alignment: .leading)
                        if !aiBrief.highlights.isEmpty {
                            VStack(alignment: .leading, spacing: 4) {
                                ForEach(aiBrief.highlights, id: \.self) { point in
                                    Label(point, systemImage: "sparkle")
                                        .font(.system(size: 12))
                                        .foregroundStyle(.secondary)
                                }
                            }
                        }
                    } else {
                        Text("Generate an on-device summary combining your local Git status, repository activity, and notes.")
                            .font(.system(size: 12.5))
                            .foregroundStyle(.secondary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
            }
        }
    }

    // MARK: - 2. Notes Tab

    private var notesTab: some View {
        ProjectNotesView(store: store, project: liveProject)
    }

    private var deploymentsOverviewCard: some View {
        SurfaceCard(padding: 16, cornerRadius: DevDockMetrics.cardCornerRadius) {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    SectionHeader(title: "Deployments", systemImage: "cloud.fill", color: .blue)
                    Spacer()
                    Button("Manage") { selectedTab = .deployments }
                        .buttonStyle(.plain)
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(Color.accentColor)
                }

                if projectDeployments.isEmpty {
                    Text("No deployment environments configured yet.")
                        .font(.system(size: 12.5))
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                } else {
                    ForEach(projectDeployments.prefix(4)) { dep in
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(dep.name)
                                    .font(.system(size: 13, weight: .medium))
                                Text("\(dep.environmentType) • \(dep.provider)")
                                    .font(.system(size: 11))
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            StatusPill(title: dep.status.displayName, color: Color(hex: dep.status.colorHex))
                            if let url = URL(string: dep.url) {
                                Button {
                                    NSWorkspace.shared.open(url)
                                } label: {
                                    Image(systemName: "arrow.up.right.square")
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(.vertical, 3)
                    }
                }
                Spacer(minLength: 0)
            }
            .frame(maxWidth: .infinity, minHeight: 110, alignment: .topLeading)
        }
    }

    private var pinnedResourcesOverviewCard: some View {
        SurfaceCard(padding: 16, cornerRadius: DevDockMetrics.cardCornerRadius) {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    SectionHeader(title: "Pinned Resources", systemImage: "pin.fill", color: .orange)
                    Spacer()
                    Button("All Links") { selectedTab = .links }
                        .buttonStyle(.plain)
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(Color.accentColor)
                }

                let pinned = projectLinks.filter { $0.isPinned }
                let displayLinks = pinned.isEmpty ? Array(projectLinks.prefix(4)) : pinned

                if displayLinks.isEmpty {
                    Text("No project links saved yet.")
                        .font(.system(size: 12.5))
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                } else {
                    ForEach(displayLinks) { link in
                        HStack(spacing: 10) {
                            Image(systemName: link.icon)
                                .foregroundStyle(.secondary)
                                .frame(width: 20)
                            VStack(alignment: .leading, spacing: 1) {
                                Text(link.title)
                                    .font(.system(size: 13, weight: .medium))
                                Text(link.type.rawValue)
                                    .font(.system(size: 11))
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            if let url = URL(string: link.url) {
                                Button {
                                    NSWorkspace.shared.open(url)
                                } label: {
                                    Image(systemName: "arrow.up.right.square")
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(.vertical, 3)
                    }
                }
                Spacer(minLength: 0)
            }
            .frame(maxWidth: .infinity, minHeight: 110, alignment: .topLeading)
        }
    }

    private var localGitCard: some View {
        SurfaceCard(padding: 16, cornerRadius: DevDockMetrics.cardCornerRadius) {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    SectionHeader(title: "Local Git Status", systemImage: "arrow.branch", color: .teal)
                    Spacer()
                    Button {
                        Task { await store.refreshLocalGitStatus(for: liveProject) }
                    } label: {
                        Image(systemName: "arrow.clockwise")
                    }
                    .buttonStyle(.plain)
                }

                if !liveProject.hasConfiguredDirectory {
                    Text("No local directory configured. Add one in Settings to inspect local Git status.")
                        .font(.system(size: 12.5))
                        .foregroundStyle(.secondary)
                } else if let git = store.localGitStatuses[liveProject.id], git.isGitRepository {
                    HStack(spacing: 8) {
                        StatusPill(title: git.currentBranch ?? "HEAD", systemImage: "arrow.branch", color: .teal)
                        if git.aheadCount > 0 {
                            StatusPill(title: "↑\(git.aheadCount)", color: .blue)
                        }
                        if git.behindCount > 0 {
                            StatusPill(title: "↓\(git.behindCount)", color: .orange)
                        }
                        StatusPill(
                            title: git.isClean ? "Clean" : "Uncommitted Changes",
                            color: git.isClean ? .green : .orange
                        )
                    }

                    if !git.isClean {
                        HStack(spacing: 14) {
                            Label("\(git.stagedCount) staged", systemImage: "checkmark.circle")
                            Label("\(git.modifiedCount) modified", systemImage: "pencil.circle")
                            Label("\(git.untrackedCount) untracked", systemImage: "questionmark.circle")
                        }
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                    }

                    if let sha = git.latestCommitSha, let msg = git.latestCommitMessage {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Latest local commit: \(sha)")
                                .font(.system(size: 11, weight: .semibold, design: .monospaced))
                                .foregroundStyle(.secondary)
                            Text(msg)
                                .font(.system(size: 12.5))
                                .lineLimit(2)
                        }
                    }
                } else {
                    Text("Configured directory is not a Git repository (or could not be accessed).")
                        .font(.system(size: 12.5))
                        .foregroundStyle(.secondary)
                }
                Spacer(minLength: 0)
            }
            .frame(maxWidth: .infinity, minHeight: 125, alignment: .topLeading)
        }
    }

    private var primaryRepoSummaryCard: some View {
        SurfaceCard(padding: 16, cornerRadius: DevDockMetrics.cardCornerRadius) {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    SectionHeader(title: "GitHub Repository", systemImage: "chevron.left.forwardslash.chevron.right", color: .indigo)
                    Spacer()
                    if let primaryRepo {
                        Button {
                            Task { await store.syncRepository(primaryRepo) }
                        } label: {
                            if isSyncingAnyRepo {
                                ProgressView().controlSize(.small)
                            } else {
                                Image(systemName: "arrow.clockwise")
                            }
                        }
                        .buttonStyle(.plain)
                        .help("Sync Repository")

                        Menu {
                            if let url = URL(string: primaryRepo.repositoryUrl) {
                                Button {
                                    NSWorkspace.shared.open(url)
                                } label: {
                                    Label("Open on GitHub", systemImage: "arrow.up.right.square")
                                }
                            }
                            Button {
                                showConnectRepoSheet = true
                            } label: {
                                Label("Connect Another Repository…", systemImage: "plus")
                            }
                            if liveProject.hasConfiguredDirectory {
                                Button {
                                    Task {
                                        _ = try? await store.detectAndConnectLocalGitHubRepo(for: liveProject)
                                    }
                                } label: {
                                    Label("Detect from Local Git", systemImage: "arrow.branch")
                                }
                            }
                            Divider()
                            Button(role: .destructive) {
                                try? store.disconnectRepository(primaryRepo)
                            } label: {
                                Label("Disconnect Repository", systemImage: "trash")
                            }
                        } label: {
                            Image(systemName: "ellipsis.circle")
                                .foregroundStyle(.secondary)
                        }
                        .menuStyle(.borderlessButton)
                        .menuIndicator(.hidden)
                        .fixedSize()
                        .help("Repository Actions")
                    }
                }

                if let repo = primaryRepo {
                    let cache = store.repositoryCaches[repo.id]
                    HStack {
                        Text(repo.fullName)
                            .font(.system(size: 14, weight: .semibold))
                        if let cache {
                            StatusPill(title: cache.visibility.capitalized, color: .secondary)
                        }
                        Spacer()
                    }

                    if let cache {
                        HStack(spacing: 16) {
                            Label("\(cache.starsCount)", systemImage: "star.fill")
                            Label("\(cache.forksCount)", systemImage: "tuningfork")
                            Label("\(cache.openPullRequestsCount) PRs", systemImage: "arrow.triangle.pull")
                            Label("\(cache.openIssuesCount) Issues", systemImage: "exclamationmark.circle")
                        }
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)

                        SyncFreshnessView(lastSyncedAt: cache.lastSyncedAt, error: store.syncErrors[repo.id])
                    } else {
                        Text("Not synced yet. Click refresh to fetch metadata.")
                            .font(.system(size: 12))
                            .foregroundStyle(.secondary)
                    }
                } else {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("No GitHub repository connected to this project.")
                            .font(.system(size: 12.5))
                            .foregroundStyle(.secondary)
                        HStack(spacing: 8) {
                            Button("Connect Repository") {
                                showConnectRepoSheet = true
                            }
                            .buttonStyle(DevDockSecondaryButtonStyle(compact: true))
                            if liveProject.hasConfiguredDirectory {
                                Button("Detect from Local Git") {
                                    Task {
                                        _ = try? await store.detectAndConnectLocalGitHubRepo(for: liveProject)
                                    }
                                }
                                .buttonStyle(DevDockSecondaryButtonStyle(compact: true))
                            }
                        }
                    }
                }
                Spacer(minLength: 0)
            }
            .frame(maxWidth: .infinity, minHeight: 125, alignment: .topLeading)
        }
    }

    // MARK: - 3. Deployments Tab

    private var deploymentsTab: some View {
        let suggestedDeployments = ProjectResourceService.suggestDeployments(
            for: liveProject,
            category: category,
            repos: projectRepos,
            existingDeployments: projectDeployments
        )
        let localWorkflowFiles = ProjectResourceService.detectLocalWorkflowFiles(in: liveProject.directory)
        let workflowRuns = store.workflowRunsByProjectId[liveProject.id] ?? []
        let isLoadingWorkflows = store.loadingWorkflowProjectIds.contains(liveProject.id)
        let workflowError = store.workflowErrorsByProjectId[liveProject.id]

        let filteredDeployments = projectDeployments.filter {
            deploymentEnvFilter == "All" || $0.environmentType == deploymentEnvFilter
        }

        return VStack(alignment: .leading, spacing: 16) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Deployments, Stores & CI/CD")
                        .font(.system(size: 18, weight: .semibold))
                    Text("Track deployed URLs, App Store & Play Store listings, and live GitHub Actions runs.")
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                }
                Spacer()
                if !projectDeployments.isEmpty {
                    Button {
                        Task {
                            for dep in projectDeployments {
                                await checkDeployment(dep)
                            }
                        }
                    } label: {
                        Label("Check All", systemImage: "waveform.path.ecg")
                    }
                    .buttonStyle(DevDockSecondaryButtonStyle())
                }
                Button {
                    deploymentSheetMode = .create
                } label: {
                    Label("Add URL / Store", systemImage: "plus")
                }
                .buttonStyle(DevDockPrimaryButtonStyle())
            }

            // GitHub Actions Section
            if !projectRepos.isEmpty || !localWorkflowFiles.isEmpty {
                githubActionsSection(
                    workflowRuns: workflowRuns,
                    localWorkflowFiles: localWorkflowFiles,
                    isLoading: isLoadingWorkflows,
                    error: workflowError
                )
            }

            // Smart Suggestions (Deployed URLs, Play Store, App Store, GitHub Actions/Releases)
            if !suggestedDeployments.isEmpty {
                SurfaceCard(padding: 14) {
                    VStack(alignment: .leading, spacing: 10) {
                        Label("Suggested Deployments & Store Links", systemImage: "sparkles")
                            .font(.system(size: 12.5, weight: .semibold))
                            .foregroundStyle(.purple)

                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 8) {
                                ForEach(suggestedDeployments) { suggestion in
                                    Button {
                                        let draft = DeploymentEnvironment(
                                            projectId: liveProject.id,
                                            name: suggestion.name,
                                            environmentType: suggestion.environmentType,
                                            provider: suggestion.provider,
                                            url: suggestion.url,
                                            status: .configured
                                        )
                                        if suggestion.needsUserURL {
                                            deploymentSheetMode = .prefill(draft)
                                        } else {
                                            try? store.saveDeployment(draft)
                                        }
                                    } label: {
                                        HStack(spacing: 6) {
                                            Image(systemName: suggestion.needsUserURL ? "plus.circle" : "plus.circle.fill")
                                                .foregroundStyle(Color.accentColor)
                                            VStack(alignment: .leading, spacing: 1) {
                                                Text(suggestion.name)
                                                    .font(.system(size: 12, weight: .semibold))
                                                Text(suggestion.reason)
                                                    .font(.system(size: 10))
                                                    .foregroundStyle(.secondary)
                                            }
                                        }
                                        .padding(.horizontal, 10)
                                        .padding(.vertical, 6)
                                        .devDockGlass(
                                            in: RoundedRectangle(cornerRadius: DevDockMetrics.chipCornerRadius, style: .continuous),
                                            interactive: true,
                                            fallbackFill: Color.primary.opacity(0.05),
                                            fallbackBorder: Color.primary.opacity(0.08)
                                        )
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                        }
                    }
                }
            }

            if !projectDeployments.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(["All", "Production", "Staging", "Play Store", "App Store", "CI/CD", "Distribution", "Custom"], id: \.self) { env in
                            FilterChip(title: env, color: .accentColor, isSelected: deploymentEnvFilter == env) {
                                deploymentEnvFilter = env
                            }
                        }
                    }
                }
            }

            if filteredDeployments.isEmpty {
                SurfaceCard(padding: 32) {
                    ContentUnavailableView {
                        Label("No Deployments or Store Links Yet", systemImage: "cloud")
                    } description: {
                        Text("Add your deployed website/API URL, Google Play Store or App Store link, or pick a suggestion above.")
                    } actions: {
                        HStack(spacing: 8) {
                            Button("Add Deployed URL") {
                                deploymentSheetMode = .prefill(
                                    DeploymentEnvironment(
                                        projectId: liveProject.id,
                                        name: "Deployed URL",
                                        environmentType: "Production",
                                        provider: "Deployed URL",
                                        url: "https://"
                                    )
                                )
                            }
                            .buttonStyle(DevDockPrimaryButtonStyle(compact: true))

                            Button("Add Play Store") {
                                deploymentSheetMode = .prefill(
                                    DeploymentEnvironment(
                                        projectId: liveProject.id,
                                        name: "Google Play Store",
                                        environmentType: "Play Store",
                                        provider: "Google Play Store",
                                        url: "https://play.google.com/store/apps/details?id="
                                    )
                                )
                            }
                            .buttonStyle(DevDockSecondaryButtonStyle(compact: true))

                            Button("Add App Store") {
                                deploymentSheetMode = .prefill(
                                    DeploymentEnvironment(
                                        projectId: liveProject.id,
                                        name: "App Store",
                                        environmentType: "App Store",
                                        provider: "App Store",
                                        url: "https://apps.apple.com/app/"
                                    )
                                )
                            }
                            .buttonStyle(DevDockSecondaryButtonStyle(compact: true))
                        }
                    }
                }
            } else {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 330), spacing: 14)], spacing: 14) {
                    ForEach(filteredDeployments) { dep in
                        SurfaceCard(padding: 16) {
                            VStack(alignment: .leading, spacing: 10) {
                                HStack(spacing: 10) {
                                    IconBadge(
                                        systemImage: deploymentIcon(for: dep),
                                        color: deploymentTint(for: dep),
                                        size: 32
                                    )
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(dep.name)
                                            .font(.system(size: 15, weight: .semibold))
                                        Text("\(dep.environmentType) • \(dep.provider)")
                                            .font(.system(size: 12))
                                            .foregroundStyle(.secondary)
                                    }
                                    Spacer()
                                    StatusPill(title: dep.status.displayName, color: Color(hex: dep.status.colorHex))
                                }

                                Text(dep.url)
                                    .font(.system(size: 12, design: .monospaced))
                                    .foregroundStyle(.secondary)
                                    .lineLimit(1)
                                    .truncationMode(.middle)

                                if let branch = dep.branch, !branch.isEmpty {
                                    Label(branch, systemImage: "arrow.branch")
                                        .font(.system(size: 11.5))
                                        .foregroundStyle(.secondary)
                                }

                                HStack(spacing: 8) {
                                    if let url = URL(string: dep.url) {
                                        Button {
                                            NSWorkspace.shared.open(url)
                                        } label: {
                                            Label("Open URL", systemImage: "arrow.up.right.square")
                                        }
                                        .buttonStyle(DevDockPrimaryButtonStyle(compact: true))
                                    }

                                    Button {
                                        Task { await checkDeployment(dep) }
                                    } label: {
                                        if checkingDeploymentIds.contains(dep.id) {
                                            ProgressView().controlSize(.small)
                                        } else {
                                            Label("Check", systemImage: "waveform.path.ecg")
                                        }
                                    }
                                    .buttonStyle(DevDockSecondaryButtonStyle(compact: true))

                                    Button("Copy") {
                                        NSPasteboard.general.clearContents()
                                        NSPasteboard.general.setString(dep.url, forType: .string)
                                    }
                                    .buttonStyle(DevDockSecondaryButtonStyle(compact: true))

                                    Spacer()

                                    Button("Edit") {
                                        deploymentSheetMode = .edit(dep)
                                    }
                                    .buttonStyle(DevDockSecondaryButtonStyle(compact: true))

                                    Button(role: .destructive) {
                                        try? store.deleteDeployment(dep)
                                    } label: {
                                        Image(systemName: "trash")
                                    }
                                    .buttonStyle(DevDockIconButtonStyle(size: 28, isDestructive: true))
                                    .help("Delete Deployment")
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    @ViewBuilder
    private func githubActionsSection(
        workflowRuns: [GitHubWorkflowRun],
        localWorkflowFiles: [String],
        isLoading: Bool,
        error: String?
    ) -> some View {
        SurfaceCard(padding: 16, cornerRadius: DevDockMetrics.cardCornerRadius, topAccentColor: .indigo) {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 8) {
                    SectionHeader(
                        title: "GitHub Actions",
                        systemImage: "bolt.circle.fill",
                        color: .indigo,
                        count: workflowRuns.isEmpty ? nil : workflowRuns.count
                    )

                    if !localWorkflowFiles.isEmpty {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 5) {
                                ForEach(localWorkflowFiles, id: \.self) { wf in
                                    Text(wf)
                                        .font(.system(size: 10.5, design: .monospaced))
                                        .foregroundStyle(.secondary)
                                        .padding(.horizontal, 6)
                                        .padding(.vertical, 2)
                                        .background(Color.primary.opacity(0.06), in: Capsule(style: .continuous))
                                }
                            }
                        }
                    }

                    Spacer()

                    if let primaryRepo, let actionsURL = URL(string: "\(primaryRepo.repositoryUrl.trimmingCharacters(in: CharacterSet(charactersIn: "/")))/actions") {
                        Button {
                            NSWorkspace.shared.open(actionsURL)
                        } label: {
                            Label("Open Actions", systemImage: "arrow.up.right.square")
                        }
                        .buttonStyle(DevDockSecondaryButtonStyle(compact: true))
                    }

                    if !projectRepos.isEmpty {
                        Button {
                            Task { await store.fetchWorkflowRuns(for: liveProject) }
                        } label: {
                            if isLoading {
                                ProgressView().controlSize(.small)
                            } else {
                                Label("Fetch Runs", systemImage: "arrow.clockwise")
                            }
                        }
                        .buttonStyle(DevDockSecondaryButtonStyle(compact: true))
                        .disabled(isLoading)
                    } else if liveProject.hasConfiguredDirectory {
                        Button("Connect GitHub Repo") {
                            Task {
                                if let _ = try? await store.detectAndConnectLocalGitHubRepo(for: liveProject) {
                                    await store.fetchWorkflowRuns(for: liveProject)
                                } else {
                                    showConnectRepoSheet = true
                                }
                            }
                        }
                        .buttonStyle(DevDockPrimaryButtonStyle(compact: true))
                    }
                }

                if let error {
                    Label("Could not fetch GitHub Actions runs: \(error)", systemImage: "exclamationmark.triangle.fill")
                        .font(.system(size: 11.5))
                        .foregroundStyle(.orange)
                }

                if projectRepos.isEmpty {
                    Text("Detected local workflow files in `.github/workflows/`. Connect the GitHub repository to fetch live workflow runs.")
                        .font(.system(size: 12.5))
                        .foregroundStyle(.secondary)
                } else if isLoading && workflowRuns.isEmpty {
                    HStack(spacing: 8) {
                        ProgressView().controlSize(.small)
                        Text("Fetching latest GitHub Actions workflow runs...")
                            .font(.system(size: 12.5))
                            .foregroundStyle(.secondary)
                    }
                } else if workflowRuns.isEmpty {
                    Text("No GitHub Actions runs found for connected repositories yet.")
                        .font(.system(size: 12.5))
                        .foregroundStyle(.secondary)
                } else {
                    VStack(spacing: 0) {
                        let visibleRuns = Array(workflowRuns.prefix(6))
                        ForEach(Array(visibleRuns.enumerated()), id: \.element.id) { idx, run in
                            HStack(spacing: 10) {
                                Image(systemName: run.statusSystemImage)
                                    .font(.system(size: 14, weight: .semibold))
                                    .foregroundStyle(Color(hex: run.statusColorHex))

                                VStack(alignment: .leading, spacing: 2) {
                                    HStack(spacing: 6) {
                                        Text(run.name)
                                            .font(.system(size: 13, weight: .semibold))
                                        Text("#\(run.runNumber)")
                                            .font(.system(size: 11, design: .monospaced))
                                            .foregroundStyle(.secondary)
                                        StatusPill(title: run.displayState, color: Color(hex: run.statusColorHex))
                                        if let branch = run.headBranch, !branch.isEmpty {
                                            Text(branch)
                                                .font(.system(size: 10.5, design: .monospaced))
                                                .foregroundStyle(.secondary)
                                                .padding(.horizontal, 6)
                                                .padding(.vertical, 2)
                                                .background(Color.primary.opacity(0.06), in: Capsule(style: .continuous))
                                        }
                                    }
                                    Text("\(run.displayTitle)  ·  \(run.event)  ·  \(run.updatedAt.relativeFormatted)")
                                        .font(.system(size: 11.5))
                                        .foregroundStyle(.secondary)
                                        .lineLimit(1)
                                }

                                Spacer()

                                if let url = URL(string: run.htmlUrl) {
                                    Button("View Run") {
                                        NSWorkspace.shared.open(url)
                                    }
                                    .buttonStyle(DevDockSecondaryButtonStyle(compact: true))
                                }
                            }
                            .padding(.vertical, 8)

                            if idx < visibleRuns.count - 1 {
                                Divider().opacity(0.45)
                            }
                        }
                    }
                }
            }
        }
    }

    private func deploymentIcon(for dep: DeploymentEnvironment) -> String {
        let p = dep.provider.lowercased()
        let e = dep.environmentType.lowercased()
        if p.contains("play store") || e.contains("play store") { return "play.rectangle.fill" }
        if p.contains("app store") || e.contains("app store") || p.contains("testflight") { return "apple.logo" }
        if p.contains("github actions") || e.contains("ci/cd") { return "bolt.circle.fill" }
        if p.contains("github releases") || e.contains("distribution") { return "shippingbox.fill" }
        return "globe"
    }

    private func deploymentTint(for dep: DeploymentEnvironment) -> Color {
        let p = dep.provider.lowercased()
        let e = dep.environmentType.lowercased()
        if p.contains("play store") || e.contains("play store") { return .green }
        if p.contains("app store") || e.contains("app store") || p.contains("testflight") { return .blue }
        if p.contains("github actions") || e.contains("ci/cd") { return .indigo }
        if p.contains("github releases") || e.contains("distribution") { return .purple }
        return .teal
    }

    private func checkDeployment(_ dep: DeploymentEnvironment) async {
        checkingDeploymentIds.insert(dep.id)
        let newStatus = await ProjectResourceService.checkDeploymentHealth(urlString: dep.url)
        var updated = dep
        updated.status = newStatus
        if newStatus == .live {
            updated.lastDeployedAt = Date()
        }
        try? store.saveDeployment(updated)
        checkingDeploymentIds.remove(dep.id)
    }

    // MARK: - 7. Links & Resources Tab

    private var linksTab: some View {
        let suggestedLinks = ProjectResourceService.suggestResourceLinks(
            for: liveProject,
            category: category,
            repos: projectRepos,
            existingLinks: projectLinks
        )
        let filteredLinks = projectLinks.filter {
            linkTypeFilter == nil || $0.type == linkTypeFilter
        }

        return VStack(alignment: .leading, spacing: 16) {
            HStack {
                Text("Links & Resources")
                    .font(.system(size: 18, weight: .semibold))
                Spacer()
                Button {
                    linkSheetMode = .create
                } label: {
                    Label("Add Link", systemImage: "plus")
                }
                .buttonStyle(DevDockPrimaryButtonStyle())
            }

            // Quick Add Bar (auto-infers link type from URL)
            SurfaceCard(padding: 12, cornerRadius: DevDockMetrics.cardCornerRadius) {
                HStack(spacing: 10) {
                    TextField("Paste URL (auto-detects Figma, Docs, API, DB, Board…)", text: $quickLinkURL)
                        .textFieldStyle(DevDockTextFieldStyle())
                    TextField("Title (optional)", text: $quickLinkTitle)
                        .textFieldStyle(DevDockTextFieldStyle())
                        .frame(width: 190)
                    Button("Quick Add") {
                        let trimmedURL = quickLinkURL.trimmingCharacters(in: .whitespacesAndNewlines)
                        guard !trimmedURL.isEmpty else { return }
                        let inferredType = ProjectResourceService.inferLinkType(from: trimmedURL)
                        let title = quickLinkTitle.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                            ? inferredType.rawValue
                            : quickLinkTitle.trimmingCharacters(in: .whitespacesAndNewlines)
                        let link = ProjectLink(
                            projectId: liveProject.id,
                            title: title,
                            url: trimmedURL,
                            type: inferredType
                        )
                        try? store.saveProjectLink(link)
                        quickLinkURL = ""
                        quickLinkTitle = ""
                    }
                    .buttonStyle(DevDockPrimaryButtonStyle())
                    .disabled(quickLinkURL.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }

            if !suggestedLinks.isEmpty {
                SurfaceCard(padding: 14) {
                    VStack(alignment: .leading, spacing: 10) {
                        Label("Recommended Resources", systemImage: "sparkles")
                            .font(.system(size: 12.5, weight: .semibold))
                            .foregroundStyle(.purple)

                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 8) {
                                ForEach(suggestedLinks) { suggestion in
                                    Button {
                                        let link = ProjectLink(
                                            projectId: liveProject.id,
                                            title: suggestion.title,
                                            url: suggestion.url,
                                            type: suggestion.type,
                                            description: suggestion.description
                                        )
                                        try? store.saveProjectLink(link)
                                    } label: {
                                        HStack(spacing: 6) {
                                            Image(systemName: suggestion.type.defaultIcon)
                                                .foregroundStyle(Color.accentColor)
                                            VStack(alignment: .leading, spacing: 1) {
                                                Text(suggestion.title)
                                                    .font(.system(size: 12, weight: .semibold))
                                                Text(suggestion.reason)
                                                    .font(.system(size: 10))
                                                    .foregroundStyle(.secondary)
                                            }
                                        }
                                        .padding(.horizontal, 10)
                                        .padding(.vertical, 6)
                                        .devDockGlass(
                                            in: RoundedRectangle(cornerRadius: DevDockMetrics.chipCornerRadius, style: .continuous),
                                            interactive: true,
                                            fallbackFill: Color.primary.opacity(0.05),
                                            fallbackBorder: Color.primary.opacity(0.08)
                                        )
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                        }
                    }
                }
            }

            if !projectLinks.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        FilterChip(title: "All", color: .accentColor, isSelected: linkTypeFilter == nil) {
                            linkTypeFilter = nil
                        }
                        ForEach(ProjectLinkType.allCases) { type in
                            if projectLinks.contains(where: { $0.type == type }) {
                                FilterChip(
                                    title: type.rawValue,
                                    systemImage: type.defaultIcon,
                                    color: .accentColor,
                                    isSelected: linkTypeFilter == type
                                ) {
                                    linkTypeFilter = (linkTypeFilter == type) ? nil : type
                                }
                            }
                        }
                    }
                }
            }

            if filteredLinks.isEmpty {
                SurfaceCard(padding: 36) {
                    ContentUnavailableView {
                        Label("No Project Links", systemImage: "link")
                    } description: {
                        Text("Paste a URL above or pick a recommended resource to save docs, Figma, API specs, or boards.")
                    }
                }
            } else {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 300), spacing: 14)], spacing: 14) {
                    ForEach(filteredLinks) { link in
                        SurfaceCard(padding: 14) {
                            VStack(alignment: .leading, spacing: 10) {
                                HStack {
                                    IconBadge(systemImage: link.icon, color: .accentColor, size: 34)
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(link.title)
                                            .font(.system(size: 14, weight: .semibold))
                                        Text(link.type.rawValue)
                                            .font(.system(size: 11.5))
                                            .foregroundStyle(.secondary)
                                    }
                                    Spacer()
                                    Button {
                                        var updated = link
                                        updated.isPinned.toggle()
                                        try? store.saveProjectLink(updated)
                                    } label: {
                                        Image(systemName: link.isPinned ? "pin.fill" : "pin")
                                            .foregroundStyle(link.isPinned ? .orange : .secondary)
                                    }
                                    .buttonStyle(.plain)
                                }

                                if !link.description.isEmpty {
                                    Text(link.description)
                                        .font(.system(size: 12))
                                        .foregroundStyle(.secondary)
                                        .lineLimit(2)
                                }

                                HStack(spacing: 8) {
                                    if let url = URL(string: link.url) {
                                        Button {
                                            NSWorkspace.shared.open(url)
                                        } label: {
                                            Label("Open", systemImage: "arrow.up.right.square")
                                        }
                                        .buttonStyle(DevDockPrimaryButtonStyle(compact: true))
                                    }
                                    Button("Copy") {
                                        NSPasteboard.general.clearContents()
                                        NSPasteboard.general.setString(link.url, forType: .string)
                                    }
                                    .buttonStyle(DevDockSecondaryButtonStyle(compact: true))

                                    Spacer()

                                    Button("Edit") {
                                        linkSheetMode = .edit(link)
                                    }
                                    .buttonStyle(DevDockSecondaryButtonStyle(compact: true))

                                    Button(role: .destructive) {
                                        try? store.deleteProjectLink(link)
                                    } label: {
                                        Image(systemName: "trash")
                                    }
                                    .buttonStyle(DevDockIconButtonStyle(size: 28, isDestructive: true))
                                    .help("Delete Link")
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    // MARK: - 8. Settings Tab

    private var settingsTab: some View {
        VStack(alignment: .leading, spacing: 18) {
            SurfaceCard(padding: 20, cornerRadius: DevDockMetrics.cardCornerRadius) {
                VStack(alignment: .leading, spacing: 16) {
                    HStack(alignment: .center, spacing: 12) {
                        SectionHeader(title: "Project Configuration", systemImage: "slider.horizontal.3", color: .accentColor)
                        Spacer()
                        if isEditingProjectSettings {
                            Button {
                                Task { await suggestProjectDetails() }
                            } label: {
                                if isSuggestingDetails {
                                    ProgressView().controlSize(.small)
                                } else {
                                    Label("Suggest with AI", systemImage: "sparkles")
                                }
                            }
                            .buttonStyle(DevDockSecondaryButtonStyle())
                            .disabled(isSuggestingDetails)

                            Button("Cancel") {
                                syncDrafts()
                                isEditingProjectSettings = false
                            }
                            .buttonStyle(DevDockSecondaryButtonStyle())

                            Button("Save Changes") {
                                saveDrafts()
                                isEditingProjectSettings = false
                            }
                            .buttonStyle(DevDockPrimaryButtonStyle())
                        } else {
                            Button {
                                syncDrafts()
                                isEditingProjectSettings = true
                            } label: {
                                Label("Edit", systemImage: "pencil")
                            }
                            .buttonStyle(DevDockSecondaryButtonStyle())
                        }
                    }

                    if isEditingProjectSettings {
                        VStack(alignment: .leading, spacing: 12) {
                            DevDockFormRow("Name") {
                                TextField("Project Name", text: $draftName)
                                    .textFieldStyle(DevDockTextFieldStyle())
                            }
                            DevDockFormRow("Description") {
                                TextField("Short description", text: $draftDescription)
                                    .textFieldStyle(DevDockTextFieldStyle())
                            }
                            DevDockFormRow("Icon") {
                                HStack(spacing: 10) {
                                    IconBadge(systemImage: draftIcon, color: .accentColor, size: 34)
                                    DevDockSelectBox {
                                        Picker("", selection: $draftIcon) {
                                            if draftIcon.hasPrefix("/") {
                                                Text("Custom Image").tag(draftIcon)
                                            } else if !ProjectSuggestionService.projectIconOptions.contains(where: { $0.symbol == draftIcon }) {
                                                Label(draftIcon, systemImage: draftIcon).tag(draftIcon)
                                            }
                                            ForEach(ProjectSuggestionService.projectIconOptions, id: \.symbol) { option in
                                                Label(option.label, systemImage: option.symbol).tag(option.symbol)
                                            }
                                        }
                                    }
                                    Button("Choose Image…") {
                                        if let path = pickAndStoreCustomIconImage() {
                                            draftIcon = path
                                        }
                                    }
                                    .buttonStyle(DevDockSecondaryButtonStyle())
                                }
                            }
                            DevDockFormRow("Profile") {
                                DevDockSelectBox {
                                    Picker("", selection: $draftWorkspaceId) {
                                        ForEach(store.workspaces.filter { !$0.isArchived }) { ws in
                                            Text(ws.name).tag(ws.id)
                                        }
                                    }
                                }
                            }
                            DevDockFormRow("Status") {
                                DevDockSelectBox {
                                    Picker("", selection: $draftStatus) {
                                        ForEach(store.statuses) { st in
                                            Text(st.displayName).tag(st)
                                        }
                                    }
                                }
                            }
                            DevDockFormRow("Category") {
                                DevDockSelectBox {
                                    Picker("", selection: $draftCategoryId) {
                                        Text("None").tag(String?.none)
                                        ForEach(store.categories) { cat in
                                            Text(cat.name).tag(String?.some(cat.id))
                                        }
                                    }
                                }
                            }
                            DevDockFormRow("Local Directory") {
                                VStack(alignment: .leading, spacing: 6) {
                                    HStack(spacing: 8) {
                                        TextField("Optional folder path", text: $draftDirectory)
                                            .textFieldStyle(DevDockTextFieldStyle())
                                        Button("Choose Folder…") {
                                            pickFolder()
                                        }
                                        .buttonStyle(DevDockSecondaryButtonStyle())
                                        if liveProject.isDirectoryValid {
                                            if store.isProjectOutsideRoot(liveProject) {
                                                Button("Move to \(workspace?.name ?? "Root") Folder") {
                                                    if let newPath = try? store.moveProjectDirectory(liveProject) {
                                                        draftDirectory = newPath
                                                    }
                                                }
                                                .buttonStyle(DevDockPrimaryButtonStyle())
                                            }
                                            Button("Move Folder…") {
                                                let panel = NSOpenPanel()
                                                panel.canChooseFiles = false
                                                panel.canChooseDirectories = true
                                                panel.canCreateDirectories = true
                                                panel.prompt = "Select Destination Parent Folder"
                                                if panel.runModal() == .OK, let url = panel.url,
                                                   let newPath = try? store.moveProjectDirectory(liveProject, toParentDirectory: url.path) {
                                                    draftDirectory = newPath
                                                }
                                            }
                                            .buttonStyle(DevDockSecondaryButtonStyle())
                                        }
                                    }
                                    if liveProject.isDirectoryValid,
                                       store.isProjectOutsideRoot(liveProject),
                                       let target = store.targetOrganizedPath(for: liveProject) {
                                        Text("Workspace target: \(target)")
                                            .font(.system(size: 11, design: .monospaced))
                                            .foregroundStyle(.secondary)
                                    }
                                }
                            }
                            DevDockFormRow("Preferred IDE") {
                                DevDockSelectBox {
                                    Picker("", selection: $draftIdeId) {
                                        Text("None").tag(String?.none)
                                        ForEach(store.installedIDEs) { ide in
                                            Text(ide.name).tag(String?.some(ide.id))
                                        }
                                        if let currentId = draftIdeId,
                                           !store.installedIDEs.contains(where: { $0.id == currentId }),
                                           let missingIDE = store.ideConfigurations.first(where: { $0.id == currentId }) {
                                            Text("\(missingIDE.name) (Not Installed)").tag(String?.some(missingIDE.id))
                                        }
                                    }
                                }
                            }
                            DevDockFormRow("GitHub Account") {
                                DevDockSelectBox {
                                    Picker("", selection: $draftGitHubAccountId) {
                                        if let wsAccId = workspace?.defaultGitHubAccountId,
                                           let wsAcc = store.connectedAccounts.first(where: { $0.id == wsAccId }) {
                                            Text("Inherit from Profile (@\(wsAcc.accountName))").tag(String?.none)
                                        } else {
                                            Text("Inherit from Profile (None)").tag(String?.none)
                                        }
                                        ForEach(store.connectedAccounts) { acc in
                                            Text("@\(acc.accountName)").tag(String?.some(acc.id))
                                        }
                                    }
                                }
                            }
                            DevDockFormRow("Tags") {
                                TextField("Comma-separated tags (e.g. swift, macos)", text: $draftTagsText)
                                    .textFieldStyle(DevDockTextFieldStyle())
                            }
                            DevDockFormRow("Landing Page URL") {
                                TextField("https://yourproject.com", text: $draftLandingPageUrl)
                                    .textFieldStyle(DevDockTextFieldStyle())
                            }
                        }

                        if let suggestionStatusNote {
                            Label(suggestionStatusNote, systemImage: "sparkles")
                                .font(.system(size: 11.5))
                                .foregroundStyle(.secondary)
                        }
                    } else {
                        let resolvedStatus = store.resolvedStatus(for: liveProject)
                        let category = store.categories.first(where: { $0.id == liveProject.categoryId })
                        let ide = store.ideConfigurations.first(where: { $0.id == liveProject.ideId })
                        let effectiveAccount = store.effectiveGitHubAccount(for: liveProject)
                        let isInheritedAccount = liveProject.gitHubAccountId == nil && effectiveAccount != nil

                        VStack(alignment: .leading, spacing: 12) {
                            DevDockFormRow("Name") {
                                Text(liveProject.name)
                                    .font(.system(size: 13.5, weight: .semibold))
                            }
                            Divider().opacity(0.45)

                            DevDockFormRow("Description") {
                                Text(liveProject.description.isEmpty ? "No description added yet." : liveProject.description)
                                    .font(.system(size: 13))
                                    .foregroundStyle(liveProject.description.isEmpty ? .tertiary : .primary)
                            }
                            Divider().opacity(0.45)

                            DevDockFormRow("Icon") {
                                HStack(spacing: 10) {
                                    IconBadge(systemImage: liveProject.icon, color: .accentColor, size: 30)
                                    Text(liveProject.icon.hasPrefix("/") ? "Custom Image" : ProjectSuggestionService.iconLabel(for: liveProject.icon))
                                        .font(.system(size: 12.5))
                                        .foregroundStyle(.secondary)
                                }
                            }
                            Divider().opacity(0.45)

                            DevDockFormRow("Profile") {
                                if let workspace {
                                    HStack(spacing: 6) {
                                        Image(systemName: workspace.icon)
                                            .font(.system(size: 12))
                                            .foregroundStyle(Color(hex: workspace.colorHex))
                                        Text(workspace.name)
                                            .font(.system(size: 13, weight: .medium))
                                    }
                                } else {
                                    Text("Unknown").foregroundStyle(.secondary)
                                }
                            }
                            Divider().opacity(0.45)

                            DevDockFormRow("Status") {
                                StatusPill(
                                    title: resolvedStatus.displayName,
                                    systemImage: resolvedStatus.systemImage,
                                    color: Color(hex: resolvedStatus.colorHex)
                                )
                            }
                            Divider().opacity(0.45)

                            DevDockFormRow("Category") {
                                if let category {
                                    HStack(spacing: 6) {
                                        Image(systemName: category.icon)
                                            .font(.system(size: 12))
                                            .foregroundStyle(.secondary)
                                        Text(category.name)
                                            .font(.system(size: 13))
                                    }
                                } else {
                                    Text("None").foregroundStyle(.tertiary)
                                }
                            }
                            Divider().opacity(0.45)

                            DevDockFormRow("Local Directory") {
                                if liveProject.hasConfiguredDirectory, let dir = liveProject.directory {
                                    HStack(spacing: 8) {
                                        Text(dir.replacingOccurrences(of: NSHomeDirectory(), with: "~"))
                                            .font(.system(size: 12.5, design: .monospaced))
                                            .foregroundStyle(.secondary)
                                            .lineLimit(1)
                                            .truncationMode(.middle)
                                        if liveProject.isDirectoryValid {
                                            Button {
                                                NSWorkspace.shared.activateFileViewerSelecting([URL(fileURLWithPath: dir)])
                                            } label: {
                                                Image(systemName: "folder")
                                            }
                                            .buttonStyle(DevDockIconButtonStyle(size: 26))
                                            .help("Reveal in Finder")
                                        }
                                    }
                                } else {
                                    Text("Not configured")
                                        .font(.system(size: 13))
                                        .foregroundStyle(.tertiary)
                                }
                            }
                            Divider().opacity(0.45)

                            DevDockFormRow("Preferred IDE") {
                                if let ide {
                                    HStack(spacing: 8) {
                                        IDEIconView(ide: ide, size: 20)
                                        Text(ide.name)
                                            .font(.system(size: 13))
                                    }
                                } else {
                                    Text("None")
                                        .font(.system(size: 13))
                                        .foregroundStyle(.tertiary)
                                }
                            }
                            Divider().opacity(0.45)

                            DevDockFormRow("GitHub Account") {
                                if let effectiveAccount {
                                    HStack(spacing: 6) {
                                        Text("@\(effectiveAccount.accountName)")
                                            .font(.system(size: 13, weight: .medium))
                                        if isInheritedAccount {
                                            Text("Inherited from Profile")
                                                .font(.system(size: 11))
                                                .foregroundStyle(.secondary)
                                                .padding(.horizontal, 7)
                                                .padding(.vertical, 2)
                                                .background(Color.primary.opacity(0.06), in: Capsule(style: .continuous))
                                        }
                                    }
                                } else {
                                    Text("None")
                                        .font(.system(size: 13))
                                        .foregroundStyle(.tertiary)
                                }
                            }
                            Divider().opacity(0.45)

                            DevDockFormRow("Tags") {
                                if liveProject.tags.isEmpty {
                                    Text("No tags")
                                        .font(.system(size: 13))
                                        .foregroundStyle(.tertiary)
                                } else {
                                    HStack(spacing: 6) {
                                        ForEach(liveProject.tags, id: \.self) { tag in
                                            Text("#\(tag)")
                                                .font(.system(size: 11.5, weight: .medium))
                                                .padding(.horizontal, 8)
                                                .padding(.vertical, 3)
                                                .background(Color.primary.opacity(0.06), in: Capsule(style: .continuous))
                                        }
                                    }
                                }
                            }
                            Divider().opacity(0.45)

                            DevDockFormRow("Landing Page URL") {
                                if let landingURL = store.resolvedLandingPageURL(for: liveProject) {
                                    HStack(spacing: 8) {
                                        Text(landingURL.absoluteString)
                                            .font(.system(size: 12.5))
                                            .foregroundStyle(Color.accentColor)
                                            .lineLimit(1)
                                            .truncationMode(.middle)
                                        Button {
                                            store.openProjectLandingPage(liveProject)
                                        } label: {
                                            Label("Open", systemImage: "globe")
                                        }
                                        .buttonStyle(DevDockSecondaryButtonStyle(compact: true))
                                    }
                                } else {
                                    Text("Not configured")
                                        .font(.system(size: 13))
                                        .foregroundStyle(.tertiary)
                                }
                            }
                            Divider().opacity(0.45)

                            DevDockFormRow("Activity & Usage") {
                                Text("Opened \(liveProject.openCount) time\(liveProject.openCount == 1 ? "" : "s") · Last Opened: \(liveProject.lastOpenedAt?.relativeFormatted ?? "Never") · Updated \(liveProject.updatedAt.relativeFormatted)")
                                    .font(.system(size: 12.5))
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                }
            }

            SurfaceCard(padding: 18, cornerRadius: DevDockMetrics.cardCornerRadius) {
                HStack {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Danger Zone")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(.red)
                        Text("Deleting a project removes its DevDock metadata only. Local files and GitHub repositories are never deleted.")
                            .font(.system(size: 12))
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Button("Delete Project") {
                        showDeleteConfirm = true
                    }
                    .buttonStyle(DevDockSecondaryButtonStyle(isDestructive: true))
                }
            }
        }
    }

    // MARK: - Helpers

    private func syncDrafts() {
        let p = liveProject
        draftName = p.name
        draftDescription = p.description
        draftIcon = p.icon
        draftWorkspaceId = p.workspaceId
        draftCategoryId = p.categoryId
        draftStatus = store.resolvedStatus(for: p)
        draftDirectory = p.directory ?? ""
        draftIdeId = p.ideId
        draftGitHubAccountId = p.gitHubAccountId
        draftTagsText = p.tags.joined(separator: ", ")
        draftLandingPageUrl = p.landingPageUrl ?? ""
    }

    private func saveDrafts() {
        let prevStatus = liveProject.status
        var updated = liveProject
        updated.name = draftName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? liveProject.name : draftName
        updated.description = draftDescription
        updated.icon = draftIcon
        updated.workspaceId = draftWorkspaceId
        updated.categoryId = draftCategoryId
        updated.status = draftStatus
        let trimmedDir = draftDirectory.trimmingCharacters(in: .whitespacesAndNewlines)
        updated.directory = trimmedDir.isEmpty ? nil : trimmedDir
        updated.ideId = draftIdeId
        updated.gitHubAccountId = draftGitHubAccountId
        updated.tags = draftTagsText.split(separator: ",").map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }
        let trimmedLanding = draftLandingPageUrl.trimmingCharacters(in: .whitespacesAndNewlines)
        updated.landingPageUrl = trimmedLanding.isEmpty ? nil : trimmedLanding
        try? store.updateProject(updated, previousStatus: prevStatus)
    }

    private func pickFolder() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = false
        panel.prompt = "Select Project Folder"
        if panel.runModal() == .OK, let url = panel.url {
            draftDirectory = url.path
        }
    }

    private func suggestProjectDetails() async {
        isSuggestingDetails = true
        let notesText = store.notes(for: liveProject.id)
            .map(\.content)
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
            .joined(separator: "\n")
        let existingNotes: String
        if !notesText.isEmpty {
            existingNotes = notesText
        } else if !liveProject.notes.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            existingNotes = liveProject.notes
        } else {
            existingNotes = draftDescription
        }
        let suggestion = await ProjectSuggestionService.suggest(
            directory: draftDirectory.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? nil : draftDirectory,
            existingTitle: draftName,
            existingNotes: existingNotes,
            availableCategories: store.categories.map(\.name)
        )
        if !suggestion.description.isEmpty { draftDescription = suggestion.description }
        if !draftIcon.hasPrefix("/") && !draftIcon.hasPrefix("file:") {
            draftIcon = suggestion.suggestedIcon
        }
        if let catName = suggestion.categoryName,
           let matched = store.categories.first(where: { $0.name == catName }) {
            draftCategoryId = matched.id
        }
        if !suggestion.tags.isEmpty {
            draftTagsText = suggestion.tags.joined(separator: ", ")
        }
        suggestionStatusNote = suggestion.statusNote
        isSuggestingDetails = false
    }
}

struct AISummaryBanner: View {
    let result: AISummaryResult
    let onDismiss: () -> Void

    var body: some View {
        SurfaceCard(padding: 14) {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Label(
                        result.usedAppleIntelligence ? "Apple Intelligence Summary" : "Local Summary",
                        systemImage: "sparkles"
                    )
                    .font(.system(size: 12.5, weight: .semibold))
                    .foregroundStyle(.purple)
                    Spacer()
                    Button(action: onDismiss) {
                        Image(systemName: "xmark")
                            .font(.system(size: 11, weight: .semibold))
                    }
                    .buttonStyle(.plain)
                }
                Text(result.summary)
                    .font(.system(size: 13))
                if !result.highlights.isEmpty {
                    VStack(alignment: .leading, spacing: 3) {
                        ForEach(result.highlights, id: \.self) { item in
                            Label(item, systemImage: "sparkle")
                                .font(.system(size: 11.5))
                                .foregroundStyle(.secondary)
                        }
                    }
                }
            }
        }
    }
}

private struct CommandCenterTabPillStyle: ViewModifier {
    let isSelected: Bool

    @ViewBuilder
    func body(content: Content) -> some View {
        if isSelected {
            content.devDockGlass(
                in: Capsule(style: .continuous),
                interactive: true,
                tint: Color.accentColor.opacity(0.24),
                fallbackFill: Color.accentColor.opacity(0.18),
                fallbackBorder: Color.accentColor.opacity(0.35)
            )
        } else {
            content
        }
    }
}

struct SyncFreshnessView: View {
    let lastSyncedAt: Date?
    let error: String?

    var body: some View {
        HStack(spacing: 8) {
            if let error {
                Image(systemName: "exclamationmark.triangle.fill")
                    .foregroundStyle(.orange)
                    .font(.system(size: 11))
                Text("Refresh failed (showing cached data): \(error)")
                    .font(.system(size: 11))
                    .foregroundStyle(.orange)
                    .lineLimit(1)
            } else if let lastSyncedAt {
                Image(systemName: "checkmark.circle.fill")
                    .foregroundStyle(.green)
                    .font(.system(size: 11))
                Text("Synced \(lastSyncedAt.relativeFormatted)")
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
            }
        }
    }
}
