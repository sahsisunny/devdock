import AppKit
import Foundation

public struct Workspace: Identifiable, Codable, Hashable, Sendable {
    public let id: String
    public var name: String
    public var description: String
    public var icon: String
    public var colorHex: String
    public var isArchived: Bool
    public var showOnGlobalDashboard: Bool
    public var defaultGitHubAccountId: String?
    public var defaultDirectory: String?
    public let createdAt: Date
    public var updatedAt: Date

    public init(
        id: String = UUID().uuidString,
        name: String,
        description: String = "",
        icon: String = "folder.fill",
        colorHex: String = "#3B82F6",
        isArchived: Bool = false,
        showOnGlobalDashboard: Bool = true,
        defaultGitHubAccountId: String? = nil,
        defaultDirectory: String? = nil,
        createdAt: Date = Date(),
        updatedAt: Date = Date()
    ) {
        self.id = id
        self.name = name
        self.description = description
        self.icon = icon
        self.colorHex = colorHex
        self.isArchived = isArchived
        self.showOnGlobalDashboard = showOnGlobalDashboard
        self.defaultGitHubAccountId = defaultGitHubAccountId
        self.defaultDirectory = defaultDirectory
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }
}

public struct ProjectStatus: Codable, Hashable, Identifiable, Sendable {
    public let id: String
    public var name: String
    public var systemImage: String
    public var colorHex: String
    public var isArchived: Bool
    public var sortOrder: Int

    public var rawValue: String { id }
    public var displayName: String { name }

    public init(
        id: String = UUID().uuidString,
        name: String,
        systemImage: String = "circle.fill",
        colorHex: String = "#3B82F6",
        isArchived: Bool = false,
        sortOrder: Int = 100
    ) {
        self.id = id
        self.name = name
        self.systemImage = systemImage
        self.colorHex = colorHex
        self.isArchived = isArchived
        self.sortOrder = sortOrder
    }

    public init?(rawValue: String) {
        if let builtIn = ProjectStatus.allCases.first(where: { $0.id == rawValue }) {
            self = builtIn
        } else {
            self.init(
                id: rawValue,
                name: rawValue.replacingOccurrences(of: "_", with: " ").capitalized,
                systemImage: "circle.fill",
                colorHex: "#3B82F6"
            )
        }
    }

    public static let idea = ProjectStatus(id: "idea", name: "Idea", systemImage: "lightbulb.fill", colorHex: "#A855F7", sortOrder: 0)
    public static let planning = ProjectStatus(id: "planning", name: "Planning", systemImage: "map.fill", colorHex: "#06B6D4", sortOrder: 1)
    public static let inProgress = ProjectStatus(id: "in_progress", name: "In Progress", systemImage: "hammer.fill", colorHex: "#3B82F6", sortOrder: 2)
    public static let onHold = ProjectStatus(id: "on_hold", name: "On Hold", systemImage: "pause.circle.fill", colorHex: "#F59E0B", sortOrder: 3)
    public static let completed = ProjectStatus(id: "completed", name: "Completed", systemImage: "checkmark.seal.fill", colorHex: "#10B981", sortOrder: 4)
    public static let archived = ProjectStatus(id: "archived", name: "Archived", systemImage: "archivebox.fill", colorHex: "#6B7280", isArchived: true, sortOrder: 5)

    public static let allCases: [ProjectStatus] = [
        .idea, .planning, .inProgress, .onHold, .completed, .archived
    ]
}

public struct ProjectCategory: Identifiable, Codable, Hashable, Sendable {
    public let id: String
    public var name: String
    public var icon: String
    public let createdAt: Date

    public init(
        id: String = UUID().uuidString,
        name: String,
        icon: String = "tag.fill",
        createdAt: Date = Date()
    ) {
        self.id = id
        self.name = name
        self.icon = icon
        self.createdAt = createdAt
    }
}

public struct IDEConfiguration: Identifiable, Codable, Hashable, Sendable {
    public let id: String
    public var name: String
    public var applicationPath: String?
    public var cliCommand: String?
    public var bundleIdentifier: String?
    public var iconName: String
    public var isBuiltIn: Bool
    public let createdAt: Date
    public var updatedAt: Date

    public init(
        id: String = UUID().uuidString,
        name: String,
        applicationPath: String? = nil,
        cliCommand: String? = nil,
        bundleIdentifier: String? = nil,
        iconName: String = "chevron.left.forwardslash.chevron.right",
        isBuiltIn: Bool = false,
        createdAt: Date = Date(),
        updatedAt: Date = Date()
    ) {
        self.id = id
        self.name = name
        self.applicationPath = applicationPath
        self.cliCommand = cliCommand
        self.bundleIdentifier = bundleIdentifier
        self.iconName = iconName
        self.isBuiltIn = isBuiltIn
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }

    public var isAvailableOnSystem: Bool {
        if let appPath = applicationPath, !appPath.isEmpty, FileManager.default.fileExists(atPath: appPath) {
            return true
        }
        if let bundleId = bundleIdentifier, !bundleId.isEmpty,
           NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleId) != nil {
            return true
        }
        if let cli = cliCommand, !cli.isEmpty {
            let commonPaths = [
                "/usr/local/bin/\(cli)",
                "/opt/homebrew/bin/\(cli)",
                "/usr/bin/\(cli)"
            ]
            if commonPaths.contains(where: { FileManager.default.isExecutableFile(atPath: $0) }) {
                return true
            }
        }
        return false
    }
}

public struct Project: Identifiable, Codable, Hashable, Sendable {
    public let id: String
    public var workspaceId: String
    public var categoryId: String?
    public var name: String
    public var description: String
    public var icon: String
    public var directory: String?
    public var ideId: String?
    public var gitHubAccountId: String?
    public var status: ProjectStatus
    public var isFavorite: Bool
    public var tags: [String]
    public var visibleTabs: [String]?
    public var startDate: Date?
    public var notes: String
    public let createdAt: Date
    public var updatedAt: Date
    public var lastOpenedAt: Date?

    public init(
        id: String = UUID().uuidString,
        workspaceId: String,
        categoryId: String? = nil,
        name: String,
        description: String = "",
        icon: String = "cube.box.fill",
        directory: String? = nil,
        ideId: String? = nil,
        gitHubAccountId: String? = nil,
        status: ProjectStatus = .idea,
        isFavorite: Bool = false,
        tags: [String] = [],
        visibleTabs: [String]? = nil,
        startDate: Date? = nil,
        notes: String = "",
        createdAt: Date = Date(),
        updatedAt: Date = Date(),
        lastOpenedAt: Date? = nil
    ) {
        self.id = id
        self.workspaceId = workspaceId
        self.categoryId = categoryId
        self.name = name
        self.description = description
        self.icon = icon
        self.directory = directory
        self.ideId = ideId
        self.gitHubAccountId = gitHubAccountId
        self.status = status
        self.isFavorite = isFavorite
        self.tags = tags
        self.visibleTabs = visibleTabs
        self.startDate = startDate
        self.notes = notes
        self.createdAt = createdAt
        self.updatedAt = updatedAt
        self.lastOpenedAt = lastOpenedAt
    }

    public var hasConfiguredDirectory: Bool {
        guard let directory else { return false }
        return !directory.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    public var isDirectoryValid: Bool {
        guard let directory, !directory.isEmpty else { return false }
        var isDir: ObjCBool = false
        return FileManager.default.fileExists(atPath: directory, isDirectory: &isDir) && isDir.boolValue
    }
}

public struct IDEWorkspaceRecord: Identifiable, Codable, Hashable, Sendable {
    public let id: String
    public var profileId: String
    public var name: String
    public var filePath: String
    public var ideId: String?
    public var icon: String
    public var categoryId: String?
    public let createdAt: Date

    public init(
        id: String = UUID().uuidString,
        profileId: String,
        name: String,
        filePath: String,
        ideId: String? = nil,
        icon: String = "square.stack.3d.up.fill",
        categoryId: String? = nil,
        createdAt: Date = Date()
    ) {
        self.id = id
        self.profileId = profileId
        self.name = name
        self.filePath = filePath
        self.ideId = ideId
        self.icon = icon
        self.categoryId = categoryId
        self.createdAt = createdAt
    }
}
