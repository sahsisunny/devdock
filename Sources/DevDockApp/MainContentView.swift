import DevDockCore
import SwiftUI

enum SidebarDestination: Hashable {
    case allProjects
    case workspace(String)
    case categories
    case connectedAccounts
    case settings
    case about
    case privacy
    case legal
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

    @State private var selection: SidebarDestination? = .allProjects
    @State private var selectedProject: Project? = nil
    @State private var workspaceSheetMode: WorkspaceSheetMode? = nil
    @State private var showInstallerSheet = AppInstallerService.isRunningFromDiskImageOrDownloads

    private var activeWorkspaceId: String? {
        if case .workspace(let id) = selection {
            return id
        }
        return nil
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
        .overlay(alignment: .bottom) {
            // Toast / Banner notification
            if let banner = store.lastBannerMessage {
                HStack(spacing: 10) {
                    Image(systemName: banner.isError ? "exclamationmark.triangle.fill" : "checkmark.circle.fill")
                        .foregroundStyle(banner.isError ? .red : .green)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(banner.title)
                            .font(.system(size: 13, weight: .semibold))
                        Text(banner.detail)
                            .font(.system(size: 11.5))
                            .foregroundStyle(.secondary)
                            .lineLimit(2)
                    }
                    Button {
                        store.lastBannerMessage = nil
                    } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 11, weight: .bold))
                    }
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
                .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .strokeBorder(Color.primary.opacity(0.1), lineWidth: 1)
                )
                .shadow(radius: 14)
                .padding(.bottom, 20)
                .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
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
        .onChange(of: selection) { _, _ in
            selectedProject = nil
        }
        .task {
            if store.connectedAccounts.isEmpty {
                _ = try? await store.connectAllLocalGitHubAccounts()
            }
        }
    }

    private var splitView: some View {
        NavigationSplitView {
            sidebar
        } detail: {
            detailContent
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(Color(nsColor: .windowBackgroundColor))
                .clipped()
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

            Section("About & Legal") {
                Label("About", systemImage: "info.circle.fill")
                    .tag(SidebarDestination.about)
                Label("Privacy Policy", systemImage: "checkmark.shield.fill")
                    .tag(SidebarDestination.privacy)
                Label("Terms & Licenses", systemImage: "doc.text.fill")
                    .tag(SidebarDestination.legal)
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
            case .privacy:
                PrivacyAndComplianceView()
            case .legal:
                LegalAndLicensesView()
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
