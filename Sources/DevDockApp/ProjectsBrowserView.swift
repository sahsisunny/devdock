import DevDockCore
import SwiftUI
import UniformTypeIdentifiers

enum ProjectSortOrder: String, CaseIterable, Identifiable {
    case name = "Name"
    case updated = "Recently Updated"
    case lastOpened = "Last Opened"

    var id: String { rawValue }
}

enum ProjectFilterChipMode: String, CaseIterable, Identifiable {
    case category = "Type / Category"
    case status = "Status"
    case both = "Both"

    var id: String { rawValue }
}

struct ProjectsBrowserView: View {
    let store: DevDockStore
    let title: String
    let subtitle: String
    let workspace: Workspace?
    let onSelectProject: (Project) -> Void
    let onNewProject: () -> Void
    var onWorkspaceDeleted: (() -> Void)? = nil

    @State private var searchText = ""
    @State private var selectedStatus: ProjectStatus? = nil
    @State private var selectedCategoryId: String? = nil
    @State private var sortOrder: ProjectSortOrder = .name
    @State private var showArchived = false
    @AppStorage("projects_filter_chip_mode") private var chipModeRaw: String = ProjectFilterChipMode.category.rawValue
    @State private var editingWorkspaceForSheet: Workspace? = nil

    private var groupByCategory: Bool {
        store.projectsGroupByCategory
    }

    private var chipMode: ProjectFilterChipMode {
        ProjectFilterChipMode(rawValue: chipModeRaw) ?? .category
    }

    private var cardStyle: ProjectCardStyle {
        ProjectCardStyle(rawValue: store.projectsCardStyle) ?? .standard
    }
    @State private var showDeleteWorkspaceConfirm = false
    @State private var showOrganizeWorkspaceConfirm = false
    @State private var showAddCodeWorkspaceSheet = false
    @State private var editingIDEWorkspace: IDEWorkspaceRecord? = nil
    @State private var parsedCodeWorkspaces: [String: ParsedCodeWorkspace] = [:]

    private var baseProjects: [Project] {
        if let workspace {
            return store.projects.filter { $0.workspaceId == workspace.id }
        }
        return store.projects
    }

    private var visibleProjectsForFacets: [Project] {
        baseProjects.filter { showArchived || !store.resolvedStatus(for: $0).isArchived }
    }

    private var availableCategories: [ProjectCategory] {
        let wsList = workspace.map { store.ideWorkspaces(in: $0.id) } ?? []
        return store.categories.filter { cat in
            visibleProjectsForFacets.contains(where: { $0.categoryId == cat.id }) ||
            wsList.contains(where: { $0.categoryId == cat.id }) ||
            selectedCategoryId == cat.id
        }
    }

    private var availableStatuses: [ProjectStatus] {
        store.statuses.filter { st in
            (!st.isArchived || showArchived) &&
            (visibleProjectsForFacets.contains(where: { $0.status.id == st.id }) || selectedStatus?.id == st.id)
        }
    }

    private var filteredProjects: [Project] {
        var list = baseProjects
        if !showArchived && selectedStatus?.isArchived != true {
            list = list.filter { !store.resolvedStatus(for: $0).isArchived }
        }
        if let selectedStatus {
            list = list.filter { $0.status.id == selectedStatus.id }
        }
        if let selectedCategoryId {
            list = list.filter { $0.categoryId == selectedCategoryId }
        }
        if !searchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            let q = searchText.lowercased()
            list = list.filter {
                $0.name.lowercased().contains(q)
                || $0.description.lowercased().contains(q)
                || $0.tags.contains(where: { $0.lowercased().contains(q) })
            }
        }

        switch sortOrder {
        case .updated:
            list.sort { $0.updatedAt > $1.updatedAt }
        case .lastOpened:
            list.sort { ($0.lastOpenedAt ?? .distantPast) > ($1.lastOpenedAt ?? .distantPast) }
        case .name:
            list.sort { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
        }
        return list
    }

    private var filteredIDEWorkspaces: [IDEWorkspaceRecord] {
        guard let workspace else { return [] }
        var items = store.ideWorkspaces(in: workspace.id)
        if let selectedCategoryId {
            items = items.filter { $0.categoryId == selectedCategoryId }
        }
        let q = searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !q.isEmpty else { return items }
        return items.filter {
            $0.name.lowercased().contains(q) || $0.filePath.lowercased().contains(q)
        }
    }

    private var groupedProjectSections: [(category: ProjectCategory, projects: [Project])] {
        var result: [(category: ProjectCategory, projects: [Project])] = []
        var usedIds = Set<String>()

        for category in store.categories {
            let matches = filteredProjects.filter { $0.categoryId == category.id }
            if !matches.isEmpty {
                result.append((category, matches))
                for p in matches { usedIds.insert(p.id) }
            }
        }

        let remaining = filteredProjects.filter { !usedIds.contains($0.id) }
        if !remaining.isEmpty {
            let fallback = ProjectCategory(id: "uncategorized", name: "Other", icon: "folder.fill")
            result.append((fallback, remaining))
        }
        return result
    }

    private func categoryColor(for name: String) -> Color {
        let n = name.lowercased()
        if n.contains("backend") || n.contains("api") { return .indigo }
        if n.contains("web") || n.contains("frontend") { return .blue }
        if n.contains("mobile") { return .teal }
        if n.contains("ai") || n.contains("machine") { return .purple }
        if n.contains("automation") { return .orange }
        if n.contains("full stack") { return .cyan }
        return .accentColor
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DevDockMetrics.sectionSpacing) {
                PageHeader(
                    title: title,
                    subtitle: subtitle,
                    icon: workspace?.icon,
                    iconColor: workspace.map { Color(hex: $0.colorHex) } ?? .accentColor
                ) {
                    Button {
                        onNewProject()
                    } label: {
                        Label("New Project", systemImage: "plus")
                    }
                    .buttonStyle(DevDockPrimaryButtonStyle())
                }

                // Workspace Folder Organization Suggestion
                if let workspace {
                    let liveWs = store.workspaces.first(where: { $0.id == workspace.id }) ?? workspace
                    let outsideProjects = store.projectsOutsideFolder(in: liveWs.id)
                    let targetDir = store.workspaceTargetDirectory(for: liveWs)
                    let validDirProjectsCount = store.projects(in: liveWs.id).filter(\.isDirectoryValid).count

                    if !outsideProjects.isEmpty, let targetDir {
                        SurfaceCard(padding: 14, cornerRadius: DevDockMetrics.cardCornerRadius, topAccentColor: .teal) {
                            HStack(spacing: 12) {
                                Image(systemName: "folder.badge.gearshape")
                                    .font(.system(size: 16, weight: .semibold))
                                    .foregroundStyle(.teal)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("Organize \(liveWs.name) Project Folders")
                                        .font(.system(size: 13.5, weight: .semibold))
                                    Text("\(outsideProjects.count) project\(outsideProjects.count == 1 ? "" : "s") can be moved into \(targetDir)")
                                        .font(.system(size: 11.5))
                                        .foregroundStyle(.secondary)
                                        .lineLimit(1)
                                }
                                Spacer()
                                Button {
                                    showOrganizeWorkspaceConfirm = true
                                } label: {
                                    Label("Move All to \(liveWs.name) Folder", systemImage: "arrow.right.to.line.compact")
                                }
                                .buttonStyle(DevDockPrimaryButtonStyle(compact: true))
                            }
                        }
                    } else if targetDir == nil && validDirProjectsCount > 0 {
                        SurfaceCard(padding: 12, cornerRadius: DevDockMetrics.cardCornerRadius) {
                            HStack(spacing: 12) {
                                Image(systemName: "folder.badge.plus")
                                    .foregroundStyle(.secondary)
                                Text("Keep all \(liveWs.name) projects in one folder by setting a \(liveWs.name) root directory.")
                                    .font(.system(size: 12))
                                    .foregroundStyle(.secondary)
                                Spacer()
                                Button("Set \(liveWs.name) Folder…") {
                                    let panel = NSOpenPanel()
                                    panel.canChooseFiles = false
                                    panel.canChooseDirectories = true
                                    panel.canCreateDirectories = true
                                    panel.prompt = "Select \(liveWs.name) Folder"
                                    if panel.runModal() == .OK, let url = panel.url {
                                        var updated = liveWs
                                        updated.defaultDirectory = url.path
                                        try? store.updateWorkspace(updated)
                                    }
                                }
                                .buttonStyle(DevDockSecondaryButtonStyle(compact: true))
                            }
                        }
                    }
                }

                // Search & Filters Bar
                VStack(alignment: .leading, spacing: 12) {
                    HStack(spacing: 10) {
                        HStack(spacing: 8) {
                            Image(systemName: "magnifyingglass")
                                .font(.system(size: 12.5))
                                .foregroundStyle(.secondary)
                            TextField("Search projects, descriptions, or tags...", text: $searchText)
                                .textFieldStyle(.plain)
                                .font(.system(size: 13))
                            if !searchText.isEmpty {
                                Button {
                                    searchText = ""
                                } label: {
                                    Image(systemName: "xmark.circle.fill")
                                        .foregroundStyle(.secondary)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(.horizontal, 10)
                        .frame(minWidth: 160, maxWidth: .infinity)
                        .frame(height: 34)
                        .devDockGlass(
                            in: Capsule(style: .continuous),
                            interactive: false,
                            fallbackFill: Color(nsColor: .textBackgroundColor),
                            fallbackBorder: Color.primary.opacity(0.12)
                        )

                        if chipMode == .status {
                            DevDockSelectBox(maxWidth: 155) {
                                Picker("Category", selection: $selectedCategoryId) {
                                    Text("All Categories").tag(String?.none)
                                    ForEach(availableCategories) { cat in
                                        Label(cat.name, systemImage: cat.icon).tag(String?.some(cat.id))
                                    }
                                }
                            }
                        } else if chipMode == .category {
                            DevDockSelectBox(maxWidth: 150) {
                                Picker("Status", selection: $selectedStatus) {
                                    Text("All Statuses").tag(ProjectStatus?.none)
                                    ForEach(availableStatuses) { st in
                                        Label(st.displayName, systemImage: st.systemImage).tag(ProjectStatus?.some(st))
                                    }
                                }
                            }
                        }

                        DevDockSelectBox(maxWidth: 150) {
                            Picker("Sort", selection: $sortOrder) {
                                ForEach(ProjectSortOrder.allCases) { order in
                                    Text(order.rawValue).tag(order)
                                }
                            }
                        }
                    }

                    HStack(spacing: 12) {
                        Menu {
                            ForEach(ProjectFilterChipMode.allCases) { mode in
                                Button {
                                    chipModeRaw = mode.rawValue
                                } label: {
                                    HStack {
                                        Text(mode.rawValue)
                                        if chipMode == mode {
                                            Image(systemName: "checkmark")
                                        }
                                    }
                                }
                            }
                        } label: {
                            Label("Filter: \(chipMode.rawValue)", systemImage: "line.3.horizontal.decrease.circle")
                                .font(.system(size: 12, weight: .medium))
                                .lineLimit(1)
                        }
                        .menuStyle(.borderlessButton)
                        .fixedSize()
                        .padding(.horizontal, 10)
                        .frame(height: 28)
                        .devDockGlass(
                            in: Capsule(style: .continuous),
                            interactive: true,
                            fallbackFill: Color(nsColor: .textBackgroundColor),
                            fallbackBorder: Color.primary.opacity(0.12)
                        )
                        .help("Choose whether filter pills show Project Type / Category, Status, or Both")

                        Spacer()

                        Toggle("Archived", isOn: $showArchived)
                            .toggleStyle(.switch)
                            .controlSize(.mini)
                            .font(.system(size: 12.5))
                            .fixedSize()

                        Toggle("Group by Category", isOn: Binding(
                            get: { store.projectsGroupByCategory },
                            set: { newValue in
                                try? store.setProjectsGroupByCategory(newValue)
                            }
                        ))
                            .toggleStyle(.switch)
                            .controlSize(.mini)
                            .font(.system(size: 12.5))
                            .fixedSize()

                        Divider()
                            .frame(height: 16)
                            .opacity(0.4)

                        cardStylePicker
                    }

                    if (chipMode == .category || chipMode == .both) && !availableCategories.isEmpty {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 8) {
                                FilterChip(title: "All Types", color: .accentColor, isSelected: selectedCategoryId == nil) {
                                    selectedCategoryId = nil
                                }
                                ForEach(availableCategories) { cat in
                                    FilterChip(
                                        title: cat.name,
                                        systemImage: cat.icon,
                                        color: categoryColor(for: cat.name),
                                        isSelected: selectedCategoryId == cat.id
                                    ) {
                                        selectedCategoryId = (selectedCategoryId == cat.id) ? nil : cat.id
                                    }
                                }
                            }
                        }
                    }

                    if (chipMode == .status || chipMode == .both) && !availableStatuses.isEmpty {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 8) {
                                FilterChip(title: "All Statuses", color: .accentColor, isSelected: selectedStatus == nil) {
                                    selectedStatus = nil
                                }
                                ForEach(availableStatuses) { status in
                                    FilterChip(
                                        title: status.displayName,
                                        systemImage: status.systemImage,
                                        color: Color(hex: status.colorHex),
                                        isSelected: selectedStatus?.id == status.id
                                    ) {
                                        selectedStatus = (selectedStatus?.id == status.id) ? nil : status
                                    }
                                }
                            }
                        }
                    }
                }

                // IDE Workspaces & Project Sections
                let ideWorkspaces = filteredIDEWorkspaces
                if filteredProjects.isEmpty && ideWorkspaces.isEmpty {
                    let hasActiveFilters = !searchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                        || selectedStatus != nil
                        || selectedCategoryId != nil

                    ContentUnavailableView {
                        Label(
                            hasActiveFilters ? "No Matching Projects" : "No Projects Yet",
                            systemImage: hasActiveFilters ? "magnifyingglass" : "tray"
                        )
                    } description: {
                        Text(
                            hasActiveFilters
                            ? "Try adjusting your search or clearing active filters."
                            : "Create a project or attach a .code-workspace to get started."
                        )
                    } actions: {
                        HStack(spacing: 10) {
                            if hasActiveFilters {
                                Button("Clear Filters") {
                                    searchText = ""
                                    selectedStatus = nil
                                    selectedCategoryId = nil
                                }
                                .buttonStyle(DevDockSecondaryButtonStyle())
                            }
                            Button("New Project", action: onNewProject)
                                .buttonStyle(DevDockPrimaryButtonStyle())
                        }
                    }
                    .frame(maxWidth: .infinity, minHeight: 340)
                } else {
                    if !ideWorkspaces.isEmpty {
                        VStack(alignment: .leading, spacing: 12) {
                            SectionHeader(
                                title: "IDE Workspaces (.code-workspace)",
                                systemImage: "square.stack.3d.up.fill",
                                color: .indigo,
                                count: ideWorkspaces.count
                            )
                            LazyVGrid(columns: [GridItem(.adaptive(minimum: 340, maximum: 500), spacing: DevDockMetrics.gridSpacing)], spacing: DevDockMetrics.gridSpacing) {
                                ForEach(ideWorkspaces) { record in
                                    ideWorkspaceCard(record)
                                }
                            }
                        }
                    }

                    if !filteredProjects.isEmpty {
                        if groupByCategory && selectedCategoryId == nil {
                            ForEach(groupedProjectSections, id: \.category.id) { section in
                                VStack(alignment: .leading, spacing: 12) {
                                    SectionHeader(
                                        title: section.category.name,
                                        systemImage: section.category.icon,
                                        color: categoryColor(for: section.category.name),
                                        count: section.projects.count
                                    )
                                    projectCollection(section.projects)
                                }
                            }
                        } else {
                            projectCollection(filteredProjects)
                        }
                    }
                }
            }
            .padding(24)
        }
        .task(id: store.ideWorkspaces.map(\.filePath)) {
            let paths = Array(Set(store.ideWorkspaces.map(\.filePath)))
            let parsed = await Task.detached(priority: .userInitiated) {
                var result: [String: ParsedCodeWorkspace] = [:]
                for path in paths {
                    if let item = try? IDEWorkspaceService.parseCodeWorkspace(at: URL(fileURLWithPath: path)) {
                        result[path] = item
                    }
                }
                return result
            }.value
            parsedCodeWorkspaces = parsed
        }
        .sheet(item: $editingWorkspaceForSheet) { ws in
            WorkspaceEditorSheet(store: store, existing: ws)
        }
        .sheet(isPresented: $showAddCodeWorkspaceSheet) {
            ImportCodeWorkspaceSheet(store: store, defaultProfileId: workspace?.id) {}
        }
        .sheet(item: $editingIDEWorkspace) { record in
            EditIDEWorkspaceSheet(store: store, record: record)
        }
        .confirmationDialog(
            "Delete Profile \"\(workspace?.name ?? "")\"?",
            isPresented: $showDeleteWorkspaceConfirm,
            titleVisibility: .visible
        ) {
            Button("Delete Workspace Metadata", role: .destructive) {
                if let workspace {
                    try? store.deleteWorkspace(workspace)
                    onWorkspaceDeleted?()
                }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("This removes the workspace and its DevDock project records only. Local project directories, GitHub repositories, and external links are never deleted.")
        }
        .confirmationDialog(
            "Move \(workspace?.name ?? "") Project Folders?",
            isPresented: $showOrganizeWorkspaceConfirm,
            titleVisibility: .visible
        ) {
            Button("Move Folders on Disk", role: .destructive) {
                if let workspace {
                    _ = store.organizeProjects(in: workspace.id)
                }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            if let workspace {
                let target = store.workspaceTargetDirectory(for: workspace) ?? ""
                Text("This moves local folders for projects in \(workspace.name) into \(target) and updates their paths in DevDock.")
            }
        }
    }

    @ViewBuilder
    private var cardStylePicker: some View {
        HStack(spacing: 2) {
            ForEach(ProjectCardStyle.allCases) { style in
                let isSelected = cardStyle == style
                Button {
                    withAnimation(.easeInOut(duration: 0.16)) {
                        try? store.setProjectsCardStyle(style.rawValue)
                    }
                } label: {
                    Image(systemName: style.systemImage)
                        .font(.system(size: 12, weight: isSelected ? .semibold : .regular))
                        .foregroundStyle(isSelected ? Color.white : Color.secondary)
                        .frame(width: 26, height: 22)
                        .background(
                            Capsule(style: .continuous)
                                .fill(isSelected ? Color.accentColor : Color.clear)
                        )
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .help(style.helpText)
                .accessibilityLabel(style.rawValue)
            }
        }
        .padding(3)
        .devDockGlass(
            in: Capsule(style: .continuous),
            interactive: true,
            fallbackFill: Color(nsColor: .textBackgroundColor),
            fallbackBorder: Color.primary.opacity(0.12)
        )
    }

    @ViewBuilder
    private func projectCollection(_ projects: [Project]) -> some View {
        if cardStyle == .list {
            LazyVStack(spacing: 8) {
                ForEach(projects) { project in
                    ProjectCardView(
                        store: store,
                        project: project,
                        showWorkspaceBadge: workspace == nil,
                        cardStyle: .list
                    ) {
                        onSelectProject(project)
                    }
                }
            }
        } else {
            let minWidth: CGFloat = cardStyle == .compact ? 270 : 340
            let gridSpacing: CGFloat = cardStyle == .compact ? 12 : DevDockMetrics.gridSpacing
            LazyVGrid(columns: [GridItem(.adaptive(minimum: minWidth), spacing: gridSpacing)], spacing: gridSpacing) {
                ForEach(projects) { project in
                    ProjectCardView(
                        store: store,
                        project: project,
                        showWorkspaceBadge: workspace == nil,
                        cardStyle: cardStyle
                    ) {
                        onSelectProject(project)
                    }
                }
            }
        }
    }

    @ViewBuilder
    private func ideWorkspaceCard(_ record: IDEWorkspaceRecord) -> some View {
        let parsed = parsedCodeWorkspaces[record.filePath]
        let ide = store.ideConfigurations.first(where: { $0.id == record.ideId })
        let category = store.categories.first(where: { $0.id == record.categoryId })
        let folderCount = parsed?.folders.count ?? 0
        let shortPath = record.filePath.replacingOccurrences(of: NSHomeDirectory(), with: "~")

        SurfaceCard(padding: 16, cornerRadius: DevDockMetrics.cardCornerRadius, topAccentColor: .indigo) {
            VStack(alignment: .leading, spacing: 12) {
                HStack(alignment: .center, spacing: 12) {
                    if record.icon != "square.stack.3d.up.fill" {
                        IconBadge(systemImage: record.icon, color: .indigo, size: 40)
                    } else if let ide {
                        IDEIconView(ide: ide, size: 40)
                    } else {
                        IconBadge(systemImage: record.icon, color: .indigo, size: 40)
                    }
                    VStack(alignment: .leading, spacing: 3) {
                        HStack(spacing: 6) {
                            Text(record.name)
                                .font(.system(size: 15, weight: .semibold))
                                .lineLimit(1)
                            if parsed != nil {
                                Text("\(folderCount) folder\(folderCount == 1 ? "" : "s")")
                                    .font(.system(size: 11, weight: .semibold))
                                    .foregroundStyle(.indigo)
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 2)
                                    .background(Color.indigo.opacity(0.14), in: Capsule(style: .continuous))
                            }
                            if let category {
                                Label(category.name, systemImage: category.icon)
                                    .font(.system(size: 10.5, weight: .medium))
                                    .foregroundStyle(categoryColor(for: category.name))
                                    .padding(.horizontal, 7)
                                    .padding(.vertical, 2)
                                    .background(categoryColor(for: category.name).opacity(0.14), in: Capsule(style: .continuous))
                                    .lineLimit(1)
                            }
                        }
                        HStack(spacing: 6) {
                            Text(ide?.name ?? "Default IDE")
                                .font(.system(size: 12))
                                .foregroundStyle(.secondary)
                            Text("•")
                                .foregroundStyle(.tertiary)
                            Text(URL(fileURLWithPath: record.filePath).lastPathComponent)
                                .font(.system(size: 11.5, design: .monospaced))
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                                .truncationMode(.middle)
                        }
                    }
                    Spacer()
                }

                if let parsed, !parsed.folders.isEmpty {
                    let previewFolders = Array(parsed.folders.prefix(4))
                    HStack(spacing: 6) {
                        ForEach(previewFolders) { folder in
                            HStack(spacing: 4) {
                                Image(systemName: "folder.fill")
                                    .font(.system(size: 10))
                                    .foregroundStyle(.secondary)
                                Text(folder.name)
                                    .font(.system(size: 11, weight: .medium))
                                    .lineLimit(1)
                            }
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(Color.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: DevDockMetrics.chipCornerRadius, style: .continuous))
                        }
                        if parsed.folders.count > 4 {
                            Text("+\(parsed.folders.count - 4)")
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundStyle(.secondary)
                                .padding(.horizontal, 7)
                                .padding(.vertical, 4)
                                .background(Color.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: DevDockMetrics.chipCornerRadius, style: .continuous))
                        }
                    }
                }

                Divider()
                    .opacity(0.5)

                HStack(spacing: 8) {
                    Text(shortPath)
                        .font(.system(size: 11, design: .monospaced))
                        .foregroundStyle(.tertiary)
                        .lineLimit(1)
                        .truncationMode(.middle)
                    Spacer()
                    Button {
                        editingIDEWorkspace = record
                    } label: {
                        Image(systemName: "pencil")
                    }
                    .buttonStyle(DevDockIconButtonStyle(size: 28))
                    .help("Edit IDE Workspace")

                    Button {
                        NSWorkspace.shared.activateFileViewerSelecting([URL(fileURLWithPath: record.filePath)])
                    } label: {
                        Image(systemName: "folder")
                    }
                    .buttonStyle(DevDockIconButtonStyle(size: 28))
                    .help("Reveal .code-workspace in Finder")

                    Button {
                        try? store.deleteIDEWorkspaceRecord(record)
                    } label: {
                        Image(systemName: "trash")
                    }
                    .buttonStyle(DevDockIconButtonStyle(size: 28, isDestructive: true))
                    .help("Remove .code-workspace from Profile")

                    Button {
                        store.openIDEWorkspaceRecord(record)
                    } label: {
                        Label("Open", systemImage: "play.fill")
                    }
                    .buttonStyle(DevDockPrimaryButtonStyle(compact: true))
                }
            }
        }
    }
}
