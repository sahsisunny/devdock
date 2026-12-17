import AppKit
import DevDockCore
import SwiftUI
import UniformTypeIdentifiers

struct ActivityFeedView: View {
    let store: DevDockStore
    let onSelectProject: (Project) -> Void

    @State private var selectedWorkspaceId: String? = nil
    @State private var selectedEventType: ActivityEventType? = nil

    private var filteredLogs: [ActivityLog] {
        store.activityLogs.filter { log in
            if let selectedWorkspaceId, log.workspaceId != selectedWorkspaceId {
                return false
            }
            if let selectedEventType, log.eventType != selectedEventType {
                return false
            }
            return true
        }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Activity Feed")
                        .font(.system(size: 26, weight: .bold, design: .rounded))
                    Text("Timeline of local project launches, status changes, and GitHub sync events.")
                        .font(.system(size: 13))
                        .foregroundStyle(.secondary)
                }

                HStack(spacing: 12) {
                    Picker("Workspace", selection: $selectedWorkspaceId) {
                        Text("All Workspaces").tag(String?.none)
                        ForEach(store.workspaces) { ws in
                            Text(ws.name).tag(String?.some(ws.id))
                        }
                    }
                    .frame(width: 190)

                    Picker("Event Type", selection: $selectedEventType) {
                        Text("All Events").tag(ActivityEventType?.none)
                        ForEach(ActivityEventType.allCases) { type in
                            Text(type.displayName).tag(ActivityEventType?.some(type))
                        }
                    }
                    .frame(width: 190)
                }

                if filteredLogs.isEmpty {
                    SurfaceCard(padding: 36) {
                        ContentUnavailableView(
                            "No Activity Yet",
                            systemImage: "waveform.path.ecg",
                            description: Text("Activity appears here as you create, open, and sync projects.")
                        )
                    }
                } else {
                    SurfaceCard(padding: 0) {
                        VStack(spacing: 0) {
                            ForEach(Array(filteredLogs.enumerated()), id: \.element.id) { idx, log in
                                HStack(spacing: 12) {
                                    Image(systemName: log.eventType.systemImage)
                                        .font(.system(size: 14, weight: .semibold))
                                        .foregroundStyle(log.source == "github" ? .indigo : .blue)
                                        .frame(width: 32, height: 32)
                                        .background((log.source == "github" ? Color.indigo : Color.blue).opacity(0.12), in: Circle())

                                    VStack(alignment: .leading, spacing: 3) {
                                        Text(log.title)
                                            .font(.system(size: 13.5, weight: .medium))
                                        HStack(spacing: 8) {
                                            if !log.detail.isEmpty {
                                                Text(log.detail)
                                                    .font(.system(size: 12))
                                                    .foregroundStyle(.secondary)
                                            }
                                            Text(log.source.uppercased())
                                                .font(.system(size: 9.5, weight: .bold))
                                                .foregroundStyle(.secondary)
                                                .padding(.horizontal, 6)
                                                .padding(.vertical, 2)
                                                .background(Color.primary.opacity(0.06), in: Capsule())
                                        }
                                    }

                                    Spacer()

                                    if let projectId = log.projectId,
                                       let project = store.projects.first(where: { $0.id == projectId }) {
                                        Button("Open") {
                                            onSelectProject(project)
                                        }
                                        .buttonStyle(DevDockSecondaryButtonStyle(compact: true))
                                    }

                                    Text(log.createdAt.relativeFormatted)
                                        .font(.system(size: 11))
                                        .foregroundStyle(.tertiary)
                                        .frame(width: 72, alignment: .trailing)
                                }
                                .padding(.horizontal, 16)
                                .padding(.vertical, 12)

                                if idx < filteredLogs.count - 1 {
                                    Divider().padding(.leading, 60)
                                }
                            }
                        }
                    }
                }
            }
            .padding(24)
        }
    }
}

struct CategoriesManagerView: View {
    let store: DevDockStore
    @State private var newName = ""
    @State private var newIcon = "tag.fill"
    @State private var editingCategory: ProjectCategory? = nil

    @State private var newStatusName = ""
    @State private var newStatusIcon = "circle.fill"
    @State private var newStatusColor = "#3B82F6"
    @State private var newStatusArchived = false
    @State private var editingStatus: ProjectStatus? = nil
    @State private var workspaceSheetMode: WorkspaceSheetMode? = nil
    @State private var deletingWorkspace: Workspace? = nil
    @State private var showImportWorkspaceSheet = false

    private let iconOptions: [(symbol: String, label: String)] = [
        ("globe", "Web / Frontend"),
        ("iphone", "Mobile App"),
        ("server.rack", "Backend / Server"),
        ("network", "API / Microservice"),
        ("square.stack.3d.up.fill", "Full Stack"),
        ("brain.head.profile", "AI / Machine Learning"),
        ("sparkles", "AI Service"),
        ("function", "DSA / Learning"),
        ("gearshape.2.fill", "Automation / DevOps"),
        ("terminal.fill", "CLI / Script"),
        ("cylinder.split.1x2.fill", "Database / Storage"),
        ("lock.shield.fill", "Auth & Security"),
        ("chart.bar.fill", "Analytics / BI"),
        ("tag.fill", "General / Tag")
    ]

    private let statusIconOptions: [(symbol: String, label: String)] = [
        ("lightbulb.fill", "Idea"),
        ("map.fill", "Planning"),
        ("hammer.fill", "In Progress"),
        ("pause.circle.fill", "On Hold"),
        ("checkmark.seal.fill", "Completed"),
        ("archivebox.fill", "Archived"),
        ("eye.fill", "In Review"),
        ("flame.fill", "Priority"),
        ("circle.fill", "Default Dot")
    ]

    private let colorOptions = ["#A855F7", "#06B6D4", "#3B82F6", "#F59E0B", "#10B981", "#EF4444", "#EC4899", "#6B7280"]

    private let presetCategories: [(name: String, icon: String)] = [
        ("DevOps / Cloud", "cloud.fill"),
        ("Desktop App", "laptopcomputer"),
        ("Frontend / UI", "macwindow"),
        ("Database / Data", "cylinder.split.1x2.fill"),
        ("Auth & Security", "lock.shield.fill"),
        ("Analytics / BI", "chart.bar.fill"),
        ("CLI / Developer Tool", "terminal.fill"),
        ("Microservice", "network"),
        ("Package / SDK", "shippingbox.fill"),
        ("Docs / Knowledge Base", "doc.text.fill")
    ]

    private let presetStatuses: [(name: String, icon: String, colorHex: String, isArchived: Bool)] = [
        ("In Review", "eye.fill", "#06B6D4", false),
        ("Testing / QA", "checkmark.circle.fill", "#10B981", false),
        ("Blocked", "exclamationmark.triangle.fill", "#EF4444", false),
        ("Staging", "cloud.fill", "#A855F7", false),
        ("Deployed / Live", "bolt.fill", "#10B981", false),
        ("Maintenance", "wrench.and.screwdriver.fill", "#F59E0B", false),
        ("Deprecated", "xmark.octagon.fill", "#6B7280", true)
    ]

    private var missingPresetCategories: [(name: String, icon: String)] {
        presetCategories.filter { preset in
            !store.categories.contains(where: { $0.name.caseInsensitiveCompare(preset.name) == .orderedSame })
        }
    }

    private var missingPresetStatuses: [(name: String, icon: String, colorHex: String, isArchived: Bool)] {
        presetStatuses.filter { preset in
            !store.statuses.contains(where: { $0.name.caseInsensitiveCompare(preset.name) == .orderedSame })
        }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DevDockMetrics.sectionSpacing) {
                PageHeader(
                    title: "Profiles, Categories & Statuses",
                    subtitle: "Create, edit, and organize profiles, project categories, and lifecycle statuses.",
                    icon: "square.stack.3d.up.fill",
                    iconColor: .accentColor
                ) {
                    Button {
                        showImportWorkspaceSheet = true
                    } label: {
                        Label("Add .code-workspace", systemImage: "square.and.arrow.down")
                    }
                    .buttonStyle(DevDockSecondaryButtonStyle())

                    Button {
                        workspaceSheetMode = .create
                    } label: {
                        Label("New Profile", systemImage: "plus")
                    }
                    .buttonStyle(DevDockPrimaryButtonStyle())
                }

                // MARK: Profiles
                VStack(alignment: .leading, spacing: 14) {
                    SectionHeader(title: "Profiles", systemImage: "folder.fill", color: .blue)

                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 320), spacing: 12)], spacing: 12) {
                        ForEach(store.workspaces.filter { !$0.isArchived }) { ws in
                            let projectCount = store.projects(in: ws.id).count
                            let folderCount = store.workspaceFolderCount(for: ws.id)
                            let ghAccount = store.connectedAccounts.first(where: { $0.id == ws.defaultGitHubAccountId })
                            let wsTarget = store.workspaceTargetDirectory(for: ws)

                            SurfaceCard(padding: 14, cornerRadius: DevDockMetrics.cardCornerRadius, topAccentColor: Color(hex: ws.colorHex)) {
                                VStack(alignment: .leading, spacing: 10) {
                                    HStack(spacing: 12) {
                                        IconBadge(systemImage: ws.icon, color: Color(hex: ws.colorHex), size: 38)
                                        VStack(alignment: .leading, spacing: 2) {
                                            Text(ws.name)
                                                .font(.system(size: 14.5, weight: .semibold))
                                            Text("\(projectCount) project\(projectCount == 1 ? "" : "s") • \(folderCount) folder\(folderCount == 1 ? "" : "s")")
                                                .font(.system(size: 11.5))
                                                .foregroundStyle(.secondary)
                                        }
                                        Spacer()
                                        Button {
                                            workspaceSheetMode = .edit(ws)
                                        } label: {
                                            Image(systemName: "pencil")
                                                .foregroundStyle(.secondary)
                                                .frame(width: 26, height: 26)
                                        }
                                        .buttonStyle(.plain)
                                        .help("Edit Profile")

                                        Button(role: .destructive) {
                                            deletingWorkspace = ws
                                        } label: {
                                            Image(systemName: "trash")
                                                .foregroundStyle(projectCount > 0 ? Color.secondary.opacity(0.4) : Color.red.opacity(0.85))
                                                .frame(width: 26, height: 26)
                                        }
                                        .buttonStyle(.plain)
                                        .disabled(projectCount > 0)
                                        .help(projectCount > 0
                                              ? "Remove or move all \(projectCount) project\(projectCount == 1 ? "" : "s") first to delete this workspace."
                                              : "Delete Workspace")
                                    }

                                    if !ws.description.isEmpty {
                                        Text(ws.description)
                                            .font(.system(size: 12))
                                            .foregroundStyle(.secondary)
                                            .lineLimit(1)
                                    }

                                    HStack(spacing: 10) {
                                        if let ghAccount {
                                            Label("@\(ghAccount.accountName)", systemImage: "person.badge.key.fill")
                                                .font(.system(size: 11, weight: .medium))
                                                .foregroundStyle(.indigo)
                                        }
                                        if let wsTarget {
                                            Label(wsTarget, systemImage: "folder")
                                                .font(.system(size: 11, design: .monospaced))
                                                .foregroundStyle(.secondary)
                                                .lineLimit(1)
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                Divider()

                // MARK: Categories
                VStack(alignment: .leading, spacing: 14) {
                    SectionHeader(title: "Project Categories", systemImage: "tag.fill", color: .accentColor)

                    SurfaceCard(padding: 16) {
                        HStack(spacing: 10) {
                            IconBadge(systemImage: newIcon, color: .accentColor, size: 34)
                            DevDockSelectBox(maxWidth: 180) {
                                Picker("Icon", selection: $newIcon) {
                                    if newIcon.hasPrefix("/") {
                                        Text("Custom Image").tag(newIcon)
                                    }
                                    ForEach(iconOptions, id: \.symbol) { option in
                                        Label(option.label, systemImage: option.symbol).tag(option.symbol)
                                    }
                                }
                            }

                            Button("Image…") {
                                if let path = pickAndStoreCustomIconImage() {
                                    newIcon = path
                                }
                            }
                            .buttonStyle(DevDockSecondaryButtonStyle())

                            TextField("New category name (e.g. DevOps, Desktop App)", text: $newName)
                                .textFieldStyle(DevDockTextFieldStyle())

                            Button("Add Category") {
                                let trimmed = newName.trimmingCharacters(in: .whitespacesAndNewlines)
                                guard !trimmed.isEmpty else { return }
                                try? store.createCategory(name: trimmed, icon: newIcon)
                                newName = ""
                                newIcon = "tag.fill"
                            }
                            .buttonStyle(DevDockPrimaryButtonStyle())
                            .disabled(newName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                        }
                    }

                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 250), spacing: 12)], spacing: 12) {
                        ForEach(store.categories) { cat in
                            let count = store.projects.filter { $0.categoryId == cat.id }.count
                            SurfaceCard(padding: 14) {
                                HStack(spacing: 12) {
                                    IconBadge(systemImage: cat.icon, color: .accentColor, size: 36)
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(cat.name)
                                            .font(.system(size: 14, weight: .semibold))
                                        Text("\(count) project\(count == 1 ? "" : "s")")
                                            .font(.system(size: 11.5))
                                            .foregroundStyle(.secondary)
                                    }
                                    Spacer()
                                    Button {
                                        editingCategory = cat
                                    } label: {
                                        Image(systemName: "pencil")
                                            .foregroundStyle(.secondary)
                                    }
                                    .buttonStyle(.plain)
                                    .help("Edit Category")

                                    Button(role: .destructive) {
                                        try? store.deleteCategory(cat)
                                    } label: {
                                        Image(systemName: "trash")
                                            .foregroundStyle(.secondary)
                                    }
                                    .buttonStyle(.plain)
                                    .help("Delete Category")
                                }
                            }
                        }
                    }

                    if !missingPresetCategories.isEmpty {
                        SurfaceCard(padding: 14) {
                            VStack(alignment: .leading, spacing: 10) {
                                HStack {
                                    Text("Suggested Categories (Click to Add)")
                                        .font(.system(size: 12, weight: .semibold))
                                        .foregroundStyle(.secondary)
                                    Spacer()
                                    Button("Add All (\(missingPresetCategories.count))") {
                                        for preset in missingPresetCategories {
                                            try? store.createCategory(name: preset.name, icon: preset.icon)
                                        }
                                    }
                                    .buttonStyle(DevDockSecondaryButtonStyle(compact: true))
                                }
                                ScrollView(.horizontal, showsIndicators: false) {
                                    HStack(spacing: 8) {
                                        ForEach(missingPresetCategories, id: \.name) { preset in
                                            Button {
                                                try? store.createCategory(name: preset.name, icon: preset.icon)
                                            } label: {
                                                Label(preset.name, systemImage: preset.icon)
                                                    .font(.system(size: 12, weight: .medium))
                                                    .padding(.horizontal, 10)
                                                    .padding(.vertical, 6)
                                                    .background(Color.primary.opacity(0.05), in: Capsule())
                                                    .overlay(Capsule().strokeBorder(Color.primary.opacity(0.10), lineWidth: 1))
                                            }
                                            .buttonStyle(.plain)
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                Divider()

                // MARK: Statuses
                VStack(alignment: .leading, spacing: 14) {
                    SectionHeader(title: "Lifecycle Statuses", systemImage: "flag.fill", color: .blue)

                    SurfaceCard(padding: 16) {
                        HStack(spacing: 10) {
                            DevDockSelectBox(maxWidth: 145) {
                                Picker("Icon", selection: $newStatusIcon) {
                                    ForEach(statusIconOptions, id: \.symbol) { option in
                                        Label(option.label, systemImage: option.symbol).tag(option.symbol)
                                    }
                                }
                            }

                            HStack(spacing: 5) {
                                ForEach(colorOptions, id: \.self) { hex in
                                    Circle()
                                        .fill(Color(hex: hex))
                                        .frame(width: 16, height: 16)
                                        .overlay(
                                            Circle().strokeBorder(.white, lineWidth: newStatusColor == hex ? 2 : 0)
                                        )
                                        .onTapGesture { newStatusColor = hex }
                                }
                            }

                            TextField("New status (e.g. In Review, Blocked)", text: $newStatusName)
                                .textFieldStyle(DevDockTextFieldStyle())

                            Toggle("Hidden/Archived", isOn: $newStatusArchived)
                                .toggleStyle(.checkbox)
                                .font(.system(size: 12.5))

                            Button("Add Status") {
                                let trimmed = newStatusName.trimmingCharacters(in: .whitespacesAndNewlines)
                                guard !trimmed.isEmpty else { return }
                                let nextOrder = (store.statuses.map(\.sortOrder).max() ?? 5) + 1
                                let status = ProjectStatus(
                                    name: trimmed,
                                    systemImage: newStatusIcon,
                                    colorHex: newStatusColor,
                                    isArchived: newStatusArchived,
                                    sortOrder: nextOrder
                                )
                                try? store.saveStatus(status)
                                newStatusName = ""
                                newStatusArchived = false
                            }
                            .buttonStyle(DevDockPrimaryButtonStyle())
                            .disabled(newStatusName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                        }
                    }

                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 250), spacing: 12)], spacing: 12) {
                        ForEach(store.statuses) { st in
                            let count = store.projects.filter { $0.status.id == st.id }.count
                            SurfaceCard(padding: 14) {
                                HStack(spacing: 12) {
                                    IconBadge(systemImage: st.systemImage, color: Color(hex: st.colorHex), size: 36)
                                    VStack(alignment: .leading, spacing: 2) {
                                        HStack(spacing: 6) {
                                            Text(st.name)
                                                .font(.system(size: 14, weight: .semibold))
                                            if st.isArchived {
                                                Text("Archived")
                                                    .font(.system(size: 10, weight: .semibold))
                                                    .foregroundStyle(.secondary)
                                                    .padding(.horizontal, 5)
                                                    .padding(.vertical, 2)
                                                    .background(Color.primary.opacity(0.06), in: Capsule())
                                            }
                                        }
                                        Text("\(count) project\(count == 1 ? "" : "s")")
                                            .font(.system(size: 11.5))
                                            .foregroundStyle(.secondary)
                                    }
                                    Spacer()
                                    Button {
                                        editingStatus = st
                                    } label: {
                                        Image(systemName: "pencil")
                                            .foregroundStyle(.secondary)
                                    }
                                    .buttonStyle(.plain)
                                    .help("Edit Status")

                                    Button(role: .destructive) {
                                        try? store.deleteStatus(st)
                                    } label: {
                                        Image(systemName: "trash")
                                            .foregroundStyle(.secondary)
                                    }
                                    .buttonStyle(.plain)
                                    .help("Delete Status")
                                }
                            }
                        }
                    }

                    if !missingPresetStatuses.isEmpty {
                        SurfaceCard(padding: 14) {
                            VStack(alignment: .leading, spacing: 10) {
                                HStack {
                                    Text("Suggested Statuses (Click to Add)")
                                        .font(.system(size: 12, weight: .semibold))
                                        .foregroundStyle(.secondary)
                                    Spacer()
                                    Button("Add All (\(missingPresetStatuses.count))") {
                                        var nextOrder = (store.statuses.map(\.sortOrder).max() ?? 5) + 1
                                        for preset in missingPresetStatuses {
                                            let status = ProjectStatus(
                                                name: preset.name,
                                                systemImage: preset.icon,
                                                colorHex: preset.colorHex,
                                                isArchived: preset.isArchived,
                                                sortOrder: nextOrder
                                            )
                                            try? store.saveStatus(status)
                                            nextOrder += 1
                                        }
                                    }
                                    .buttonStyle(DevDockSecondaryButtonStyle(compact: true))
                                }
                                ScrollView(.horizontal, showsIndicators: false) {
                                    HStack(spacing: 8) {
                                        ForEach(missingPresetStatuses, id: \.name) { preset in
                                            Button {
                                                let nextOrder = (store.statuses.map(\.sortOrder).max() ?? 5) + 1
                                                let status = ProjectStatus(
                                                    name: preset.name,
                                                    systemImage: preset.icon,
                                                    colorHex: preset.colorHex,
                                                    isArchived: preset.isArchived,
                                                    sortOrder: nextOrder
                                                )
                                                try? store.saveStatus(status)
                                            } label: {
                                                Label(preset.name, systemImage: preset.icon)
                                                    .font(.system(size: 12, weight: .medium))
                                                    .foregroundStyle(Color(hex: preset.colorHex))
                                                    .padding(.horizontal, 10)
                                                    .padding(.vertical, 6)
                                                    .background(Color(hex: preset.colorHex).opacity(0.10), in: Capsule())
                                                    .overlay(Capsule().strokeBorder(Color(hex: preset.colorHex).opacity(0.24), lineWidth: 1))
                                            }
                                            .buttonStyle(.plain)
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
            .padding(24)
        }
        .sheet(item: $editingCategory) { cat in
            CategoryEditorSheet(store: store, category: cat, iconOptions: iconOptions)
        }
        .sheet(item: $editingStatus) { st in
            StatusEditorSheet(store: store, status: st, iconOptions: statusIconOptions, colorOptions: colorOptions)
        }
        .sheet(item: $workspaceSheetMode) { mode in
            WorkspaceEditorSheet(store: store, existing: mode.existing)
        }
        .sheet(isPresented: $showImportWorkspaceSheet) {
            ImportCodeWorkspaceSheet(store: store, defaultProfileId: nil) {}
        }
        .confirmationDialog(
            "Delete Workspace \"\(deletingWorkspace?.name ?? "")\"?",
            isPresented: Binding(
                get: { deletingWorkspace != nil },
                set: { if !$0 { deletingWorkspace = nil } }
            ),
            titleVisibility: .visible
        ) {
            Button("Delete Workspace", role: .destructive) {
                if let ws = deletingWorkspace {
                    try? store.deleteWorkspace(ws)
                }
                deletingWorkspace = nil
            }
            Button("Cancel", role: .cancel) { deletingWorkspace = nil }
        } message: {
            Text("This removes the empty workspace metadata from DevDock.")
        }
    }
}

struct CategoryEditorSheet: View {
    let store: DevDockStore
    let category: ProjectCategory
    let iconOptions: [(symbol: String, label: String)]

    @Environment(\.dismiss) private var dismiss
    @State private var name: String
    @State private var icon: String

    init(store: DevDockStore, category: ProjectCategory, iconOptions: [(symbol: String, label: String)]) {
        self.store = store
        self.category = category
        self.iconOptions = iconOptions
        _name = State(initialValue: category.name)
        _icon = State(initialValue: category.icon)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 12) {
                IconBadge(systemImage: icon, color: .accentColor, size: 38)
                Text("Edit Category")
                    .font(.system(size: 18, weight: .bold, design: .rounded))
            }

            VStack(alignment: .leading, spacing: 12) {
                DevDockFormRow("Name") {
                    TextField("Category Name", text: $name)
                        .textFieldStyle(DevDockTextFieldStyle())
                }
                DevDockFormRow("Icon") {
                    HStack(spacing: 10) {
                        DevDockSelectBox {
                            Picker("", selection: $icon) {
                                if icon.hasPrefix("/") {
                                    Text("Custom Image").tag(icon)
                                } else if !iconOptions.contains(where: { $0.symbol == icon }) {
                                    Label(icon, systemImage: icon).tag(icon)
                                }
                                ForEach(iconOptions, id: \.symbol) { option in
                                    Label(option.label, systemImage: option.symbol).tag(option.symbol)
                                }
                            }
                        }
                        Button("Choose Image…") {
                            if let path = pickAndStoreCustomIconImage() {
                                icon = path
                            }
                        }
                        .buttonStyle(DevDockSecondaryButtonStyle())
                    }
                }
            }
            .padding(16)
            .background(Color.primary.opacity(0.03), in: RoundedRectangle(cornerRadius: DevDockMetrics.cardCornerRadius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: DevDockMetrics.cardCornerRadius, style: .continuous)
                    .strokeBorder(Color.primary.opacity(0.08), lineWidth: 1)
            )

            HStack {
                Spacer()
                Button("Cancel") { dismiss() }
                    .buttonStyle(DevDockSecondaryButtonStyle())
                Button("Save") {
                    var updated = category
                    updated.name = name.trimmingCharacters(in: .whitespacesAndNewlines)
                    updated.icon = icon
                    try? store.saveCategory(updated)
                    dismiss()
                }
                .buttonStyle(DevDockPrimaryButtonStyle())
                .disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
        .padding(20)
        .frame(width: 440, height: 270)
        .dismissOnEscape()
        .onAppear {
            name = category.name
            icon = category.icon
        }
    }
}

struct StatusEditorSheet: View {
    let store: DevDockStore
    let status: ProjectStatus
    let iconOptions: [(symbol: String, label: String)]
    let colorOptions: [String]

    @Environment(\.dismiss) private var dismiss
    @State private var name: String
    @State private var icon: String
    @State private var colorHex: String
    @State private var isArchived: Bool

    init(store: DevDockStore, status: ProjectStatus, iconOptions: [(symbol: String, label: String)], colorOptions: [String]) {
        self.store = store
        self.status = status
        self.iconOptions = iconOptions
        self.colorOptions = colorOptions
        _name = State(initialValue: status.name)
        _icon = State(initialValue: status.systemImage)
        _colorHex = State(initialValue: status.colorHex)
        _isArchived = State(initialValue: status.isArchived)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 12) {
                IconBadge(systemImage: icon, color: Color(hex: colorHex), size: 38)
                Text("Edit Status")
                    .font(.system(size: 18, weight: .bold, design: .rounded))
            }

            VStack(alignment: .leading, spacing: 12) {
                DevDockFormRow("Name") {
                    TextField("Status Name", text: $name)
                        .textFieldStyle(DevDockTextFieldStyle())
                }
                DevDockFormRow("Icon") {
                    DevDockSelectBox {
                        Picker("", selection: $icon) {
                            if !iconOptions.contains(where: { $0.symbol == icon }) {
                                Label(icon, systemImage: icon).tag(icon)
                            }
                            ForEach(iconOptions, id: \.symbol) { option in
                                Label(option.label, systemImage: option.symbol).tag(option.symbol)
                            }
                        }
                    }
                }
                DevDockFormRow("Color") {
                    HStack(spacing: 10) {
                        ForEach(colorOptions, id: \.self) { hex in
                            Circle()
                                .fill(Color(hex: hex))
                                .frame(width: 20, height: 20)
                                .overlay(Circle().strokeBorder(.white, lineWidth: colorHex == hex ? 2.5 : 0))
                                .onTapGesture { colorHex = hex }
                        }
                    }
                }
                Toggle("Hide from normal active views (Archived)", isOn: $isArchived)
                    .font(.system(size: 13))
            }
            .padding(16)
            .background(Color.primary.opacity(0.03), in: RoundedRectangle(cornerRadius: DevDockMetrics.cardCornerRadius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: DevDockMetrics.cardCornerRadius, style: .continuous)
                    .strokeBorder(Color.primary.opacity(0.08), lineWidth: 1)
            )

            HStack {
                Spacer()
                Button("Cancel") { dismiss() }
                    .buttonStyle(DevDockSecondaryButtonStyle())
                Button("Save") {
                    var updated = status
                    updated.name = name.trimmingCharacters(in: .whitespacesAndNewlines)
                    updated.systemImage = icon
                    updated.colorHex = colorHex
                    updated.isArchived = isArchived
                    try? store.saveStatus(updated)
                    dismiss()
                }
                .buttonStyle(DevDockPrimaryButtonStyle())
                .disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
        .padding(20)
        .frame(width: 440, height: 340)
        .dismissOnEscape()
        .onAppear {
            name = status.name
            icon = status.systemImage
            colorHex = status.colorHex
            isArchived = status.isArchived
        }
    }
}

struct ConnectedAccountsView: View {
    let store: DevDockStore
    @State private var showConnectSheet = false
    @State private var isConnectingLocal = false
    @State private var localError: String? = nil
    @State private var localGitUser: (name: String?, email: String?) = (nil, nil)

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DevDockMetrics.sectionSpacing) {
                PageHeader(
                    title: "Connected Accounts",
                    subtitle: "Use your local Mac Git / GitHub CLI (`gh`) session or connect a token in macOS Keychain.",
                    icon: "person.badge.key.fill",
                    iconColor: .indigo
                ) {
                    Button {
                        Task { await connectLocal() }
                    } label: {
                        if isConnectingLocal {
                            ProgressView().controlSize(.small)
                        } else {
                            Label("Use Local Account", systemImage: "terminal.fill")
                        }
                    }
                    .buttonStyle(DevDockPrimaryButtonStyle())
                    .disabled(isConnectingLocal)

                    Button {
                        showConnectSheet = true
                    } label: {
                        Label("Add Token", systemImage: "key.fill")
                    }
                    .buttonStyle(DevDockSecondaryButtonStyle())
                }

                // Local Git Identity Card
                SurfaceCard(padding: 16) {
                    HStack(spacing: 14) {
                        IconBadge(systemImage: "laptopcomputer", color: .teal, size: 42)
                        VStack(alignment: .leading, spacing: 3) {
                            Text("Local Mac Git Identity")
                                .font(.system(size: 14.5, weight: .semibold))
                            if let name = localGitUser.name {
                                Text("\(name)\(localGitUser.email.map { " <\($0)>" } ?? "")")
                                    .font(.system(size: 12))
                                    .foregroundStyle(.secondary)
                            } else {
                                Text("No global git user.name configured")
                                    .font(.system(size: 12))
                                    .foregroundStyle(.secondary)
                            }
                            if let localError {
                                Text(localError)
                                    .font(.system(size: 11.5))
                                    .foregroundStyle(.orange)
                            }
                        }
                        Spacer()
                        Button("Import All Local Accounts") {
                            Task { await connectLocal() }
                        }
                        .buttonStyle(DevDockSecondaryButtonStyle())
                        .disabled(isConnectingLocal)
                    }
                }

                if store.connectedAccounts.isEmpty {
                    SurfaceCard(padding: 36) {
                        ContentUnavailableView {
                            Label("No Connected GitHub Accounts", systemImage: "person.badge.key.fill")
                        } description: {
                            Text("Click \"Use Local Account\" to import your existing `gh` / Git credentials, or add a Personal Access Token.")
                        } actions: {
                            Button("Use Local GitHub Account") {
                                Task { await connectLocal() }
                            }
                            .buttonStyle(DevDockPrimaryButtonStyle())
                        }
                    }
                } else {
                    ForEach(store.connectedAccounts) { account in
                        SurfaceCard(padding: 16) {
                            HStack(spacing: 14) {
                                IconBadge(systemImage: "person.crop.circle.fill", color: .indigo, size: 44)
                                VStack(alignment: .leading, spacing: 3) {
                                    HStack(spacing: 8) {
                                        Text(account.accountName)
                                            .font(.system(size: 16, weight: .semibold))
                                        StatusPill(title: account.provider.capitalized, systemImage: "checkmark.shield.fill", color: .green)
                                    }
                                    Text("Keychain Ref: \(account.credentialReference)")
                                        .font(.system(size: 11, design: .monospaced))
                                        .foregroundStyle(.secondary)
                                }
                                Spacer()
                                Button("Disconnect", role: .destructive) {
                                    try? store.disconnectAccount(account)
                                }
                                .buttonStyle(DevDockSecondaryButtonStyle())
                            }
                        }
                    }
                }
            }
            .padding(24)
        }
        .sheet(isPresented: $showConnectSheet) {
            ConnectGitHubSheet(store: store)
        }
        .task {
            localGitUser = await Task.detached(priority: .utility) {
                LocalGitService.localGitUserInfo()
            }.value
        }
    }

    private func connectLocal() async {
        isConnectingLocal = true
        localError = nil
        do {
            _ = try await store.connectAllLocalGitHubAccounts()
        } catch {
            localError = "No active `gh` or Git credential found on this Mac. Run `gh auth login` in Terminal or add a token manually."
        }
        isConnectingLocal = false
    }
}

struct AppSettingsView: View {
    let store: DevDockStore
    @Binding var appearanceMode: AppearanceMode
    @State private var customIDEName = ""
    @State private var customIDEPath = ""
    @State private var customIDECLI = ""
    @State private var customIDEIcon = "chevron.left.forwardslash.chevron.right"
    @State private var editingIDE: IDEConfiguration? = nil
    @State private var showRestoreConfirm = false
    @State private var pendingRestoreURL: URL? = nil
    @State private var showResetConfirm = false
    @State private var showClearCacheConfirm = false
    @State private var showOrganizeAllConfirm = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DevDockMetrics.sectionSpacing) {
                PageHeader(
                    title: "Settings",
                    subtitle: "Appearance, Apple Intelligence, installed IDEs, backups, and data management.",
                    icon: "gearshape.fill",
                    iconColor: .secondary
                )

                // Appearance & Apple Intelligence
                SurfaceCard(padding: 18) {
                    VStack(alignment: .leading, spacing: 14) {
                        SectionHeader(title: "Appearance & Intelligence", systemImage: "paintbrush.fill", color: .purple)

                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Theme")
                                    .font(.system(size: 13.5, weight: .medium))
                                Text("Choose light, dark, or match macOS system appearance.")
                                    .font(.system(size: 11.5))
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            Picker("Theme", selection: $appearanceMode) {
                                ForEach(AppearanceMode.allCases) { mode in
                                    Text(mode.displayName).tag(mode)
                                }
                            }
                            .pickerStyle(.segmented)
                            .labelsHidden()
                            .frame(width: 240)
                            .onChange(of: appearanceMode) { _, newValue in
                                try? store.database.setSetting(newValue.rawValue, forKey: "appearance_mode")
                            }
                        }

                        Divider()

                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("On-Device Apple Intelligence")
                                    .font(.system(size: 13.5, weight: .medium))
                                Text(ProjectSuggestionService.availabilityDescription())
                                    .font(.system(size: 11.5))
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            StatusPill(
                                title: ProjectSuggestionService.isAppleIntelligenceAvailable ? "Ready" : "Heuristic Mode",
                                systemImage: "sparkles",
                                color: ProjectSuggestionService.isAppleIntelligenceAvailable ? .purple : .secondary
                            )
                        }
                    }
                }

                // Menu Bar Status Widget
                SurfaceCard(padding: 18, topAccentColor: .blue) {
                    VStack(alignment: .leading, spacing: 14) {
                        HStack(alignment: .center, spacing: 12) {
                            SectionHeader(title: "Menu Bar Status Widget", systemImage: "dock.rectangle", color: .blue)
                            Spacer()
                            Toggle("Show in Menu Bar", isOn: Binding(
                                get: { store.widgetConfig.showStatusBarWidget },
                                set: { value in updateWidgetConfig { $0.showStatusBarWidget = value } }
                            ))
                            .toggleStyle(.switch)
                            .labelsHidden()
                            .help("Show or hide the DevDock icon in the macOS menu bar")
                        }

                        Text("Quick-launch projects and copy pinned notes directly from the top-right macOS menu bar.")
                            .font(.system(size: 12))
                            .foregroundStyle(.secondary)

                        Divider().opacity(0.5)

                        Group {
                            HStack(spacing: 16) {
                                VStack(alignment: .leading, spacing: 6) {
                                    Text("Profile Filter")
                                        .font(.system(size: 12, weight: .medium))
                                        .foregroundStyle(.secondary)
                                    DevDockSelectBox {
                                        Picker("Menu Bar Profile Filter", selection: Binding(
                                            get: { store.widgetConfig.statusBarWorkspaceFilterId },
                                            set: { value in updateWidgetConfig { $0.statusBarWorkspaceFilterId = value } }
                                        )) {
                                            Text("All Profiles").tag(String?.none)
                                            ForEach(store.workspaces.filter { !$0.isArchived }) { ws in
                                                Text(ws.name).tag(Optional(ws.id))
                                            }
                                        }
                                    }
                                }

                                VStack(alignment: .leading, spacing: 6) {
                                    Text("Items per Section")
                                        .font(.system(size: 12, weight: .medium))
                                        .foregroundStyle(.secondary)
                                    DevDockSelectBox {
                                        Picker("Menu Bar Item Limit", selection: Binding(
                                            get: { store.widgetConfig.maxProjectsInStatusBar },
                                            set: { value in updateWidgetConfig { $0.maxProjectsInStatusBar = value } }
                                        )) {
                                            ForEach([3, 5, 8, 10], id: \.self) { count in
                                                Text("\(count) items").tag(count)
                                            }
                                        }
                                    }
                                }
                            }

                        Toggle("Show open count badges (e.g. 12×)", isOn: Binding(
                            get: { store.widgetConfig.statusBarShowOpenCounts },
                            set: { value in updateWidgetConfig { $0.statusBarShowOpenCounts = value } }
                        ))
                        .toggleStyle(.checkbox)
                        .font(.system(size: 12.5))

                        widgetSelectedProjectsControl(isStatusBar: true)

                        VStack(alignment: .leading, spacing: 8) {
                                Text("Sections to Display")
                                    .font(.system(size: 12, weight: .semibold))
                                    .foregroundStyle(.secondary)
                                LazyVGrid(
                                    columns: [
                                        GridItem(.flexible(), alignment: .leading),
                                        GridItem(.flexible(), alignment: .leading)
                                    ],
                                    spacing: 8
                                ) {
                                    ForEach(WidgetSectionKind.allCases) { section in
                                        Toggle(isOn: widgetSectionBinding(section, isStatusBar: true)) {
                                            Label(section.displayName, systemImage: section.systemImage)
                                                .font(.system(size: 12.5))
                                        }
                                        .toggleStyle(.checkbox)
                                    }
                                }
                            }
                        }
                        .disabled(!store.widgetConfig.showStatusBarWidget)
                        .opacity(store.widgetConfig.showStatusBarWidget ? 1.0 : 0.55)
                    }
                }

                // macOS Desktop / Home Screen Widget
                SurfaceCard(padding: 18, topAccentColor: .purple) {
                    VStack(alignment: .leading, spacing: 14) {
                        HStack(alignment: .center, spacing: 8) {
                            SectionHeader(title: "macOS Desktop Widget", systemImage: "macwindow.on.rectangle", color: .purple)
                            Spacer()
                            Button {
                                store.syncDesktopWidgetSnapshot()
                                store.lastBannerMessage = DevDockStore.BannerMessage(
                                    title: "Desktop Widget Refreshed",
                                    detail: "Updated widget snapshot and reloaded timelines.",
                                    isError: false
                                )
                            } label: {
                                Label("Refresh Widget", systemImage: "arrow.clockwise")
                            }
                            .buttonStyle(DevDockSecondaryButtonStyle(compact: true))
                        }

                        HStack(spacing: 8) {
                            Image(systemName: "info.circle.fill")
                                .font(.system(size: 12))
                                .foregroundStyle(.purple)
                            Text("To place on your Mac Home Screen: right-click the Desktop → Edit Widgets… and search for DevDock.")
                                .font(.system(size: 11.5))
                                .foregroundStyle(.secondary)
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 8)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(Color.purple.opacity(0.08), in: RoundedRectangle(cornerRadius: 8, style: .continuous))

                        Divider().opacity(0.5)

                        HStack(spacing: 16) {
                            VStack(alignment: .leading, spacing: 6) {
                                Text("Profile Filter")
                                    .font(.system(size: 12, weight: .medium))
                                    .foregroundStyle(.secondary)
                                DevDockSelectBox {
                                    Picker("Desktop Widget Profile Filter", selection: Binding(
                                        get: { store.widgetConfig.desktopWorkspaceFilterId },
                                        set: { value in updateWidgetConfig { $0.desktopWorkspaceFilterId = value } }
                                    )) {
                                        Text("All Profiles").tag(String?.none)
                                        ForEach(store.workspaces.filter { !$0.isArchived }) { ws in
                                            Text(ws.name).tag(Optional(ws.id))
                                        }
                                    }
                                }
                            }

                            VStack(alignment: .leading, spacing: 6) {
                                Text("Items per Section")
                                    .font(.system(size: 12, weight: .medium))
                                    .foregroundStyle(.secondary)
                                DevDockSelectBox {
                                    Picker("Desktop Widget Limit", selection: Binding(
                                        get: { store.widgetConfig.maxProjectsInDashboard },
                                        set: { value in updateWidgetConfig { $0.maxProjectsInDashboard = value } }
                                    )) {
                                        ForEach([3, 4, 6, 8], id: \.self) { count in
                                            Text("\(count) items").tag(count)
                                        }
                                    }
                                }
                            }
                        }

                        Toggle("Show open count badges (e.g. 12×)", isOn: Binding(
                            get: { store.widgetConfig.desktopShowOpenCounts },
                            set: { value in updateWidgetConfig { $0.desktopShowOpenCounts = value } }
                        ))
                        .toggleStyle(.checkbox)
                        .font(.system(size: 12.5))

                        widgetSelectedProjectsControl(isStatusBar: false)

                        VStack(alignment: .leading, spacing: 8) {
                            Text("Sections to Display")
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundStyle(.secondary)
                            LazyVGrid(
                                columns: [
                                    GridItem(.flexible(), alignment: .leading),
                                    GridItem(.flexible(), alignment: .leading)
                                ],
                                spacing: 8
                            ) {
                                ForEach(WidgetSectionKind.allCases) { section in
                                    Toggle(isOn: widgetSectionBinding(section, isStatusBar: false)) {
                                        Label(section.displayName, systemImage: section.systemImage)
                                            .font(.system(size: 12.5))
                                    }
                                    .toggleStyle(.checkbox)
                                }
                            }
                        }
                    }
                }

                // Configured IDEs
                SurfaceCard(padding: 16) {
                    VStack(alignment: .leading, spacing: 14) {
                        HStack {
                            Text("Installed IDEs")
                                .font(.system(size: 15, weight: .semibold))
                            Spacer()
                            Text("\(store.installedIDEs.count) detected")
                                .font(.system(size: 12))
                                .foregroundStyle(.secondary)
                        }

                        if store.installedIDEs.isEmpty {
                            Text("No supported IDEs were detected on this Mac. You can add a custom IDE below.")
                                .font(.system(size: 12.5))
                                .foregroundStyle(.secondary)
                        } else {
                            ForEach(store.installedIDEs) { ide in
                                HStack(spacing: 12) {
                                    IDEIconView(ide: ide, size: 28)
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(ide.name)
                                            .font(.system(size: 13.5, weight: .medium))
                                        Text(ide.applicationPath ?? ide.cliCommand ?? "Detected")
                                            .font(.system(size: 11, design: .monospaced))
                                            .foregroundStyle(.secondary)
                                    }
                                    Spacer()
                                    StatusPill(
                                        title: "Installed",
                                        systemImage: "checkmark.circle.fill",
                                        color: .green
                                    )
                                    Button("Edit") {
                                        editingIDE = ide
                                    }
                                    .buttonStyle(DevDockSecondaryButtonStyle(compact: true))

                                    if !ide.isBuiltIn {
                                        Button(role: .destructive) {
                                            try? store.deleteIDE(ide)
                                        } label: {
                                            Image(systemName: "trash")
                                        }
                                        .buttonStyle(.plain)
                                    }
                                }
                                .padding(.vertical, 4)
                            }
                        }

                        Divider()

                        Text("Add Custom IDE / Editor")
                            .font(.system(size: 13, weight: .semibold))
                        HStack(spacing: 8) {
                            IconBadge(systemImage: customIDEIcon, color: .accentColor, size: 34)
                            TextField("Name (e.g. Sublime Text)", text: $customIDEName)
                                .textFieldStyle(DevDockTextFieldStyle())
                            TextField("App Path (e.g. /Applications/Sublime Text.app)", text: $customIDEPath)
                                .textFieldStyle(DevDockTextFieldStyle())
                            Button("Browse…") {
                                if let appPath = pickApplicationBundle() {
                                    customIDEPath = appPath
                                    if customIDEName.isEmpty {
                                        customIDEName = URL(fileURLWithPath: appPath).deletingPathExtension().lastPathComponent
                                    }
                                }
                            }
                            .buttonStyle(DevDockSecondaryButtonStyle())
                            Button("Icon…") {
                                if let path = pickAndStoreCustomIconImage() {
                                    customIDEIcon = path
                                }
                            }
                            .buttonStyle(DevDockSecondaryButtonStyle())
                            TextField("CLI", text: $customIDECLI)
                                .textFieldStyle(DevDockTextFieldStyle())
                                .frame(width: 90)
                            Button("Add") {
                                let name = customIDEName.trimmingCharacters(in: .whitespacesAndNewlines)
                                guard !name.isEmpty else { return }
                                let ide = IDEConfiguration(
                                    name: name,
                                    applicationPath: customIDEPath.isEmpty ? nil : customIDEPath,
                                    cliCommand: customIDECLI.isEmpty ? nil : customIDECLI,
                                    iconName: customIDEIcon,
                                    isBuiltIn: false
                                )
                                try? store.saveIDE(ide)
                                customIDEName = ""
                                customIDEPath = ""
                                customIDECLI = ""
                                customIDEIcon = "chevron.left.forwardslash.chevron.right"
                            }
                            .buttonStyle(DevDockPrimaryButtonStyle())
                            .disabled(customIDEName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                        }
                    }
                }

                // Project Folder Organization
                SurfaceCard(padding: 18) {
                    let outsideCount = store.projects.filter { store.isProjectOutsideRoot($0) }.count
                    VStack(alignment: .leading, spacing: 14) {
                        SectionHeader(title: "Project Folder Organization", systemImage: "folder.badge.gearshape", color: .teal)

                        HStack(spacing: 12) {
                            VStack(alignment: .leading, spacing: 3) {
                                Text("Unified Projects Root Folder")
                                    .font(.system(size: 13.5, weight: .medium))
                                Text(store.projectsRootDirectory.isEmpty ? "Not configured — pick a single folder (e.g. ~/Developer or ~/Projects) to keep all code in one place." : store.projectsRootDirectory)
                                    .font(.system(size: 11.5, design: store.projectsRootDirectory.isEmpty ? .default : .monospaced))
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            Button {
                                let panel = NSOpenPanel()
                                panel.canChooseFiles = false
                                panel.canChooseDirectories = true
                                panel.canCreateDirectories = true
                                panel.prompt = "Select Root Folder"
                                if panel.runModal() == .OK, let url = panel.url {
                                    try? store.setProjectsRootDirectory(url.path)
                                }
                            } label: {
                                Label("Choose Folder…", systemImage: "folder")
                            }
                            .buttonStyle(DevDockSecondaryButtonStyle())
                        }

                        Toggle("Organize into Workspace subfolders (e.g. Root/Personal/Project)", isOn: Binding(
                            get: { store.organizeByWorkspace },
                            set: { try? store.setOrganizeByWorkspace($0) }
                        ))
                        .font(.system(size: 12.5))

                        if !store.projectsRootDirectory.isEmpty {
                            Divider()
                            HStack {
                                Text(outsideCount == 0
                                     ? "All configured project folders are inside your root folder."
                                     : "\(outsideCount) project folder\(outsideCount == 1 ? "" : "s") currently outside your root folder.")
                                    .font(.system(size: 12))
                                    .foregroundStyle(.secondary)
                                Spacer()
                                Button {
                                    showOrganizeAllConfirm = true
                                } label: {
                                    Label("Move All to Root", systemImage: "arrow.right.to.line.compact")
                                }
                                .buttonStyle(DevDockPrimaryButtonStyle(compact: true))
                                .disabled(outsideCount == 0)
                            }
                        }

                        Divider()

                        Text("Per-Profile Folders")
                            .font(.system(size: 13, weight: .semibold))

                        ForEach(store.workspaces.filter { !$0.isArchived }) { ws in
                            let wsTarget = store.workspaceTargetDirectory(for: ws)
                            let wsOutside = store.projectsOutsideFolder(in: ws.id).count
                            HStack(spacing: 10) {
                                CompactIconView(icon: ws.icon, color: Color(hex: ws.colorHex), size: 20)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(ws.name)
                                        .font(.system(size: 13, weight: .medium))
                                    Text(wsTarget ?? "No folder configured")
                                        .font(.system(size: 11, design: wsTarget == nil ? .default : .monospaced))
                                        .foregroundStyle(.secondary)
                                }
                                Spacer()
                                Button("Choose Folder…") {
                                    let panel = NSOpenPanel()
                                    panel.canChooseFiles = false
                                    panel.canChooseDirectories = true
                                    panel.canCreateDirectories = true
                                    panel.prompt = "Select \(ws.name) Folder"
                                    if panel.runModal() == .OK, let url = panel.url {
                                        var updated = ws
                                        updated.defaultDirectory = url.path
                                        try? store.updateWorkspace(updated)
                                    }
                                }
                                .buttonStyle(DevDockSecondaryButtonStyle(compact: true))

                                if wsOutside > 0 {
                                    Button("Move All (\(wsOutside))") {
                                        _ = store.organizeProjects(in: ws.id)
                                    }
                                    .buttonStyle(DevDockPrimaryButtonStyle(compact: true))
                                }
                            }
                            .padding(.vertical, 3)
                        }
                    }
                }

                // Backup & Restore
                SurfaceCard(padding: 18) {
                    VStack(alignment: .leading, spacing: 14) {
                        SectionHeader(title: "Backup & Restore", systemImage: "externaldrive.fill.badge.timemachine", color: .blue)

                        HStack(spacing: 12) {
                            VStack(alignment: .leading, spacing: 3) {
                                Text("Database Backup")
                                    .font(.system(size: 13.5, weight: .medium))
                                Text("Export or restore your workspaces, projects, links, and deployments as a portable SQLite file.")
                                    .font(.system(size: 11.5))
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            Button {
                                createBackupWithPanel()
                            } label: {
                                Label("Create Backup…", systemImage: "arrow.down.doc.fill")
                            }
                            .buttonStyle(DevDockPrimaryButtonStyle())

                            Button {
                                pickRestoreFileWithPanel()
                            } label: {
                                Label("Restore Backup…", systemImage: "arrow.up.doc")
                            }
                            .buttonStyle(DevDockSecondaryButtonStyle())
                        }

                        Divider()

                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Local SQLite Database")
                                    .font(.system(size: 12.5, weight: .medium))
                                Text(store.database.databasePath)
                                    .font(.system(size: 11, design: .monospaced))
                                    .foregroundStyle(.secondary)
                                    .textSelection(.enabled)
                            }
                            Spacer()
                            Button {
                                let url = URL(fileURLWithPath: store.database.databasePath)
                                NSWorkspace.shared.activateFileViewerSelecting([url])
                            } label: {
                                Label("Reveal in Finder", systemImage: "folder")
                            }
                            .buttonStyle(DevDockSecondaryButtonStyle(compact: true))
                        }
                    }
                }

                // Data Management & Danger Zone
                SurfaceCard(padding: 18) {
                    VStack(alignment: .leading, spacing: 14) {
                        SectionHeader(title: "Data Management", systemImage: "exclamationmark.shield.fill", color: .red)

                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Clear Cached GitHub Data")
                                    .font(.system(size: 13.5, weight: .medium))
                                Text("Removes cached pull requests, issues, commits, and repo stats. Workspaces and projects stay intact.")
                                    .font(.system(size: 11.5))
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            Button("Clear Cache") {
                                showClearCacheConfirm = true
                            }
                            .buttonStyle(DevDockSecondaryButtonStyle())
                        }

                        Divider()

                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Delete All Data & Reset DevDock")
                                    .font(.system(size: 13.5, weight: .medium))
                                    .foregroundStyle(.red)
                                Text("Removes all DevDock workspaces, projects, links, and connected accounts. Local project folders and GitHub repos are never touched.")
                                    .font(.system(size: 11.5))
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            Button("Reset App Data", role: .destructive) {
                                showResetConfirm = true
                            }
                            .buttonStyle(DevDockSecondaryButtonStyle())
                        }
                    }
                }
            }
            .padding(24)
        }
        .sheet(item: $editingIDE) { ide in
            IDEEditorSheet(store: store, ide: ide)
        }
        .confirmationDialog("Restore from Backup?", isPresented: $showRestoreConfirm, titleVisibility: .visible) {
            Button("Restore & Replace Current Data", role: .destructive) {
                if let url = pendingRestoreURL {
                    try? store.restoreBackup(from: url)
                }
            }
            Button("Cancel", role: .cancel) { pendingRestoreURL = nil }
        } message: {
            Text("This will replace your current DevDock database with \(pendingRestoreURL?.lastPathComponent ?? "the selected backup").")
        }
        .confirmationDialog("Clear Cached GitHub Data?", isPresented: $showClearCacheConfirm, titleVisibility: .visible) {
            Button("Clear Cache", role: .destructive) {
                try? store.clearGitHubCache()
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Cached PRs, issues, and commits will be removed until you refresh repositories.")
        }
        .confirmationDialog("Reset All DevDock Data?", isPresented: $showResetConfirm, titleVisibility: .visible) {
            Button("Delete All DevDock Data", role: .destructive) {
                try? store.resetAllData()
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("This permanently deletes all DevDock workspaces, projects, deployments, links, and connected accounts. Your local code folders and GitHub repositories will not be affected.")
        }
        .confirmationDialog("Move All Project Folders to Root?", isPresented: $showOrganizeAllConfirm, titleVisibility: .visible) {
            Button("Move Folders on Disk", role: .destructive) {
                _ = store.organizeAllProjectDirectories()
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("This moves local project directories from their current paths into \(store.projectsRootDirectory)\(store.organizeByWorkspace ? "/<Workspace>" : "") and updates DevDock paths. Existing folders with the same name will be skipped.")
        }
    }

    private func createBackupWithPanel() {
        let panel = NSSavePanel()
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        panel.nameFieldStringValue = "DevDock-Backup-\(formatter.string(from: Date())).sqlite"
        panel.allowedContentTypes = [UTType(filenameExtension: "sqlite") ?? .data]
        panel.prompt = "Save Backup"
        if panel.runModal() == .OK, let url = panel.url {
            do {
                try store.createBackup(to: url)
            } catch {
                store.lastBannerMessage = DevDockStore.BannerMessage(
                    title: "Backup Failed",
                    detail: error.localizedDescription,
                    isError: true
                )
            }
        }
    }

    private func pickRestoreFileWithPanel() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = false
        panel.allowedContentTypes = [UTType(filenameExtension: "sqlite") ?? .data]
        panel.prompt = "Select Backup"
        if panel.runModal() == .OK, let url = panel.url {
            pendingRestoreURL = url
            showRestoreConfirm = true
        }
    }

    private func updateWidgetConfig(_ mutate: (inout DevDockCore.WidgetConfiguration) -> Void) {
        var config = store.widgetConfig
        mutate(&config)
        try? store.saveWidgetConfig(config)
    }

    private func widgetSectionBinding(_ section: WidgetSectionKind, isStatusBar: Bool) -> Binding<Bool> {
        Binding(
            get: {
                let sections = isStatusBar
                    ? store.widgetConfig.statusBarSections
                    : store.widgetConfig.dashboardSections
                return sections.contains(section)
            },
            set: { isOn in
                updateWidgetConfig { config in
                    var current = isStatusBar ? config.statusBarSections : config.dashboardSections
                    if isOn {
                        if !current.contains(section) {
                            current.append(section)
                        }
                    } else {
                        current.removeAll { $0 == section }
                    }
                    let ordered = WidgetSectionKind.allCases.filter { current.contains($0) }
                    if isStatusBar {
                        config.statusBarSections = ordered
                    } else {
                        config.dashboardSections = ordered
                    }
                }
            }
        )
    }

    @ViewBuilder
    private func widgetSelectedProjectsControl(isStatusBar: Bool) -> some View {
        let selectedIds = isStatusBar
            ? store.widgetConfig.statusBarSelectedProjectIds
            : store.widgetConfig.desktopSelectedProjectIds
        let chosen = store.selectedProjects(ids: selectedIds)
        let allProjects = store.projects
            .filter { !store.resolvedStatus(for: $0).isArchived }
            .sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }

        VStack(alignment: .leading, spacing: 8) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Selected Projects")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(.secondary)
                    Text("Pin specific projects to always show in this widget (optional).")
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Menu {
                    if allProjects.isEmpty {
                        Text("No active projects")
                    } else {
                        ForEach(allProjects) { project in
                            let isChosen = selectedIds.contains(project.id)
                            Button {
                                updateWidgetConfig { config in
                                    var ids = isStatusBar ? config.statusBarSelectedProjectIds : config.desktopSelectedProjectIds
                                    if let idx = ids.firstIndex(of: project.id) {
                                        ids.remove(at: idx)
                                    } else {
                                        ids.append(project.id)
                                    }
                                    if isStatusBar {
                                        config.statusBarSelectedProjectIds = ids
                                    } else {
                                        config.desktopSelectedProjectIds = ids
                                    }
                                }
                            } label: {
                                HStack {
                                    Text(project.name)
                                    if isChosen {
                                        Image(systemName: "checkmark")
                                    }
                                }
                            }
                        }
                        if !selectedIds.isEmpty {
                            Divider()
                            Button("Clear Selected", role: .destructive) {
                                updateWidgetConfig { config in
                                    if isStatusBar {
                                        config.statusBarSelectedProjectIds = []
                                    } else {
                                        config.desktopSelectedProjectIds = []
                                    }
                                }
                            }
                        }
                    }
                } label: {
                    Label("Select Projects", systemImage: "plus.circle")
                }
                .menuStyle(.borderlessButton)
                .fixedSize()
            }

            if !chosen.isEmpty {
                DevDockFlowLayout(spacing: 6) {
                    ForEach(chosen) { project in
                        HStack(spacing: 5) {
                            Text(project.name)
                                .font(.system(size: 11.5, weight: .medium))
                                .lineLimit(1)
                            Button {
                                updateWidgetConfig { config in
                                    if isStatusBar {
                                        config.statusBarSelectedProjectIds.removeAll { $0 == project.id }
                                    } else {
                                        config.desktopSelectedProjectIds.removeAll { $0 == project.id }
                                    }
                                }
                            } label: {
                                Image(systemName: "xmark")
                                    .font(.system(size: 9, weight: .bold))
                                    .foregroundStyle(.secondary)
                            }
                            .buttonStyle(.plain)
                        }
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(Color.accentColor.opacity(0.12), in: Capsule())
                        .overlay(
                            Capsule().strokeBorder(Color.accentColor.opacity(0.25), lineWidth: 0.75)
                        )
                    }
                }
            }
        }
    }

    private func pickApplicationBundle() -> String? {
        let panel = NSOpenPanel()
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = false
        panel.allowedContentTypes = [.applicationBundle]
        panel.directoryURL = URL(fileURLWithPath: "/Applications")
        panel.prompt = "Select Application"
        return panel.runModal() == .OK ? panel.url?.path : nil
    }
}

struct IDEEditorSheet: View {
    let store: DevDockStore
    let ide: IDEConfiguration

    @Environment(\.dismiss) private var dismiss
    @State private var name: String
    @State private var applicationPath: String
    @State private var cliCommand: String
    @State private var iconName: String

    init(store: DevDockStore, ide: IDEConfiguration) {
        self.store = store
        self.ide = ide
        _name = State(initialValue: ide.name)
        _applicationPath = State(initialValue: ide.applicationPath ?? "")
        _cliCommand = State(initialValue: ide.cliCommand ?? "")
        _iconName = State(initialValue: ide.iconName)
    }

    private let symbolOptions = [
        "chevron.left.forwardslash.chevron.right", "sparkles", "hammer.fill",
        "cursorarrow.rays", "bolt.fill", "terminal.fill", "globe", "cpu.fill", "iphone"
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack(spacing: 12) {
                IconBadge(systemImage: iconName, color: .accentColor, size: 42)
                Text("Edit \(ide.name)")
                    .font(.system(size: 20, weight: .bold, design: .rounded))
            }

            VStack(alignment: .leading, spacing: 12) {
                DevDockFormRow("IDE Name") {
                    TextField("IDE Name", text: $name)
                        .textFieldStyle(DevDockTextFieldStyle())
                }
                DevDockFormRow("App Path") {
                    HStack(spacing: 8) {
                        TextField("Application Path", text: $applicationPath)
                            .textFieldStyle(DevDockTextFieldStyle())
                        Button("Browse…") {
                            let panel = NSOpenPanel()
                            panel.canChooseFiles = true
                            panel.canChooseDirectories = false
                            panel.allowedContentTypes = [.applicationBundle]
                            panel.directoryURL = URL(fileURLWithPath: "/Applications")
                            if panel.runModal() == .OK, let url = panel.url {
                                applicationPath = url.path
                            }
                        }
                        .buttonStyle(DevDockSecondaryButtonStyle())
                    }
                }
                DevDockFormRow("CLI Command") {
                    TextField("CLI Command (optional)", text: $cliCommand)
                        .textFieldStyle(DevDockTextFieldStyle())
                }
                DevDockFormRow("Icon") {
                    HStack(spacing: 10) {
                        DevDockSelectBox {
                            Picker("", selection: $iconName) {
                                if iconName.hasPrefix("/") {
                                    Text("Custom Image").tag(iconName)
                                } else if !symbolOptions.contains(iconName) {
                                    Label(iconName, systemImage: iconName).tag(iconName)
                                }
                                ForEach(symbolOptions, id: \.self) { symbol in
                                    Label(symbol, systemImage: symbol).tag(symbol)
                                }
                            }
                        }
                        Button("Choose Image…") {
                            if let path = pickAndStoreCustomIconImage() {
                                iconName = path
                            }
                        }
                        .buttonStyle(DevDockSecondaryButtonStyle())
                    }
                }
            }
            .padding(16)
            .background(Color.primary.opacity(0.03), in: RoundedRectangle(cornerRadius: DevDockMetrics.cardCornerRadius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: DevDockMetrics.cardCornerRadius, style: .continuous)
                    .strokeBorder(Color.primary.opacity(0.08), lineWidth: 1)
            )

            HStack {
                Spacer()
                Button("Cancel") { dismiss() }
                    .buttonStyle(DevDockSecondaryButtonStyle())
                Button("Save") {
                    var updated = ide
                    let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
                    if !trimmedName.isEmpty { updated.name = trimmedName }
                    let trimmedApp = applicationPath.trimmingCharacters(in: .whitespacesAndNewlines)
                    updated.applicationPath = trimmedApp.isEmpty ? nil : trimmedApp
                    let trimmedCLI = cliCommand.trimmingCharacters(in: .whitespacesAndNewlines)
                    updated.cliCommand = trimmedCLI.isEmpty ? nil : trimmedCLI
                    updated.iconName = iconName
                    try? store.saveIDE(updated)
                    dismiss()
                }
                .buttonStyle(DevDockPrimaryButtonStyle())
                .disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
        .padding(22)
        .frame(width: 540, height: 390)
        .dismissOnEscape()
        .onAppear {
            name = ide.name
            applicationPath = ide.applicationPath ?? ""
            cliCommand = ide.cliCommand ?? ""
            iconName = ide.iconName
        }
    }
}
