import Foundation

public struct ProfileDTO: Codable, Equatable, Sendable {
    public let id: String
    public let name: String
    public let icon: String
    public let projectCount: Int
    public let isArchived: Bool
    public let redacted: Bool?

    public init(
        id: String,
        name: String,
        icon: String,
        projectCount: Int,
        isArchived: Bool,
        redacted: Bool? = nil
    ) {
        self.id = id
        self.name = name
        self.icon = icon
        self.projectCount = projectCount
        self.isArchived = isArchived
        self.redacted = redacted
    }
}

public struct ProjectSummaryDTO: Codable, Equatable, Sendable {
    public let id: String
    public let name: String
    public let description: String
    public let profile: NamedRefDTO
    public let category: NamedRefDTO?
    public let status: NamedRefDTO
    public let isFavorite: Bool
    public let tags: [String]
    public let path: String?
    public let preferredIDE: NamedRefDTO?
    public let lastOpenedAt: String?
    public let openCount: Int
    public let redacted: Bool?

    public init(
        id: String,
        name: String,
        description: String,
        profile: NamedRefDTO,
        category: NamedRefDTO?,
        status: NamedRefDTO,
        isFavorite: Bool,
        tags: [String],
        path: String?,
        preferredIDE: NamedRefDTO?,
        lastOpenedAt: String?,
        openCount: Int,
        redacted: Bool? = nil
    ) {
        self.id = id
        self.name = name
        self.description = description
        self.profile = profile
        self.category = category
        self.status = status
        self.isFavorite = isFavorite
        self.tags = tags
        self.path = path
        self.preferredIDE = preferredIDE
        self.lastOpenedAt = lastOpenedAt
        self.openCount = openCount
        self.redacted = redacted
    }
}

public struct NamedRefDTO: Codable, Equatable, Sendable {
    public let id: String
    public let name: String

    public init(id: String, name: String) {
        self.id = id
        self.name = name
    }
}

public struct ProjectLinkDTO: Codable, Equatable, Sendable {
    public let id: String
    public let title: String
    public let url: String
    public let type: String
    public let description: String
    public let isPinned: Bool
    public let redacted: Bool?

    public init(
        id: String,
        title: String,
        url: String,
        type: String,
        description: String,
        isPinned: Bool,
        redacted: Bool? = nil
    ) {
        self.id = id
        self.title = title
        self.url = url
        self.type = type
        self.description = description
        self.isPinned = isPinned
        self.redacted = redacted
    }
}

public struct DeploymentDTO: Codable, Equatable, Sendable {
    public let id: String
    public let name: String
    public let environment: String
    public let provider: String
    public let url: String
    public let branch: String?
    public let status: String
    public let lastDeployedAt: String?
    public let redacted: Bool?

    public init(
        id: String,
        name: String,
        environment: String,
        provider: String,
        url: String,
        branch: String?,
        status: String,
        lastDeployedAt: String?,
        redacted: Bool? = nil
    ) {
        self.id = id
        self.name = name
        self.environment = environment
        self.provider = provider
        self.url = url
        self.branch = branch
        self.status = status
        self.lastDeployedAt = lastDeployedAt
        self.redacted = redacted
    }
}

public struct ChecklistTotalsDTO: Codable, Equatable, Sendable {
    public let open: Int
    public let done: Int

    public init(open: Int, done: Int) {
        self.open = open
        self.done = done
    }
}

public struct ProjectDetailDTO: Codable, Equatable, Sendable {
    public let id: String
    public let name: String
    public let description: String
    public let profile: NamedRefDTO
    public let category: NamedRefDTO?
    public let status: NamedRefDTO
    public let isFavorite: Bool
    public let tags: [String]
    public let path: String?
    public let preferredIDE: NamedRefDTO?
    public let lastOpenedAt: String?
    public let openCount: Int
    public let startDate: String?
    public let landingPageUrl: String?
    public let links: [ProjectLinkDTO]
    public let deployments: [DeploymentDTO]
    public let noteCount: Int
    public let checklist: ChecklistTotalsDTO
    public let git: SafeGitInfo?
    public let gitReason: String?
    public let redacted: Bool?

    public init(
        id: String,
        name: String,
        description: String,
        profile: NamedRefDTO,
        category: NamedRefDTO?,
        status: NamedRefDTO,
        isFavorite: Bool,
        tags: [String],
        path: String?,
        preferredIDE: NamedRefDTO?,
        lastOpenedAt: String?,
        openCount: Int,
        startDate: String?,
        landingPageUrl: String?,
        links: [ProjectLinkDTO],
        deployments: [DeploymentDTO],
        noteCount: Int,
        checklist: ChecklistTotalsDTO,
        git: SafeGitInfo?,
        gitReason: String?,
        redacted: Bool? = nil
    ) {
        self.id = id
        self.name = name
        self.description = description
        self.profile = profile
        self.category = category
        self.status = status
        self.isFavorite = isFavorite
        self.tags = tags
        self.path = path
        self.preferredIDE = preferredIDE
        self.lastOpenedAt = lastOpenedAt
        self.openCount = openCount
        self.startDate = startDate
        self.landingPageUrl = landingPageUrl
        self.links = links
        self.deployments = deployments
        self.noteCount = noteCount
        self.checklist = checklist
        self.git = git
        self.gitReason = gitReason
        self.redacted = redacted
    }
}

public struct ProjectNoteDTO: Codable, Equatable, Sendable {
    public let id: String
    public let title: String
    public let tags: [String]
    public let isPinned: Bool
    public let color: String
    public let updatedAt: String
    public let content: String
    public let checklistItems: [ParsedChecklistItem]
    public let truncated: Bool?
    public let redacted: Bool?

    public init(
        id: String,
        title: String,
        tags: [String],
        isPinned: Bool,
        color: String,
        updatedAt: String,
        content: String,
        checklistItems: [ParsedChecklistItem],
        truncated: Bool? = nil,
        redacted: Bool? = nil
    ) {
        self.id = id
        self.title = title
        self.tags = tags
        self.isPinned = isPinned
        self.color = color
        self.updatedAt = updatedAt
        self.content = content
        self.checklistItems = checklistItems
        self.truncated = truncated
        self.redacted = redacted
    }
}

public struct SearchHitDTO: Codable, Equatable, Sendable {
    public let type: String // "project" | "note" | "link"
    public let projectId: String
    public let projectName: String
    public let snippet: String
    public let redacted: Bool?

    public init(
        type: String,
        projectId: String,
        projectName: String,
        snippet: String,
        redacted: Bool? = nil
    ) {
        self.type = type
        self.projectId = projectId
        self.projectName = projectName
        self.snippet = snippet
        self.redacted = redacted
    }
}

public struct RecentProjectActivityDTO: Codable, Equatable, Sendable {
    public let id: String
    public let name: String
    public let profile: NamedRefDTO
    public let openCount: Int
    public let lastOpenedAt: String?
    public let redacted: Bool?

    public init(
        id: String,
        name: String,
        profile: NamedRefDTO,
        openCount: Int,
        lastOpenedAt: String?,
        redacted: Bool? = nil
    ) {
        self.id = id
        self.name = name
        self.profile = profile
        self.openCount = openCount
        self.lastOpenedAt = lastOpenedAt
        self.redacted = redacted
    }
}

public struct RecentActivityDTO: Codable, Equatable, Sendable {
    public let mostOpened: [RecentProjectActivityDTO]
    public let recentlyOpened: [RecentProjectActivityDTO]
    public let truncated: Bool?

    public init(
        mostOpened: [RecentProjectActivityDTO],
        recentlyOpened: [RecentProjectActivityDTO],
        truncated: Bool? = nil
    ) {
        self.mostOpened = mostOpened
        self.recentlyOpened = recentlyOpened
        self.truncated = truncated
    }
}

public struct ListProfilesResponse: Codable, Equatable, Sendable {
    public let profiles: [ProfileDTO]
    public let truncated: Bool?

    public init(profiles: [ProfileDTO], truncated: Bool? = nil) {
        self.profiles = profiles
        self.truncated = truncated
    }
}

public struct ListProjectsResponse: Codable, Equatable, Sendable {
    public let projects: [ProjectSummaryDTO]
    public let total: Int
    public let offset: Int
    public let limit: Int
    public let truncated: Bool?

    public init(
        projects: [ProjectSummaryDTO],
        total: Int,
        offset: Int,
        limit: Int,
        truncated: Bool? = nil
    ) {
        self.projects = projects
        self.total = total
        self.offset = offset
        self.limit = limit
        self.truncated = truncated
    }
}

public struct GetProjectNotesResponse: Codable, Equatable, Sendable {
    public let projectId: String
    public let notes: [ProjectNoteDTO]
    public let truncated: Bool?

    public init(projectId: String, notes: [ProjectNoteDTO], truncated: Bool? = nil) {
        self.projectId = projectId
        self.notes = notes
        self.truncated = truncated
    }
}

public struct SearchResponse: Codable, Equatable, Sendable {
    public let query: String
    public let hits: [SearchHitDTO]
    public let truncated: Bool?

    public init(query: String, hits: [SearchHitDTO], truncated: Bool? = nil) {
        self.query = query
        self.hits = hits
        self.truncated = truncated
    }
}

public struct ProjectQueryFilter: Sendable {
    public var profile: String?
    public var status: String?
    public var category: String?
    public var query: String?
    public var favoritesOnly: Bool
    public var limit: Int
    public var offset: Int

    public init(
        profile: String? = nil,
        status: String? = nil,
        category: String? = nil,
        query: String? = nil,
        favoritesOnly: Bool = false,
        limit: Int = ReadOnlyDatabaseReader.defaultLimit,
        offset: Int = 0
    ) {
        self.profile = profile
        self.status = status
        self.category = category
        self.query = query
        self.favoritesOnly = favoritesOnly
        self.limit = limit
        self.offset = offset
    }
}
