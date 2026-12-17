import SwiftUI
import WidgetKit

// MARK: - Snapshot Models (Mirrors DevDockCore.WidgetSnapshot)

enum DesktopWidgetSectionKind: String, Codable, CaseIterable, Identifiable {
    case mostOpened = "most_opened"
    case favorites = "favorites"
    case recent = "recent"
    case pinnedNotes = "pinned_notes"

    var id: String { rawValue }

    var title: String {
        switch self {
        case .mostOpened: return "Most Opened"
        case .favorites: return "Favorites"
        case .recent: return "Recently Opened"
        case .pinnedNotes: return "Pinned Notes"
        }
    }

    var systemImage: String {
        switch self {
        case .mostOpened: return "flame.fill"
        case .favorites: return "star.fill"
        case .recent: return "clock.fill"
        case .pinnedNotes: return "pin.fill"
        }
    }

    var accentColor: Color {
        switch self {
        case .mostOpened: return .orange
        case .favorites: return .yellow
        case .recent: return .blue
        case .pinnedNotes: return .purple
        }
    }
}

struct DesktopWidgetProjectItem: Codable, Identifiable, Hashable {
    let id: String
    let name: String
    let workspaceId: String
    let workspaceName: String
    let workspaceColorHex: String
    let icon: String
    let openCount: Int
    let ideName: String?
    let hasDirectory: Bool
}

struct DesktopWidgetNoteItem: Codable, Identifiable, Hashable {
    let id: String
    let projectId: String
    let projectName: String
    let title: String
    let content: String
    let colorHex: String
    let isPinned: Bool
    let updatedAt: Date
}

struct DesktopWidgetSnapshot: Codable {
    let generatedAt: Date
    let workspaceFilterName: String?
    let showOpenCounts: Bool
    let sections: [DesktopWidgetSectionKind]
    let mostOpened: [DesktopWidgetProjectItem]
    let favorites: [DesktopWidgetProjectItem]
    let recent: [DesktopWidgetProjectItem]
    let pinnedNotes: [DesktopWidgetNoteItem]
    let selectedProjects: [DesktopWidgetProjectItem]

    init(
        generatedAt: Date,
        workspaceFilterName: String?,
        showOpenCounts: Bool,
        sections: [DesktopWidgetSectionKind],
        mostOpened: [DesktopWidgetProjectItem],
        favorites: [DesktopWidgetProjectItem],
        recent: [DesktopWidgetProjectItem],
        pinnedNotes: [DesktopWidgetNoteItem],
        selectedProjects: [DesktopWidgetProjectItem] = []
    ) {
        self.generatedAt = generatedAt
        self.workspaceFilterName = workspaceFilterName
        self.showOpenCounts = showOpenCounts
        self.sections = sections
        self.mostOpened = mostOpened
        self.favorites = favorites
        self.recent = recent
        self.pinnedNotes = pinnedNotes
        self.selectedProjects = selectedProjects
    }

    private enum CodingKeys: String, CodingKey {
        case generatedAt, workspaceFilterName, showOpenCounts, sections
        case mostOpened, favorites, recent, pinnedNotes, selectedProjects
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        generatedAt = try c.decode(Date.self, forKey: .generatedAt)
        workspaceFilterName = try c.decodeIfPresent(String.self, forKey: .workspaceFilterName)
        showOpenCounts = try c.decodeIfPresent(Bool.self, forKey: .showOpenCounts) ?? true
        sections = try c.decodeIfPresent([DesktopWidgetSectionKind].self, forKey: .sections) ?? [.mostOpened, .pinnedNotes]
        mostOpened = try c.decodeIfPresent([DesktopWidgetProjectItem].self, forKey: .mostOpened) ?? []
        favorites = try c.decodeIfPresent([DesktopWidgetProjectItem].self, forKey: .favorites) ?? []
        recent = try c.decodeIfPresent([DesktopWidgetProjectItem].self, forKey: .recent) ?? []
        pinnedNotes = try c.decodeIfPresent([DesktopWidgetNoteItem].self, forKey: .pinnedNotes) ?? []
        selectedProjects = try c.decodeIfPresent([DesktopWidgetProjectItem].self, forKey: .selectedProjects) ?? []
    }

    static var placeholder: DesktopWidgetSnapshot {
        DesktopWidgetSnapshot(
            generatedAt: Date(),
            workspaceFilterName: "Personal",
            showOpenCounts: true,
            sections: [.mostOpened, .pinnedNotes],
            mostOpened: [
                DesktopWidgetProjectItem(
                    id: "sample-1",
                    name: "DevDock Command Center",
                    workspaceId: "ws-1",
                    workspaceName: "Personal",
                    workspaceColorHex: "#10B981",
                    icon: "macwindow",
                    openCount: 17,
                    ideName: "Xcode",
                    hasDirectory: true
                ),
                DesktopWidgetProjectItem(
                    id: "sample-2",
                    name: "API Service",
                    workspaceId: "ws-1",
                    workspaceName: "Personal",
                    workspaceColorHex: "#3B82F6",
                    icon: "server.rack",
                    openCount: 9,
                    ideName: "Cursor",
                    hasDirectory: true
                ),
                DesktopWidgetProjectItem(
                    id: "sample-3",
                    name: "Landing Web",
                    workspaceId: "ws-1",
                    workspaceName: "Personal",
                    workspaceColorHex: "#8B5CF6",
                    icon: "globe",
                    openCount: 4,
                    ideName: "VS Code",
                    hasDirectory: true
                )
            ],
            favorites: [],
            recent: [],
            pinnedNotes: [
                DesktopWidgetNoteItem(
                    id: "note-1",
                    projectId: "sample-1",
                    projectName: "DevDock Command Center",
                    title: "Release Checklist",
                    content: "Verify desktop widget and status bar quick launch",
                    colorHex: "#8B5CF6",
                    isPinned: true,
                    updatedAt: Date()
                )
            ]
        )
    }

    static func loadLatest() -> DesktopWidgetSnapshot? {
        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
        let containerSnapshot = appSupport?.appendingPathComponent("widget-snapshot.json")
        let fallback = URL(fileURLWithPath: NSHomeDirectory())
            .appendingPathComponent("Library/Application Support/DevDock/widget-snapshot.json")

        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601

        for candidate in [containerSnapshot, fallback].compactMap({ $0 }) {
            if let data = try? Data(contentsOf: candidate),
               let decoded = try? decoder.decode(DesktopWidgetSnapshot.self, from: data) {
                return decoded
            }
        }
        return nil
    }
}

// MARK: - Timeline Provider

struct DevDockTimelineEntry: TimelineEntry {
    let date: Date
    let snapshot: DesktopWidgetSnapshot
}

struct DevDockTimelineProvider: TimelineProvider {
    func placeholder(in context: Context) -> DevDockTimelineEntry {
        DevDockTimelineEntry(date: Date(), snapshot: .placeholder)
    }

    func getSnapshot(in context: Context, completion: @escaping (DevDockTimelineEntry) -> Void) {
        let snap = DesktopWidgetSnapshot.loadLatest() ?? .placeholder
        completion(DevDockTimelineEntry(date: Date(), snapshot: snap))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<DevDockTimelineEntry>) -> Void) {
        let snap = DesktopWidgetSnapshot.loadLatest() ?? .placeholder
        let nextRefresh = Calendar.current.date(byAdding: .minute, value: 15, to: Date()) ?? Date().addingTimeInterval(900)
        completion(Timeline(entries: [DevDockTimelineEntry(date: Date(), snapshot: snap)], policy: .after(nextRefresh)))
    }
}

// MARK: - Widget Views

struct DevDockDesktopWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: DevDockTimelineEntry

    private var snap: DesktopWidgetSnapshot { entry.snapshot }

    private var visibleSections: [DesktopWidgetSectionKind] {
        snap.sections.isEmpty ? [.mostOpened, .pinnedNotes] : snap.sections
    }

    var body: some View {
        VStack(alignment: .leading, spacing: family == .systemSmall ? 8 : 10) {
            headerRow

            if family == .systemSmall {
                smallContent
            } else if family == .systemMedium {
                mediumContent
            } else {
                largeContent
            }

            Spacer(minLength: 0)
        }
        .padding(family == .systemSmall ? 12 : 14)
        .containerBackground(for: .widget) {
            Color(nsColor: .windowBackgroundColor)
        }
    }

    private var headerRow: some View {
        HStack(spacing: 6) {
            Image(systemName: "square.grid.2x2.fill")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(.blue)

            Text("DevDock")
                .font(.system(size: 13, weight: .bold, design: .rounded))
                .lineLimit(1)

            if let wsName = snap.workspaceFilterName, !wsName.isEmpty {
                Text(wsName)
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(.green)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 2)
                    .background(Color.green.opacity(0.15), in: Capsule())
                    .overlay(
                        Capsule().strokeBorder(Color.green.opacity(0.3), lineWidth: 0.75)
                    )
                    .lineLimit(1)
            }

            Spacer(minLength: 0)

            if family != .systemSmall,
               let url = URL(string: "devdock://configure-widgets") {
                Link(destination: url) {
                    Image(systemName: "slider.horizontal.3")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(.secondary)
                }
            }
        }
    }

    @ViewBuilder
    private var smallContent: some View {
        let items = Array(primaryProjects.prefix(3))
        if items.isEmpty {
            emptyState("Open a project in DevDock to see it here.")
        } else {
            VStack(alignment: .leading, spacing: 6) {
                ForEach(items) { item in
                    projectPillRow(item, compact: true)
                }
            }
        }
    }

    @ViewBuilder
    private var mediumContent: some View {
        let firstProjectSection = visibleSections.first(where: { $0 != .pinnedNotes }) ?? .mostOpened
        let useSelected = !snap.selectedProjects.isEmpty
        let projects = Array((useSelected ? snap.selectedProjects : projects(for: firstProjectSection)).prefix(4))
        let hasPinnedNotes = visibleSections.contains(.pinnedNotes) && !snap.pinnedNotes.isEmpty

        if projects.isEmpty && !hasPinnedNotes {
            emptyState("Launch projects or pin notes in DevDock to populate this widget.")
        } else {
            VStack(alignment: .leading, spacing: 8) {
                if !projects.isEmpty {
                    if useSelected {
                        customSectionHeader(title: "Selected Projects", systemImage: "pin.circle.fill", color: .indigo)
                    } else {
                        sectionHeader(firstProjectSection)
                    }
                    LazyVGrid(
                        columns: [
                            GridItem(.flexible(), spacing: 8),
                            GridItem(.flexible(), spacing: 8)
                        ],
                        spacing: 6
                    ) {
                        ForEach(projects) { item in
                            projectPillRow(item, compact: false)
                        }
                    }
                }

                if hasPinnedNotes, let note = snap.pinnedNotes.first {
                    noteCard(note)
                }
            }
        }
    }

    @ViewBuilder
    private var largeContent: some View {
        let sections = visibleSections
        let hasAnyData = !snap.selectedProjects.isEmpty || sections.contains { section in
            section == .pinnedNotes ? !snap.pinnedNotes.isEmpty : !projects(for: section).isEmpty
        }

        if !hasAnyData {
            emptyState("Launch projects or pin notes in DevDock to see them on your Desktop.")
        } else {
            VStack(alignment: .leading, spacing: 10) {
                if !snap.selectedProjects.isEmpty {
                    VStack(alignment: .leading, spacing: 6) {
                        customSectionHeader(title: "Selected Projects", systemImage: "pin.circle.fill", color: .indigo)
                        LazyVGrid(
                            columns: [
                                GridItem(.flexible(), spacing: 8),
                                GridItem(.flexible(), spacing: 8)
                            ],
                            spacing: 6
                        ) {
                            ForEach(Array(snap.selectedProjects.prefix(4))) { item in
                                projectPillRow(item, compact: false)
                            }
                        }
                    }
                }
                ForEach(sections) { section in
                    if section == .pinnedNotes {
                        if !snap.pinnedNotes.isEmpty {
                            VStack(alignment: .leading, spacing: 6) {
                                sectionHeader(.pinnedNotes)
                                ForEach(Array(snap.pinnedNotes.prefix(3))) { note in
                                    noteCard(note)
                                }
                            }
                        }
                    } else {
                        let list = Array(projects(for: section).prefix(4))
                        if !list.isEmpty {
                            VStack(alignment: .leading, spacing: 6) {
                                sectionHeader(section)
                                LazyVGrid(
                                    columns: [
                                        GridItem(.flexible(), spacing: 8),
                                        GridItem(.flexible(), spacing: 8)
                                    ],
                                    spacing: 6
                                ) {
                                    ForEach(list) { item in
                                        projectPillRow(item, compact: false)
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    private var primaryProjects: [DesktopWidgetProjectItem] {
        if !snap.selectedProjects.isEmpty { return snap.selectedProjects }
        if !snap.mostOpened.isEmpty { return snap.mostOpened }
        if !snap.favorites.isEmpty { return snap.favorites }
        return snap.recent
    }

    private func projects(for section: DesktopWidgetSectionKind) -> [DesktopWidgetProjectItem] {
        switch section {
        case .mostOpened: return snap.mostOpened
        case .favorites: return snap.favorites
        case .recent: return snap.recent
        case .pinnedNotes: return []
        }
    }

    private func customSectionHeader(title: String, systemImage: String, color: Color) -> some View {
        HStack(spacing: 5) {
            Image(systemName: systemImage)
                .font(.system(size: 10.5, weight: .semibold))
                .foregroundStyle(color)
            Text(title)
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(.secondary)
        }
    }

    private func sectionHeader(_ section: DesktopWidgetSectionKind) -> some View {
        HStack(spacing: 5) {
            Image(systemName: section.systemImage)
                .font(.system(size: 10.5, weight: .semibold))
                .foregroundStyle(section.accentColor)
            Text(section.title)
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(.secondary)
        }
    }

    @ViewBuilder
    private func projectPillRow(_ item: DesktopWidgetProjectItem, compact: Bool) -> some View {
        let dest = URL(string: "devdock://open/\(item.id)") ?? URL(string: "devdock://inspect/\(item.id)")!
        let wsColor = Color(widgetHex: item.workspaceColorHex)

        Link(destination: dest) {
            HStack(spacing: 7) {
                projectBadge(icon: item.icon, name: item.name, color: wsColor)

                Text(item.name)
                    .font(.system(size: compact ? 11.5 : 12, weight: .semibold))
                    .foregroundStyle(.primary)
                    .lineLimit(1)

                Spacer(minLength: 2)

                if snap.showOpenCounts {
                    Text("\(item.openCount)×")
                        .font(.system(size: 10, weight: .bold, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(.blue)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(Color.blue.opacity(0.16), in: Capsule())
                }

                Image(systemName: "play.fill")
                    .font(.system(size: 8.5, weight: .bold))
                    .foregroundStyle(.white)
                    .frame(width: 20, height: 20)
                    .background(Color.blue, in: Circle())
            }
            .padding(.horizontal, 8)
            .padding(.vertical, compact ? 5 : 6)
            .background(Color.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 9, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .strokeBorder(Color.primary.opacity(0.10), lineWidth: 0.75)
            )
        }
    }

    @ViewBuilder
    private func projectBadge(icon: String, name: String, color: Color) -> some View {
        if !icon.hasPrefix("/") && !icon.isEmpty {
            Image(systemName: icon)
                .font(.system(size: 10.5, weight: .semibold))
                .foregroundStyle(color)
                .frame(width: 20, height: 20)
                .background(color.opacity(0.16), in: RoundedRectangle(cornerRadius: 5, style: .continuous))
        } else {
            let letter = String(name.prefix(1)).uppercased()
            Text(letter.isEmpty ? "D" : letter)
                .font(.system(size: 10.5, weight: .bold, design: .rounded))
                .foregroundStyle(.white)
                .frame(width: 20, height: 20)
                .background(color.gradient, in: RoundedRectangle(cornerRadius: 5, style: .continuous))
        }
    }

    @ViewBuilder
    private func noteCard(_ note: DesktopWidgetNoteItem) -> some View {
        let noteColor = Color(widgetHex: note.colorHex)
        let dest = URL(string: "devdock://inspect/\(note.projectId)")!
        let snippet = note.content.trimmingCharacters(in: .whitespacesAndNewlines)

        Link(destination: dest) {
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 5) {
                    Image(systemName: note.isPinned ? "pin.fill" : "note.text")
                        .font(.system(size: 9.5, weight: .semibold))
                        .foregroundStyle(noteColor)
                    Text(note.title.isEmpty ? "Project Notes" : note.title)
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundStyle(.primary)
                        .lineLimit(1)
                    Spacer(minLength: 4)
                    Text(note.projectName)
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                if !snippet.isEmpty {
                    Text(snippet)
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 10)
            .padding(.vertical, 7)
            .background(noteColor.opacity(0.14), in: RoundedRectangle(cornerRadius: 9, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .strokeBorder(noteColor.opacity(0.32), lineWidth: 0.75)
            )
        }
    }

    private func emptyState(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 11.5))
            .foregroundStyle(.secondary)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
            .multilineTextAlignment(.center)
    }
}

private extension Color {
    init(widgetHex: String) {
        let cleaned = widgetHex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: cleaned).scanHexInt64(&int)
        let r, g, b: UInt64
        switch cleaned.count {
        case 6:
            (r, g, b) = ((int >> 16) & 0xFF, (int >> 8) & 0xFF, int & 0xFF)
        default:
            (r, g, b) = (59, 130, 246)
        }
        self.init(
            .sRGB,
            red: Double(r) / 255.0,
            green: Double(g) / 255.0,
            blue: Double(b) / 255.0,
            opacity: 1.0
        )
    }
}

// MARK: - Widget Entrypoint

@main
struct DevDockDesktopWidget: Widget {
    let kind: String = "DevDockDesktopWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: DevDockTimelineProvider()) { entry in
            DevDockDesktopWidgetView(entry: entry)
        }
        .configurationDisplayName("DevDock Projects & Notes")
        .description("Launch your most opened projects and view pinned notes right from your macOS Desktop.")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
    }
}
