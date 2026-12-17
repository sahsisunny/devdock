import Foundation

public struct ConnectedAccount: Identifiable, Codable, Hashable, Sendable {
    public let id: String
    public var provider: String
    public var accountName: String
    public var externalAccountId: String?
    public var avatarUrl: String?
    public var credentialReference: String
    public let createdAt: Date
    public var updatedAt: Date

    public init(
        id: String = UUID().uuidString,
        provider: String = "github",
        accountName: String,
        externalAccountId: String? = nil,
        avatarUrl: String? = nil,
        credentialReference: String,
        createdAt: Date = Date(),
        updatedAt: Date = Date()
    ) {
        self.id = id
        self.provider = provider
        self.accountName = accountName
        self.externalAccountId = externalAccountId
        self.avatarUrl = avatarUrl
        self.credentialReference = credentialReference
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }
}

public struct ProjectRepository: Identifiable, Codable, Hashable, Sendable {
    public let id: String
    public var projectId: String
    public var connectedAccountId: String?
    public var provider: String
    public var externalRepositoryId: String?
    public var owner: String
    public var repositoryName: String
    public var repositoryUrl: String
    public var defaultBranch: String?
    public var isPrimary: Bool
    public var lastSyncedAt: Date?
    public let createdAt: Date
    public var updatedAt: Date

    public var fullName: String { "\(owner)/\(repositoryName)" }

    public init(
        id: String = UUID().uuidString,
        projectId: String,
        connectedAccountId: String? = nil,
        provider: String = "github",
        externalRepositoryId: String? = nil,
        owner: String,
        repositoryName: String,
        repositoryUrl: String,
        defaultBranch: String? = nil,
        isPrimary: Bool = false,
        lastSyncedAt: Date? = nil,
        createdAt: Date = Date(),
        updatedAt: Date = Date()
    ) {
        self.id = id
        self.projectId = projectId
        self.connectedAccountId = connectedAccountId
        self.provider = provider
        self.externalRepositoryId = externalRepositoryId
        self.owner = owner
        self.repositoryName = repositoryName
        self.repositoryUrl = repositoryUrl
        self.defaultBranch = defaultBranch
        self.isPrimary = isPrimary
        self.lastSyncedAt = lastSyncedAt
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }
}

public struct RepositoryCache: Codable, Hashable, Sendable {
    public let repositoryId: String
    public var description: String?
    public var visibility: String
    public var primaryLanguage: String?
    public var starsCount: Int
    public var forksCount: Int
    public var openIssuesCount: Int
    public var openPullRequestsCount: Int
    public var latestCommitSha: String?
    public var latestCommitMessage: String?
    public var latestCommitAuthor: String?
    public var latestCommitDate: Date?
    public var lastUpdatedAt: Date?
    public var lastSyncedAt: Date

    public init(
        repositoryId: String,
        description: String? = nil,
        visibility: String = "public",
        primaryLanguage: String? = nil,
        starsCount: Int = 0,
        forksCount: Int = 0,
        openIssuesCount: Int = 0,
        openPullRequestsCount: Int = 0,
        latestCommitSha: String? = nil,
        latestCommitMessage: String? = nil,
        latestCommitAuthor: String? = nil,
        latestCommitDate: Date? = nil,
        lastUpdatedAt: Date? = nil,
        lastSyncedAt: Date = Date()
    ) {
        self.repositoryId = repositoryId
        self.description = description
        self.visibility = visibility
        self.primaryLanguage = primaryLanguage
        self.starsCount = starsCount
        self.forksCount = forksCount
        self.openIssuesCount = openIssuesCount
        self.openPullRequestsCount = openPullRequestsCount
        self.latestCommitSha = latestCommitSha
        self.latestCommitMessage = latestCommitMessage
        self.latestCommitAuthor = latestCommitAuthor
        self.latestCommitDate = latestCommitDate
        self.lastUpdatedAt = lastUpdatedAt
        self.lastSyncedAt = lastSyncedAt
    }
}

public struct CachedPullRequest: Identifiable, Codable, Hashable, Sendable {
    public let id: String
    public let repositoryId: String
    public let number: Int
    public var title: String
    public var state: String
    public var isDraft: Bool
    public var isMerged: Bool
    public var author: String
    public var sourceBranch: String
    public var targetBranch: String
    public var htmlUrl: String
    public var createdAt: Date
    public var updatedAt: Date

    public init(
        id: String,
        repositoryId: String,
        number: Int,
        title: String,
        state: String,
        isDraft: Bool = false,
        isMerged: Bool = false,
        author: String,
        sourceBranch: String,
        targetBranch: String,
        htmlUrl: String,
        createdAt: Date,
        updatedAt: Date
    ) {
        self.id = id
        self.repositoryId = repositoryId
        self.number = number
        self.title = title
        self.state = state
        self.isDraft = isDraft
        self.isMerged = isMerged
        self.author = author
        self.sourceBranch = sourceBranch
        self.targetBranch = targetBranch
        self.htmlUrl = htmlUrl
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }
}

public struct CachedIssue: Identifiable, Codable, Hashable, Sendable {
    public let id: String
    public let repositoryId: String
    public let number: Int
    public var title: String
    public var state: String
    public var labels: [String]
    public var assignees: [String]
    public var milestone: String?
    public var htmlUrl: String
    public var createdAt: Date
    public var updatedAt: Date

    public init(
        id: String,
        repositoryId: String,
        number: Int,
        title: String,
        state: String,
        labels: [String] = [],
        assignees: [String] = [],
        milestone: String? = nil,
        htmlUrl: String,
        createdAt: Date,
        updatedAt: Date
    ) {
        self.id = id
        self.repositoryId = repositoryId
        self.number = number
        self.title = title
        self.state = state
        self.labels = labels
        self.assignees = assignees
        self.milestone = milestone
        self.htmlUrl = htmlUrl
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }
}

public struct CachedCommit: Identifiable, Codable, Hashable, Sendable {
    public var id: String { "\(repositoryId):\(sha)" }
    public let sha: String
    public let repositoryId: String
    public var message: String
    public var author: String
    public var committedAt: Date
    public var htmlUrl: String

    public var shortSha: String { String(sha.prefix(7)) }

    public init(
        sha: String,
        repositoryId: String,
        message: String,
        author: String,
        committedAt: Date,
        htmlUrl: String
    ) {
        self.sha = sha
        self.repositoryId = repositoryId
        self.message = message
        self.author = author
        self.committedAt = committedAt
        self.htmlUrl = htmlUrl
    }
}

public enum DeploymentStatus: String, Codable, CaseIterable, Identifiable, Sendable {
    case configured = "configured"
    case live = "live"
    case failed = "failed"
    case unknown = "unknown"

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .configured: return "Configured"
        case .live: return "Live"
        case .failed: return "Failed"
        case .unknown: return "Unknown"
        }
    }

    public var colorHex: String {
        switch self {
        case .configured: return "#3B82F6"
        case .live: return "#10B981"
        case .failed: return "#EF4444"
        case .unknown: return "#6B7280"
        }
    }
}

public struct DeploymentEnvironment: Identifiable, Codable, Hashable, Sendable {
    public let id: String
    public let projectId: String
    public var name: String
    public var environmentType: String
    public var provider: String
    public var url: String
    public var branch: String?
    public var status: DeploymentStatus
    public var lastDeployedAt: Date?
    public var notes: String
    public let createdAt: Date
    public var updatedAt: Date

    public init(
        id: String = UUID().uuidString,
        projectId: String,
        name: String,
        environmentType: String = "Production",
        provider: String = "Vercel",
        url: String,
        branch: String? = nil,
        status: DeploymentStatus = .configured,
        lastDeployedAt: Date? = nil,
        notes: String = "",
        createdAt: Date = Date(),
        updatedAt: Date = Date()
    ) {
        self.id = id
        self.projectId = projectId
        self.name = name
        self.environmentType = environmentType
        self.provider = provider
        self.url = url
        self.branch = branch
        self.status = status
        self.lastDeployedAt = lastDeployedAt
        self.notes = notes
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }
}

public struct GitHubWorkflowRun: Identifiable, Codable, Hashable, Sendable {
    public let id: Int
    public let repositoryId: String
    public let repositoryFullName: String
    public let name: String
    public let displayTitle: String
    public let status: String
    public let conclusion: String?
    public let headBranch: String?
    public let event: String
    public let runNumber: Int
    public let htmlUrl: String
    public let createdAt: Date
    public let updatedAt: Date

    public init(
        id: Int,
        repositoryId: String,
        repositoryFullName: String,
        name: String,
        displayTitle: String,
        status: String,
        conclusion: String?,
        headBranch: String?,
        event: String,
        runNumber: Int,
        htmlUrl: String,
        createdAt: Date,
        updatedAt: Date
    ) {
        self.id = id
        self.repositoryId = repositoryId
        self.repositoryFullName = repositoryFullName
        self.name = name
        self.displayTitle = displayTitle
        self.status = status
        self.conclusion = conclusion
        self.headBranch = headBranch
        self.event = event
        self.runNumber = runNumber
        self.htmlUrl = htmlUrl
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }

    public var displayState: String {
        if status != "completed" {
            return status.replacingOccurrences(of: "_", with: " ").capitalized
        }
        return (conclusion ?? "completed").replacingOccurrences(of: "_", with: " ").capitalized
    }

    public var statusColorHex: String {
        if status != "completed" {
            return "#3B82F6"
        }
        switch conclusion {
        case "success": return "#10B981"
        case "failure", "timed_out", "action_required": return "#EF4444"
        case "cancelled", "skipped", "neutral": return "#6B7280"
        default: return "#F59E0B"
        }
    }

    public var statusSystemImage: String {
        if status != "completed" {
            return "clock.arrow.circlepath"
        }
        switch conclusion {
        case "success": return "checkmark.circle.fill"
        case "failure", "timed_out", "action_required": return "xmark.circle.fill"
        case "cancelled", "skipped": return "minus.circle.fill"
        default: return "questionmark.circle.fill"
        }
    }
}

public enum ProjectLinkType: String, Codable, CaseIterable, Identifiable, Sendable {
    case github = "GitHub"
    case liveWebsite = "Live Website"
    case staging = "Staging"
    case documentation = "Documentation"
    case figma = "Figma"
    case api = "API"
    case database = "Database"
    case projectBoard = "Project Board"
    case other = "Other"

    public var id: String { rawValue }

    public var defaultIcon: String {
        switch self {
        case .github: return "chevron.left.forwardslash.chevron.right"
        case .liveWebsite: return "globe"
        case .staging: return "server.rack"
        case .documentation: return "book.fill"
        case .figma: return "paintbrush.fill"
        case .api: return "network"
        case .database: return "cylinder.split.1x2.fill"
        case .projectBoard: return "list.bullet.rectangle.fill"
        case .other: return "link"
        }
    }
}

public struct ProjectLink: Identifiable, Codable, Hashable, Sendable {
    public let id: String
    public let projectId: String
    public var title: String
    public var url: String
    public var type: ProjectLinkType
    public var description: String
    public var icon: String
    public var isPinned: Bool
    public let createdAt: Date

    public init(
        id: String = UUID().uuidString,
        projectId: String,
        title: String,
        url: String,
        type: ProjectLinkType = .other,
        description: String = "",
        icon: String? = nil,
        isPinned: Bool = false,
        createdAt: Date = Date()
    ) {
        self.id = id
        self.projectId = projectId
        self.title = title
        self.url = url
        self.type = type
        self.description = description
        self.icon = icon ?? type.defaultIcon
        self.isPinned = isPinned
        self.createdAt = createdAt
    }
}

public enum ActivityEventType: String, Codable, CaseIterable, Identifiable, Sendable {
    case projectCreated = "project_created"
    case projectOpened = "project_opened"
    case statusChanged = "status_changed"
    case repoConnected = "repo_connected"
    case repoSynced = "repo_synced"
    case deploymentAdded = "deployment_added"
    case pullRequest = "pull_request"
    case issue = "issue"
    case commit = "commit"

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .projectCreated: return "Project Created"
        case .projectOpened: return "Project Opened"
        case .statusChanged: return "Status Changed"
        case .repoConnected: return "Repo Connected"
        case .repoSynced: return "Repo Synced"
        case .deploymentAdded: return "Deployment Added"
        case .pullRequest: return "Pull Request"
        case .issue: return "Issue"
        case .commit: return "Commit"
        }
    }

    public var systemImage: String {
        switch self {
        case .projectCreated: return "plus.square.fill"
        case .projectOpened: return "play.circle.fill"
        case .statusChanged: return "arrow.triangle.2.circlepath"
        case .repoConnected: return "link.badge.plus"
        case .repoSynced: return "arrow.clockwise.circle.fill"
        case .deploymentAdded: return "cloud.fill"
        case .pullRequest: return "arrow.triangle.pull"
        case .issue: return "exclamationmark.circle.fill"
        case .commit: return "point.topleft.down.curvedto.point.bottomright.up"
        }
    }
}

public struct ActivityLog: Identifiable, Codable, Hashable, Sendable {
    public let id: String
    public let workspaceId: String?
    public let projectId: String?
    public let eventType: ActivityEventType
    public let title: String
    public let detail: String
    public let source: String
    public let createdAt: Date

    public init(
        id: String = UUID().uuidString,
        workspaceId: String? = nil,
        projectId: String? = nil,
        eventType: ActivityEventType,
        title: String,
        detail: String = "",
        source: String = "local",
        createdAt: Date = Date()
    ) {
        self.id = id
        self.workspaceId = workspaceId
        self.projectId = projectId
        self.eventType = eventType
        self.title = title
        self.detail = detail
        self.source = source
        self.createdAt = createdAt
    }
}

public struct LocalGitStatus: Equatable, Sendable {
    public let isGitRepository: Bool
    public let currentBranch: String?
    public let aheadCount: Int
    public let behindCount: Int
    public let modifiedCount: Int
    public let stagedCount: Int
    public let untrackedCount: Int
    public let latestCommitSha: String?
    public let latestCommitMessage: String?
    public let latestCommitAuthor: String?
    public let latestCommitDate: String?
    public let remoteUrls: [String: String]

    public var isClean: Bool {
        modifiedCount == 0 && stagedCount == 0 && untrackedCount == 0
    }

    public init(
        isGitRepository: Bool,
        currentBranch: String? = nil,
        aheadCount: Int = 0,
        behindCount: Int = 0,
        modifiedCount: Int = 0,
        stagedCount: Int = 0,
        untrackedCount: Int = 0,
        latestCommitSha: String? = nil,
        latestCommitMessage: String? = nil,
        latestCommitAuthor: String? = nil,
        latestCommitDate: String? = nil,
        remoteUrls: [String: String] = [:]
    ) {
        self.isGitRepository = isGitRepository
        self.currentBranch = currentBranch
        self.aheadCount = aheadCount
        self.behindCount = behindCount
        self.modifiedCount = modifiedCount
        self.stagedCount = stagedCount
        self.untrackedCount = untrackedCount
        self.latestCommitSha = latestCommitSha
        self.latestCommitMessage = latestCommitMessage
        self.latestCommitAuthor = latestCommitAuthor
        self.latestCommitDate = latestCommitDate
        self.remoteUrls = remoteUrls
    }
}
