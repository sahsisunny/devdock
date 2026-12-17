import Foundation

public struct WidgetProjectItem: Codable, Identifiable, Hashable, Sendable {
    public let id: String
    public let name: String
    public let workspaceId: String
    public let workspaceName: String
    public let workspaceColorHex: String
    public let icon: String
    public let openCount: Int
    public let ideName: String?
    public let hasDirectory: Bool

    public init(
        id: String,
        name: String,
        workspaceId: String,
        workspaceName: String,
        workspaceColorHex: String,
        icon: String,
        openCount: Int,
        ideName: String?,
        hasDirectory: Bool
    ) {
        self.id = id
        self.name = name
        self.workspaceId = workspaceId
        self.workspaceName = workspaceName
        self.workspaceColorHex = workspaceColorHex
        self.icon = icon
        self.openCount = openCount
        self.ideName = ideName
        self.hasDirectory = hasDirectory
    }
}

public struct WidgetNoteItem: Codable, Identifiable, Hashable, Sendable {
    public let id: String
    public let projectId: String
    public let projectName: String
    public let title: String
    public let content: String
    public let colorHex: String
    public let isPinned: Bool
    public let updatedAt: Date

    public init(
        id: String,
        projectId: String,
        projectName: String,
        title: String,
        content: String,
        colorHex: String,
        isPinned: Bool,
        updatedAt: Date
    ) {
        self.id = id
        self.projectId = projectId
        self.projectName = projectName
        self.title = title
        self.content = content
        self.colorHex = colorHex
        self.isPinned = isPinned
        self.updatedAt = updatedAt
    }
}

public struct WidgetSnapshot: Codable, Sendable {
    public static let widgetBundleIdentifier = "com.sunnysahsi.devdock.widget"
    public static let fileName = "widget-snapshot.json"

    public let generatedAt: Date
    public let workspaceFilterName: String?
    public let showOpenCounts: Bool
    public let sections: [WidgetSectionKind]
    public let mostOpened: [WidgetProjectItem]
    public let favorites: [WidgetProjectItem]
    public let recent: [WidgetProjectItem]
    public let pinnedNotes: [WidgetNoteItem]
    public let selectedProjects: [WidgetProjectItem]

    public init(
        generatedAt: Date = Date(),
        workspaceFilterName: String? = nil,
        showOpenCounts: Bool = true,
        sections: [WidgetSectionKind] = [.mostOpened, .pinnedNotes],
        mostOpened: [WidgetProjectItem] = [],
        favorites: [WidgetProjectItem] = [],
        recent: [WidgetProjectItem] = [],
        pinnedNotes: [WidgetNoteItem] = [],
        selectedProjects: [WidgetProjectItem] = []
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

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        generatedAt = try c.decode(Date.self, forKey: .generatedAt)
        workspaceFilterName = try c.decodeIfPresent(String.self, forKey: .workspaceFilterName)
        showOpenCounts = try c.decodeIfPresent(Bool.self, forKey: .showOpenCounts) ?? true
        sections = try c.decodeIfPresent([WidgetSectionKind].self, forKey: .sections) ?? [.mostOpened, .pinnedNotes]
        mostOpened = try c.decodeIfPresent([WidgetProjectItem].self, forKey: .mostOpened) ?? []
        favorites = try c.decodeIfPresent([WidgetProjectItem].self, forKey: .favorites) ?? []
        recent = try c.decodeIfPresent([WidgetProjectItem].self, forKey: .recent) ?? []
        pinnedNotes = try c.decodeIfPresent([WidgetNoteItem].self, forKey: .pinnedNotes) ?? []
        selectedProjects = try c.decodeIfPresent([WidgetProjectItem].self, forKey: .selectedProjects) ?? []
    }

    public static func snapshotURLs(userHome: URL = FileManager.default.homeDirectoryForCurrentUser) -> [URL] {
        let appSupport = userHome
            .appendingPathComponent("Library/Application Support/DevDock", isDirectory: true)
            .appendingPathComponent(fileName)
        let widgetContainer = userHome
            .appendingPathComponent("Library/Containers/\(widgetBundleIdentifier)/Data/Library/Application Support", isDirectory: true)
            .appendingPathComponent(fileName)
        return [widgetContainer, appSupport]
    }
}
