import DevDockCore
import SwiftUI

enum SidebarDestination: Hashable {
    case allProjects
    case workspace(String)
    case categories
    case connectedAccounts
    case settings
    case about
}

enum WorkspaceSheetMode: Identifiable {
    case create
    case edit(Workspace)

    var id: String {
        switch self {
        case .create: return "create"
        case .edit(let ws): return "edit-\(ws.id)"
        }
    }

    var existing: Workspace? {
        if case .edit(let ws) = self { return ws }
        return nil
    }
}

struct MainContentView: View {
    let store: DevDockStore
    @Binding var appearanceMode: AppearanceMode
    @Binding var showCommandPalette: Bool
    @Binding var showNewProjectSheet: Bool
    @Binding var requestedProjectId: String?
    @Binding var requestedDestination: SidebarDestination?

    @State private var selection: SidebarDestination? = .allProjects
    @State private var selectedProject: Project? = nil
    @State private var workspaceSheetMode: WorkspaceSheetMode? = nil
    @State private var showInstallerSheet = AppInstallerService.isRunningFromDiskImageOrDownloads
    @State private var isBannerHovered = false

    private var activeWorkspaceId: String? {
        if case .workspace(let id) = selection {
            return id
        }
        return nil
    }

    private var detailNavigationTitle: String {
        if let selectedProject {
            return selectedProject.name
        }
        switch selection ?? .allProjects {
        case .allProjects:
            return "All Projects"
        case .workspace(let id):
            return store.workspaces.first(where: { $0.id == id })?.name ?? "Profile"
        case .categories:
            return "Profiles & Tags"
        case .connectedAccounts:
            return "Connected Accounts"
        case .settings:
            return "Settings"
        case .about:
            return "About DevDock"
        }
    }

    var body: some View {
        splitView
            .toolbar {
                ToolbarItemGroup(placement: .primaryAction) {
                    Button {
                        showCommandPalette = true
                    } label: {
                        Label("Quick Search (⌘K)", systemImage: "magnifyingglass")
                    }
                    .help("Quick Command Palette (⌘K)")

                    Button {
                        showNewProjectSheet = true
                    } label: {
                        Label("New Project", systemImage: "plus")
                    }
                    .help("New Project (⌘N)")
                }
            }
        .modifier(HideWindowToolbarBackgroundModifier())
        .background(WindowTitlebarConfigurator().frame(width: 0, height: 0))
        .overlay(alignment: .topTrailing) {
            // Toast / Banner notification
            if let banner = store.lastBannerMessage {
                toastBannerView(banner)
                    .frame(maxWidth: 360)
                    .padding(.top, 14)
                    .padding(.trailing, 18)
                    .transition(.move(edge: .top).combined(with: .opacity))
            }
        }
        .animation(.spring(response: 0.30, dampingFraction: 0.86), value: store.lastBannerMessage?.id)
        .overlay {
            if showCommandPalette {
                CommandPaletteView(
                    store: store,
                    onSelectProject: { project in
                        selectedProject = project
                    },
                    onSelectWorkspace: { ws in
                        selectedProject = nil
                        selection = .workspace(ws.id)
                    },
                    isPresented: $showCommandPalette
                )
            }
        }
        .sheet(isPresented: $showNewProjectSheet) {
            NewProjectSheet(store: store, defaultWorkspaceId: activeWorkspaceId) { created in
                selectedProject = created
            }
        }
        .sheet(item: $workspaceSheetMode) { mode in
            WorkspaceEditorSheet(store: store, existing: mode.existing)
        }
        .sheet(isPresented: $showInstallerSheet) {
            InstallerView(store: store)
        }
        .sheet(isPresented: Binding(
            get: { store.showUpdateSheet },
            set: { store.showUpdateSheet = $0 }
        )) {
            UpdateSheetView(store: store)
        }
        .onChange(of: selection) { _, _ in
            selectedProject = nil
        }
        .onAppear {
            consumeRequestedProject()
            consumeRequestedDestination()
        }
        .onChange(of: requestedProjectId) { _, _ in
            consumeRequestedProject()
        }
        .onChange(of: requestedDestination) { _, _ in
            consumeRequestedDestination()
        }
        .task {
            if store.connectedAccounts.isEmpty {
                _ = try? await store.connectAllLocalGitHubAccounts()
            }
        }
    }

    private func consumeRequestedProject() {
        guard let projectId = requestedProjectId else { return }
        if let project = store.projects.first(where: { $0.id == projectId }) {
            selectedProject = project
        }
        requestedProjectId = nil
    }

    private func consumeRequestedDestination() {
        guard let destination = requestedDestination else { return }
        selectedProject = nil
        selection = destination
        requestedDestination = nil
    }

    @ViewBuilder
    private func toastBannerView(_ banner: DevDockStore.BannerMessage) -> some View {
        HStack(spacing: 10) {
            Image(systemName: banner.isError ? "exclamationmark.triangle.fill" : "checkmark.circle.fill")
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(banner.isError ? .red : .green)

            VStack(alignment: .leading, spacing: 2) {
                Text(banner.title)
                    .font(.system(size: 13, weight: .semibold))
                    .lineLimit(1)
                if !banner.detail.isEmpty {
                    Text(banner.detail)
                        .font(.system(size: 11.5))
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                }
            }
            .frame(minWidth: 0, maxWidth: .infinity, alignment: .leading)

            Button {
                withAnimation(.spring(response: 0.30, dampingFraction: 0.86)) {
                    store.lastBannerMessage = nil
                }
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(.secondary)
                    .frame(width: 22, height: 22)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help("Dismiss")
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .devDockGlass(
            in: RoundedRectangle(cornerRadius: DevDockMetrics.cardCornerRadius, style: .continuous),
            interactive: false,
            tint: banner.isError ? Color.red.opacity(0.14) : nil,
            fallbackFill: .regularMaterial,
            fallbackBorder: banner.isError ? Color.red.opacity(0.28) : Color.primary.opacity(0.12)
        )
        .shadow(color: Color.black.opacity(0.16), radius: 14, x: 0, y: 6)
        .onHover { hovering in
            isBannerHovered = hovering
        }
        .task(id: banner.id) {
            isBannerHovered = false
            let totalDuration: TimeInterval = banner.isError ? 5.0 : 3.5
            var elapsed: TimeInterval = 0
            let tick: TimeInterval = 0.1
            while elapsed < totalDuration {
                try? await Task.sleep(for: .milliseconds(100))
                if Task.isCancelled { return }
                if !isBannerHovered {
                    elapsed += tick
                }
            }
            guard !Task.isCancelled else { return }
            if store.lastBannerMessage?.id == banner.id {
                withAnimation(.spring(response: 0.30, dampingFraction: 0.86)) {
                    store.lastBannerMessage = nil
                }
            }
        }
    }

    private var splitView: some View {
        NavigationSplitView {
            sidebar
        } detail: {
            detailContent
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .clipped()
                .background(Color(nsColor: .windowBackgroundColor).ignoresSafeArea())
                .navigationTitle(detailNavigationTitle)
        }
    }

    private var sidebar: some View {
        List(selection: $selection) {
            Section("Projects") {
                Label("All Projects", systemImage: "tray.full.fill")
                    .tag(SidebarDestination.allProjects)
            }
            .collapsible(false)

            Section {
                ForEach(store.workspaces.filter { !$0.isArchived }) { ws in
                    let count = store.projects(in: ws.id).filter { $0.status != .archived }.count
                    let isSelected = selection == .workspace(ws.id)
                    HStack(spacing: 8) {
                        CompactIconView(icon: ws.icon, color: isSelected ? .white : Color(hex: ws.colorHex), size: 18)
                        Text(ws.name)
                        Spacer()
                        if count > 0 {
                            Text("\(count)")
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundStyle(isSelected ? AnyShapeStyle(.white.opacity(0.85)) : AnyShapeStyle(.secondary))
                        }
                    }
                    .tag(SidebarDestination.workspace(ws.id))
                    .dropDestination(for: String.self) { items, _ in
                        var moved = false
                        for projectId in items {
                            if let project = store.projects.first(where: { $0.id == projectId }) {
                                try? store.moveProject(project, toWorkspaceId: ws.id)
                                moved = true
                            }
                        }
                        return moved
                    }
                    .contextMenu {
                        Button("Edit Profile") {
                            workspaceSheetMode = .edit(ws)
                        }
                        Button("Archive Profile") {
                            var updated = ws
                            updated.isArchived = true
                            try? store.updateWorkspace(updated)
                        }
                        Divider()
                        Button("Delete Profile", role: .destructive) {
                            try? store.deleteWorkspace(ws)
                            if selection == .workspace(ws.id) {
                                selection = .allProjects
                            }
                        }
                        .disabled(count > 0)
                    }
                }

                Button {
                    workspaceSheetMode = .create
                } label: {
                    Label("New Profile", systemImage: "plus.circle")
                        .foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
            } header: {
                Text("Profiles")
            }
            .collapsible(false)

            Section("Library & System") {
                Label("Profiles & Tags", systemImage: "square.stack.3d.up.fill")
                    .tag(SidebarDestination.categories)
                Label("Connected Accounts", systemImage: "person.badge.key.fill")
                    .tag(SidebarDestination.connectedAccounts)
                Label("Settings", systemImage: "gearshape.fill")
                    .tag(SidebarDestination.settings)
            }
            .collapsible(false)

            Section("About") {
                if let update = store.availableUpdate {
                    Button {
                        store.showUpdateSheet = true
                    } label: {
                        HStack(spacing: 8) {
                            Image(systemName: "arrow.down.circle.fill")
                                .foregroundStyle(Color.accentColor)
                            Text("Update v\(update.version)")
                                .fontWeight(.medium)
                            Spacer()
                            Circle()
                                .fill(Color.accentColor)
                                .frame(width: 7, height: 7)
                        }
                    }
                    .buttonStyle(.plain)
                }
                Label("About", systemImage: "info.circle.fill")
                    .tag(SidebarDestination.about)
            }
            .collapsible(false)
        }
        .listStyle(.sidebar)
        .navigationSplitViewColumnWidth(min: 230, ideal: 250, max: 320)
    }

    @ViewBuilder
    private var detailContent: some View {
        if let selectedProject {
            ProjectCommandCenterView(
                store: store,
                project: selectedProject,
                onBack: { self.selectedProject = nil },
                onDeleted: { self.selectedProject = nil }
            )
        } else {
            switch selection ?? .allProjects {
            case .allProjects:
                ProjectsBrowserView(
                    store: store,
                    title: "All Projects",
                    subtitle: "Every project across all profiles.",
                    workspace: nil,
                    onSelectProject: { selectedProject = $0 },
                    onNewProject: { showNewProjectSheet = true }
                )
            case .workspace(let id):
                if let ws = store.workspaces.first(where: { $0.id == id }) {
                    ProjectsBrowserView(
                        store: store,
                        title: ws.name,
                        subtitle: ws.description.isEmpty ? "Profile projects, .code-workspace files, and repository activity." : ws.description,
                        workspace: ws,
                        onSelectProject: { selectedProject = $0 },
                        onNewProject: { showNewProjectSheet = true },
                        onWorkspaceDeleted: { selection = .allProjects }
                    )
                } else {
                    ContentUnavailableView("Profile Not Found", systemImage: "folder.badge.questionmark")
                }
            case .categories:
                CategoriesManagerView(store: store)
            case .connectedAccounts:
                ConnectedAccountsView(store: store)
            case .settings:
                AppSettingsView(store: store, appearanceMode: $appearanceMode)
            case .about:
                AboutDevDockView(store: store)
            }
        }
    }
}

private struct HideWindowToolbarBackgroundModifier: ViewModifier {
    func body(content: Content) -> some View {
        if #available(macOS 15.0, *) {
            content.toolbarBackgroundVisibility(.hidden, for: .windowToolbar)
        } else {
            content
        }
    }
}
