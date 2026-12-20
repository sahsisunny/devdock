import AppKit
import DevDockCore
import SwiftUI

// MARK: - Status Bar MenuBarExtra View

private struct WidgetContentHeightKey: PreferenceKey {
    static let defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        value = max(value, nextValue())
    }
}

private enum WidgetSurfaceColors {
    static func windowBackground(for colorScheme: ColorScheme) -> Color {
        colorScheme == .dark
            ? Color(red: 0.11, green: 0.11, blue: 0.12).opacity(0.94)
            : Color(red: 0.96, green: 0.96, blue: 0.97).opacity(0.95)
    }

    static func cardFill(for colorScheme: ColorScheme, isHovered: Bool = false) -> Color {
        if colorScheme == .dark {
            return Color.white.opacity(isHovered ? 0.11 : 0.065)
        }
        return isHovered ? Color(red: 0.94, green: 0.94, blue: 0.96) : Color.white
    }
}

private struct StatusBarWindowAppearanceSync: NSViewRepresentable {
    let colorScheme: ColorScheme

    func makeNSView(context: Context) -> NSView {
        let view = NSView()
        DispatchQueue.main.async {
            applyAppearance(to: view.window)
        }
        return view
    }

    func updateNSView(_ nsView: NSView, context: Context) {
        DispatchQueue.main.async {
            applyAppearance(to: nsView.window)
        }
    }

    private func applyAppearance(to window: NSWindow?) {
        guard let window else { return }
        let className = NSStringFromClass(type(of: window))
        // Never override the menu bar status icon window itself.
        guard !className.contains("NSStatusBarWindow") else { return }
        let target = NSAppearance(named: colorScheme == .dark ? .darkAqua : .aqua)
        if window.appearance?.name != target?.name {
            window.appearance = target
        }
    }
}

private struct StatusBarWindowBackgroundModifier: ViewModifier {
    @Environment(\.colorScheme) private var colorScheme

    func body(content: Content) -> some View {
        content
            .background {
                ZStack {
                    WidgetSurfaceColors.windowBackground(for: colorScheme)
                    StatusBarWindowAppearanceSync(colorScheme: colorScheme)
                        .allowsHitTesting(false)
                }
                .ignoresSafeArea()
            }
    }
}

struct StatusBarWidgetView: View {
    let store: DevDockStore?
    let onOpenProjectInApp: (Project) -> Void
    let onOpenMainWindow: () -> Void

    @State private var isConfiguring = false
    @State private var contentHeight: CGFloat = 340
    @State private var configHeight: CGFloat = 340

    var body: some View {
        VStack(spacing: 0) {
            headerBar

            Divider()

            if let store {
                if isConfiguring {
                    WidgetInlineConfigView(
                        store: store,
                        title: "Configure Status Bar",
                        measuredHeight: $configHeight,
                        onDone: {
                            withAnimation(.easeInOut(duration: 0.18)) {
                                isConfiguring = false
                            }
                        }
                    )
                } else {
                    widgetContent(store: store)
                }
            } else {
                ContentUnavailableView(
                    "DevDock Unavailable",
                    systemImage: "exclamationmark.triangle.fill",
                    description: Text("Database store could not be initialized.")
                )
                .frame(height: 220)
            }
        }
        .frame(width: 360)
        .modifier(StatusBarWindowBackgroundModifier())
    }

    private var headerBar: some View {
        HStack(spacing: 8) {
            IconBadge(systemImage: "dock.rectangle", color: .accentColor, size: 26)

            VStack(alignment: .leading, spacing: 1) {
                Text("DevDock")
                    .font(.system(size: 13.5, weight: .bold, design: .rounded))
                if let store, let filterId = store.widgetConfig.statusBarWorkspaceFilterId,
                   let ws = store.workspaces.first(where: { $0.id == filterId }) {
                    Text(ws.name)
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(Color(hex: ws.colorHex))
                        .lineLimit(1)
                } else {
                    Text("Quick Launcher")
                        .font(.system(size: 10))
                        .foregroundStyle(.secondary)
                }
            }

            Spacer(minLength: 4)

            Button {
                onOpenMainWindow()
            } label: {
                Label("Open App", systemImage: "macwindow")
            }
            .buttonStyle(DevDockSecondaryButtonStyle(compact: true))
            .help("Open DevDock Main Window")

            Button {
                withAnimation(.easeInOut(duration: 0.18)) {
                    isConfiguring.toggle()
                }
            } label: {
                Image(systemName: isConfiguring ? "gearshape.fill" : "gearshape")
                    .foregroundStyle(isConfiguring ? Color.accentColor : Color.primary)
            }
            .buttonStyle(DevDockIconButtonStyle(size: 28))
            .help("Configure Status Bar")
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
    }

    @ViewBuilder
    private func widgetContent(store: DevDockStore) -> some View {
        let selectedItems = store.selectedProjects(ids: store.widgetConfig.statusBarSelectedProjectIds)
        let sections = orderedSections(store.widgetConfig.statusBarSections, fallback: [.mostOpened])
        let workspaceId = store.widgetConfig.statusBarWorkspaceFilterId
        let limit = store.widgetConfig.maxProjectsInStatusBar
        let showCounts = store.widgetConfig.statusBarShowOpenCounts
        let resolved = buildResolvedWidgetSections(
            store: store,
            selectedProjects: selectedItems,
            sections: sections,
            projectLimit: limit,
            notesLimit: min(limit, 5),
            workspaceId: workspaceId
        )

        if resolved.isEmpty {
            VStack(spacing: 10) {
                Image(systemName: "tray")
                    .font(.system(size: 24))
                    .foregroundStyle(.secondary)
                Text("No matching projects or notes")
                    .font(.system(size: 13, weight: .semibold))
                Text("Add projects in DevDock or adjust your widget filters.")
                    .font(.system(size: 11.5))
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                Button("Open DevDock") {
                    onOpenMainWindow()
                }
                .buttonStyle(DevDockPrimaryButtonStyle(compact: true))
            }
            .padding(24)
            .frame(maxWidth: .infinity)
        } else {
            ScrollView {
                WidgetSectionsStack(
                    store: store,
                    selectedProjects: selectedItems,
                    resolvedSections: resolved.sections,
                    showOpenCounts: showCounts,
                    onOpenProjectInApp: onOpenProjectInApp
                )
                .padding(12)
                .background(
                    GeometryReader { proxy in
                        Color.clear.preference(key: WidgetContentHeightKey.self, value: proxy.size.height)
                    }
                )
            }
            .frame(height: min(max(contentHeight, 120), 440))
            .onPreferenceChange(WidgetContentHeightKey.self) { height in
                if height > 0 {
                    contentHeight = height
                }
            }
        }
    }
}

// MARK: - Shared Widget Sections & Rows

private enum ResolvedWidgetSection: Identifiable {
    case projects(kind: WidgetSectionKind, color: Color, items: [Project])
    case notes([(note: ProjectNote, project: Project)])

    var id: String {
        switch self {
        case .projects(let kind, _, _): return kind.rawValue
        case .notes: return WidgetSectionKind.pinnedNotes.rawValue
        }
    }
}

private func orderedSections(_ selected: [WidgetSectionKind], fallback: [WidgetSectionKind]) -> [WidgetSectionKind] {
    let source = selected.isEmpty ? fallback : selected
    let set = Set(source)
    return WidgetSectionKind.allCases.filter { set.contains($0) }
}

@MainActor
private func buildResolvedWidgetSections(
    store: DevDockStore,
    selectedProjects: [Project],
    sections: [WidgetSectionKind],
    projectLimit: Int,
    notesLimit: Int,
    workspaceId: String?
) -> (sections: [ResolvedWidgetSection], isEmpty: Bool) {
    var seenProjectIds = Set(selectedProjects.map(\.id))
    var resolved: [ResolvedWidgetSection] = []

    for section in sections {
        switch section {
        case .mostOpened:
            let items = store.mostOpenedProjects(limit: projectLimit, workspaceId: workspaceId, excluding: seenProjectIds)
            if !items.isEmpty {
                seenProjectIds.formUnion(items.map(\.id))
                resolved.append(.projects(kind: section, color: .orange, items: items))
            }
        case .favorites:
            let items = store.favoriteProjects(limit: projectLimit, workspaceId: workspaceId, excluding: seenProjectIds)
            if !items.isEmpty {
                seenProjectIds.formUnion(items.map(\.id))
                resolved.append(.projects(kind: section, color: .yellow, items: items))
            }
        case .recent:
            let items = store.recentProjects(limit: projectLimit, workspaceId: workspaceId, excluding: seenProjectIds)
            if !items.isEmpty {
                seenProjectIds.formUnion(items.map(\.id))
                resolved.append(.projects(kind: section, color: .blue, items: items))
            }
        case .pinnedNotes:
            let notes = store.pinnedNotes(limit: notesLimit, workspaceId: workspaceId)
            if !notes.isEmpty {
                resolved.append(.notes(notes))
            }
        }
    }

    return (resolved, selectedProjects.isEmpty && resolved.isEmpty)
}

private struct WidgetSectionsStack: View {
    let store: DevDockStore
    let selectedProjects: [Project]
    let resolvedSections: [ResolvedWidgetSection]
    let showOpenCounts: Bool
    let onOpenProjectInApp: (Project) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            if !selectedProjects.isEmpty {
                projectSection(
                    title: "Selected Projects",
                    systemImage: "pin.circle.fill",
                    color: .indigo,
                    projects: selectedProjects
                )
            }

            ForEach(resolvedSections) { section in
                switch section {
                case .projects(let kind, let color, let items):
                    projectSection(
                        title: kind.displayName,
                        systemImage: kind.systemImage,
                        color: color,
                        projects: items
                    )
                case .notes(let notes):
                    notesSection(notes: notes)
                }
            }
        }
    }

    private func projectSection(title: String, systemImage: String, color: Color, projects: [Project]) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                Image(systemName: systemImage)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(color)
                Text(title)
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundStyle(.secondary)
                Spacer()
                Text("\(projects.count)")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 1)
                    .background(Color.primary.opacity(0.07), in: Capsule(style: .continuous))
            }
            .padding(.horizontal, 2)

            VStack(spacing: 5) {
                ForEach(projects) { project in
                    WidgetProjectRow(
                        store: store,
                        project: project,
                        showOpenCount: showOpenCounts,
                        onOpenProjectInApp: onOpenProjectInApp
                    )
                }
            }
        }
    }

    private func notesSection(notes: [(note: ProjectNote, project: Project)]) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                Image(systemName: WidgetSectionKind.pinnedNotes.systemImage)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(.purple)
                Text(WidgetSectionKind.pinnedNotes.displayName)
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundStyle(.secondary)
                Spacer()
                Text("\(notes.count)")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 1)
                    .background(Color.primary.opacity(0.07), in: Capsule(style: .continuous))
            }
            .padding(.horizontal, 2)

            VStack(spacing: 5) {
                ForEach(notes, id: \.note.id) { item in
                    WidgetPinnedNoteRow(
                        note: item.note,
                        project: item.project,
                        onInspectProject: { onOpenProjectInApp(item.project) }
                    )
                }
            }
        }
    }
}

private struct WidgetProjectRow: View {
    let store: DevDockStore
    let project: Project
    let showOpenCount: Bool
    let onOpenProjectInApp: (Project) -> Void

    @Environment(\.colorScheme) private var colorScheme
    @State private var isHovered = false

    private var workspace: Workspace? {
        store.workspaces.first(where: { $0.id == project.workspaceId })
    }

    private var accentColor: Color {
        if let hex = workspace?.colorHex {
            return Color(hex: hex)
        }
        return Color(hex: project.status.colorHex)
    }

    var body: some View {
        HStack(spacing: 8) {
            Button {
                onOpenProjectInApp(project)
            } label: {
                HStack(spacing: 8) {
                    IconBadge(systemImage: project.icon, color: accentColor, size: 26)

                    VStack(alignment: .leading, spacing: 1.5) {
                        Text(project.name)
                            .font(.system(size: 12.5, weight: .semibold))
                            .foregroundStyle(.primary)
                            .lineLimit(1)

                        HStack(spacing: 4) {
                            if let workspace {
                                Circle()
                                    .fill(Color(hex: workspace.colorHex))
                                    .frame(width: 6, height: 6)
                                Text(workspace.name)
                                    .font(.system(size: 10.5))
                                    .foregroundStyle(.secondary)
                                    .lineLimit(1)
                            } else {
                                Text(project.status.name)
                                    .font(.system(size: 10.5))
                                    .foregroundStyle(.secondary)
                                    .lineLimit(1)
                            }
                        }
                    }
                    .frame(minWidth: 0, maxWidth: .infinity, alignment: .leading)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help("Inspect \(project.name) in DevDock")

            if showOpenCount {
                Text("\(project.openCount)×")
                    .font(.system(size: 10, weight: .semibold, design: .rounded))
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2.5)
                    .background(Color.primary.opacity(0.07), in: Capsule(style: .continuous))
                    .help("\(project.openCount) \(project.openCount == 1 ? "open" : "opens")")
            }

            let ide = store.ideConfigurations.first(where: { $0.id == project.ideId })
            let repoURL = store.primaryRepositoryURL(for: project)
            let isGitHubRepo = repoURL?.host?.lowercased().contains("github.com") == true
            let landingURL = store.resolvedLandingPageURL(for: project)
            let canLaunch = project.hasConfiguredDirectory

            HStack(spacing: 4) {
                Button {
                    store.openProjectInIDE(project)
                } label: {
                    if let ide {
                        IDEIconView(ide: ide, size: 15)
                    } else {
                        Image(systemName: "play.fill")
                            .font(.system(size: 10, weight: .semibold))
                    }
                }
                .buttonStyle(DevDockIconButtonStyle(size: 24))
                .disabled(!canLaunch)
                .opacity(canLaunch ? 1.0 : 0.45)
                .help(canLaunch ? (ide.map { "Open in \($0.name)" } ?? "Open in IDE") : "No project directory configured")
                .accessibilityLabel(canLaunch ? (ide.map { "Open \(project.name) in \($0.name)" } ?? "Open \(project.name) in IDE") : "No project directory configured")

                Button {
                    store.openProjectRepository(project)
                } label: {
                    if isGitHubRepo {
                        GitHubMarkView(size: 12.5)
                    } else {
                        Image(systemName: "link")
                            .font(.system(size: 11, weight: .medium))
                    }
                }
                .buttonStyle(DevDockIconButtonStyle(size: 24))
                .disabled(repoURL == nil)
                .opacity(repoURL == nil ? 0.45 : 1.0)
                .help(repoURL != nil ? (isGitHubRepo ? "Open Repository on GitHub" : "Open Repository") : "No repository linked")
                .accessibilityLabel(repoURL != nil ? (isGitHubRepo ? "Open \(project.name) repository on GitHub" : "Open \(project.name) repository") : "No repository linked")

                Button {
                    store.openProjectLandingPage(project)
                } label: {
                    Image(systemName: "globe")
                        .font(.system(size: 11.5, weight: .medium))
                }
                .buttonStyle(DevDockIconButtonStyle(size: 24))
                .disabled(landingURL == nil)
                .opacity(landingURL == nil ? 0.45 : 1.0)
                .help(landingURL != nil ? "Open Landing Page" : "No landing page URL set")
                .accessibilityLabel(landingURL != nil ? "Open \(project.name) landing page" : "No landing page URL set")
            }
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 6)
        .background(
            RoundedRectangle(cornerRadius: DevDockMetrics.listRowCornerRadius, style: .continuous)
                .fill(WidgetSurfaceColors.cardFill(for: colorScheme, isHovered: isHovered))
        )
        .overlay(
            RoundedRectangle(cornerRadius: DevDockMetrics.listRowCornerRadius, style: .continuous)
                .strokeBorder(Color.primary.opacity(isHovered ? 0.14 : 0.08), lineWidth: 1)
        )
        .onHover { hovering in
            isHovered = hovering
        }
    }
}

private struct WidgetPinnedNoteRow: View {
    let note: ProjectNote
    let project: Project
    let onInspectProject: () -> Void

    @Environment(\.colorScheme) private var colorScheme
    @State private var copied = false

    private var previewText: String {
        let trimmed = note.content.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? "No note body" : trimmed
    }

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            Capsule(style: .continuous)
                .fill(Color(hex: note.colorHex))
                .frame(width: 3)
                .padding(.vertical, 2)

            Button(action: onInspectProject) {
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 5) {
                        Text(note.title)
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(.primary)
                            .lineLimit(1)
                        Text("·")
                            .foregroundStyle(.secondary)
                        Text(project.name)
                            .font(.system(size: 10.5, weight: .medium))
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                    Text(previewText)
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)
                }
                .frame(minWidth: 0, maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help("Open \(project.name) in DevDock")

            Button {
                let textToCopy = note.content.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                    ? note.title
                    : note.content
                NSPasteboard.general.clearContents()
                NSPasteboard.general.setString(textToCopy, forType: .string)
                copied = true
                Task { @MainActor in
                    try? await Task.sleep(for: .seconds(1.5))
                    copied = false
                }
            } label: {
                Image(systemName: copied ? "checkmark" : "doc.on.doc")
                    .foregroundStyle(copied ? Color.green : Color.primary)
            }
            .buttonStyle(DevDockIconButtonStyle(size: 24))
            .help("Copy note to clipboard")
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 7)
        .background(
            RoundedRectangle(cornerRadius: DevDockMetrics.listRowCornerRadius, style: .continuous)
                .fill(WidgetSurfaceColors.cardFill(for: colorScheme))
        )
        .overlay(
            RoundedRectangle(cornerRadius: DevDockMetrics.listRowCornerRadius, style: .continuous)
                .strokeBorder(Color.primary.opacity(0.08), lineWidth: 1)
        )
    }
}

// MARK: - Inline Quick Configuration Panel

private struct WidgetInlineConfigView: View {
    let store: DevDockStore
    let title: String
    @Binding var measuredHeight: CGFloat
    let onDone: () -> Void

    @Environment(\.colorScheme) private var colorScheme
    private let limitOptions: [Int] = [3, 5, 8, 10]

    private var activeSections: [WidgetSectionKind] {
        store.widgetConfig.statusBarSections
    }

    private var activeLimit: Int {
        store.widgetConfig.maxProjectsInStatusBar
    }

    private var activeSelectedIds: [String] {
        store.widgetConfig.statusBarSelectedProjectIds
    }

    private var availableProjects: [Project] {
        store.projects
            .filter { !store.resolvedStatus(for: $0).isArchived }
            .sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text(title)
                        .font(.system(size: 13, weight: .semibold))
                    Spacer()
                    Button("Done", action: onDone)
                        .buttonStyle(DevDockPrimaryButtonStyle(compact: true))
                }

                VStack(alignment: .leading, spacing: 6) {
                    Text("Visible Sections")
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundStyle(.secondary)

                    ForEach(WidgetSectionKind.allCases) { section in
                        Toggle(isOn: sectionBinding(section)) {
                            Label(section.displayName, systemImage: section.systemImage)
                                .font(.system(size: 12))
                        }
                        .toggleStyle(DevDockCheckboxStyle())
                    }
                }
                .padding(10)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(
                    WidgetSurfaceColors.cardFill(for: colorScheme),
                    in: RoundedRectangle(cornerRadius: DevDockMetrics.listRowCornerRadius, style: .continuous)
                )

                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Text("Selected Projects")
                            .font(.system(size: 11.5, weight: .semibold))
                            .foregroundStyle(.secondary)
                        Spacer()
                        Menu {
                            ForEach(availableProjects) { project in
                                let isChosen = activeSelectedIds.contains(project.id)
                                Button {
                                    toggleSelectedProject(project.id)
                                } label: {
                                    HStack {
                                        Text(project.name)
                                        if isChosen {
                                            Image(systemName: "checkmark")
                                        }
                                    }
                                }
                            }
                            if !activeSelectedIds.isEmpty {
                                Divider()
                                Button("Clear All", role: .destructive) {
                                    clearSelectedProjects()
                                }
                            }
                        } label: {
                            Label("Choose…", systemImage: "plus.circle")
                                .font(.system(size: 11.5, weight: .medium))
                        }
                        .menuStyle(.borderlessButton)
                        .fixedSize()
                    }

                    let chosen = store.selectedProjects(ids: activeSelectedIds)
                    if chosen.isEmpty {
                        Text("None selected (auto sections only)")
                            .font(.system(size: 11))
                            .foregroundStyle(.secondary)
                    } else {
                        DevDockFlowLayout(spacing: 5) {
                            ForEach(chosen) { project in
                                HStack(spacing: 4) {
                                    Text(project.name)
                                        .font(.system(size: 11, weight: .medium))
                                        .lineLimit(1)
                                    Button {
                                        toggleSelectedProject(project.id)
                                    } label: {
                                        Image(systemName: "xmark")
                                            .font(.system(size: 8.5, weight: .bold))
                                    }
                                    .buttonStyle(.plain)
                                }
                                .padding(.horizontal, 7)
                                .padding(.vertical, 3)
                                .devDockGlass(
                                    in: Capsule(style: .continuous),
                                    interactive: true,
                                    tint: Color.accentColor.opacity(0.16),
                                    fallbackFill: Color.accentColor.opacity(0.14),
                                    fallbackBorder: Color.accentColor.opacity(0.24),
                                    borderWidth: 0.75
                                )
                            }
                        }
                    }
                }
                .padding(10)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(
                    WidgetSurfaceColors.cardFill(for: colorScheme),
                    in: RoundedRectangle(cornerRadius: DevDockMetrics.listRowCornerRadius, style: .continuous)
                )

                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Text("Max Projects")
                            .font(.system(size: 12, weight: .medium))
                        Spacer()
                        DevDockSegmentedPicker(
                            options: limitOptions,
                            selection: limitBinding,
                            label: { "\($0)" }
                        )
                        .frame(width: 150)
                    }

                    HStack {
                        Text("Profile Filter")
                            .font(.system(size: 12, weight: .medium))
                        Spacer()
                        Picker("Profile Filter", selection: workspaceFilterBinding) {
                            Text("All Profiles").tag(String?.none)
                            ForEach(store.workspaces.filter { !$0.isArchived }) { ws in
                                Text(ws.name).tag(Optional(ws.id))
                            }
                        }
                        .labelsHidden()
                        .frame(maxWidth: 160)
                    }
                }
                .padding(10)
                .background(
                    WidgetSurfaceColors.cardFill(for: colorScheme),
                    in: RoundedRectangle(cornerRadius: DevDockMetrics.listRowCornerRadius, style: .continuous)
                )

                VStack(alignment: .leading, spacing: 8) {
                    Toggle("Show Open Counts", isOn: showOpenCountsBinding)
                        .toggleStyle(DevDockCheckboxStyle())
                        .font(.system(size: 12))
                }
                .padding(10)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(
                    WidgetSurfaceColors.cardFill(for: colorScheme),
                    in: RoundedRectangle(cornerRadius: DevDockMetrics.listRowCornerRadius, style: .continuous)
                )
            }
            .padding(12)
            .background(
                GeometryReader { proxy in
                    Color.clear.preference(key: WidgetContentHeightKey.self, value: proxy.size.height)
                }
            )
        }
        .frame(height: min(max(measuredHeight, 240), 440))
        .onPreferenceChange(WidgetContentHeightKey.self) { height in
            if height > 0 {
                measuredHeight = height
            }
        }
    }

    private func toggleSelectedProject(_ projectId: String) {
        updateConfig { config in
            var ids = config.statusBarSelectedProjectIds
            if let idx = ids.firstIndex(of: projectId) {
                ids.remove(at: idx)
            } else {
                ids.append(projectId)
            }
            config.statusBarSelectedProjectIds = ids
        }
    }

    private func clearSelectedProjects() {
        updateConfig { config in
            config.statusBarSelectedProjectIds = []
        }
    }

    private func updateConfig(_ mutate: (inout DevDockCore.WidgetConfiguration) -> Void) {
        var updated = store.widgetConfig
        mutate(&updated)
        try? store.saveWidgetConfig(updated)
    }

    private func sectionBinding(_ section: WidgetSectionKind) -> Binding<Bool> {
        Binding(
            get: { activeSections.contains(section) },
            set: { isOn in
                updateConfig { config in
                    var current = config.statusBarSections
                    if isOn {
                        if !current.contains(section) {
                            current.append(section)
                        }
                    } else {
                        current.removeAll { $0 == section }
                    }
                    config.statusBarSections = WidgetSectionKind.allCases.filter { current.contains($0) }
                }
            }
        )
    }

    private var limitBinding: Binding<Int> {
        Binding(
            get: { activeLimit },
            set: { newValue in
                updateConfig { config in
                    config.maxProjectsInStatusBar = newValue
                }
            }
        )
    }

    private var workspaceFilterBinding: Binding<String?> {
        Binding(
            get: { store.widgetConfig.statusBarWorkspaceFilterId },
            set: { newValue in
                updateConfig { config in
                    config.statusBarWorkspaceFilterId = newValue
                }
            }
        )
    }

    private var showOpenCountsBinding: Binding<Bool> {
        Binding(
            get: { store.widgetConfig.statusBarShowOpenCounts },
            set: { newValue in
                updateConfig { config in
                    config.statusBarShowOpenCounts = newValue
                }
            }
        )
    }
}

// MARK: - AppKit Window Helpers

@MainActor
func activateOrOpenMainWindow(openWindow: OpenWindowAction) {
    NSApp.activate()
    if let existing = NSApp.windows.first(where: { window in
        let id = window.identifier?.rawValue ?? ""
        let isMainIdentifier = id.hasPrefix("main")
        let isMainTitle = window.title == "DevDock"
        return (isMainIdentifier || isMainTitle) && (window.isVisible || window.isMiniaturized)
    }) {
        if existing.isMiniaturized {
            existing.deminiaturize(nil)
        }
        existing.makeKeyAndOrderFront(nil)
    } else {
        openWindow(id: "main")
    }
}
