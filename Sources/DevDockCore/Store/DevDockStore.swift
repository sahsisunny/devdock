import AppKit
import Foundation
import Observation

@MainActor
@Observable
public final class DevDockStore {
    public let database: DatabaseManager
    public let keychain: CredentialStore
    public let github: GitHubService

    public var workspaces: [Workspace] = []
    public var ideWorkspaces: [IDEWorkspaceRecord] = []
    public var categories: [ProjectCategory] = []
    public var statuses: [ProjectStatus] = []
    public var ideConfigurations: [IDEConfiguration] = []
    public var projects: [Project] = []
    public var connectedAccounts: [ConnectedAccount] = []
    public var repositories: [ProjectRepository] = []
    public var repositoryCaches: [String: RepositoryCache] = [:]
    public var pullRequests: [CachedPullRequest] = []
    public var issues: [CachedIssue] = []
    public var commits: [CachedCommit] = []
    public var deployments: [DeploymentEnvironment] = []
    public var projectLinks: [ProjectLink] = []
    public var projectNotes: [ProjectNote] = []
    public var activityLogs: [ActivityLog] = []

    public var localGitStatuses: [String: LocalGitStatus] = [:] // keyed by projectId
    public var syncingRepositoryIds: Set<String> = []
    public var syncErrors: [String: String] = [:] // keyed by repositoryId
    public var workflowRunsByProjectId: [String: [GitHubWorkflowRun]] = [:]
    public var loadingWorkflowProjectIds: Set<String> = []
    public var workflowErrorsByProjectId: [String: String] = [:]
    public var lastBannerMessage: BannerMessage?

    public var updateStatus: AppUpdateStatus = .idle
    public var availableUpdate: AppReleaseInfo?
    public var autoCheckUpdates: Bool = true
    public var skippedUpdateVersion: String?
    public var lastUpdateCheckAt: Date?
    public var showUpdateSheet: Bool = false

    public var projectsRootDirectory: String = ""
    public var organizeByWorkspace: Bool = true
    public var projectsGroupByCategory: Bool = false
    public var projectsCardStyle: String = "Default"
    public var widgetConfig: WidgetConfiguration = WidgetConfiguration()

    public struct BannerMessage: Identifiable, Equatable, Sendable {
        public let id = UUID()
        public let title: String
        public let detail: String
        public let isError: Bool

        public init(title: String, detail: String, isError: Bool) {
            self.title = title
            self.detail = detail
            self.isError = isError
        }
    }

    public init(
        database: DatabaseManager? = nil,
        keychain: CredentialStore = KeychainService(),
        github: GitHubService = GitHubService()
    ) throws {
        self.database = try database ?? DatabaseManager()
        self.keychain = keychain
        self.github = github

        try loadAll()
        try deduplicateAccounts()
        try seedDefaultsIfNeeded()
    }

    public func deduplicateAccounts() throws {
        let removedRefs = try database.deduplicateConnectedAccounts()
        if !removedRefs.isEmpty {
            for ref in removedRefs {
                try? keychain.deleteToken(reference: ref)
            }
            connectedAccounts = try database.fetchConnectedAccounts()
            workspaces = try database.fetchWorkspaces()
            projects = try database.fetchProjects()
            repositories = try database.fetchProjectRepositories()
        }
    }

    public func loadAll() throws {
        workspaces = try database.fetchWorkspaces()
        ideWorkspaces = try database.fetchIDEWorkspaces()
        categories = try database.fetchCategories()
        statuses = try database.fetchStatuses()
        ideConfigurations = try database.fetchIDEConfigurations()
        projects = try database.fetchProjects()
        connectedAccounts = try database.fetchConnectedAccounts()
        repositories = try database.fetchProjectRepositories()
        repositoryCaches = try database.fetchRepositoryCaches()
        pullRequests = try database.fetchPullRequests()
        issues = try database.fetchIssues()
        commits = try database.fetchCommits()
        deployments = try database.fetchDeployments()
        projectLinks = try database.fetchProjectLinks()
        projectNotes = try database.fetchProjectNotes()
        activityLogs = try database.fetchActivityLogs()
        projectsRootDirectory = (try? database.getSetting(forKey: "projects_root_directory")) ?? ""
        organizeByWorkspace = ((try? database.getSetting(forKey: "organize_by_workspace")) ?? "true") != "false"
        projectsGroupByCategory = (try? database.getSetting(forKey: "projects_group_by_category")) == "true"
        let savedCardStyle = (try? database.getSetting(forKey: "projects_card_style"))?.trimmingCharacters(in: .whitespacesAndNewlines)
        projectsCardStyle = (savedCardStyle?.isEmpty == false) ? savedCardStyle! : "Default"
        autoCheckUpdates = ((try? database.getSetting(forKey: "auto_check_updates")) ?? "true") != "false"
        let savedSkipped = (try? database.getSetting(forKey: "skipped_update_version"))?.trimmingCharacters(in: .whitespacesAndNewlines)
        skippedUpdateVersion = (savedSkipped?.isEmpty == false) ? savedSkipped : nil
        if let rawChecked = try? database.getSetting(forKey: "last_update_check_at"),
           let ts = Double(rawChecked) {
            lastUpdateCheckAt = Date(timeIntervalSince1970: ts)
        } else {
            lastUpdateCheckAt = nil
        }
        if let rawWidget = try? database.getSetting(forKey: "widget_configuration"),
           let data = rawWidget.data(using: .utf8),
           let decoded = try? JSONDecoder().decode(WidgetConfiguration.self, from: data) {
            widgetConfig = decoded
        } else {
            widgetConfig = WidgetConfiguration()
        }
    }

    private func seedDefaultsIfNeeded() throws {
        if statuses.isEmpty {
            for st in ProjectStatus.allCases {
                try database.saveStatus(st)
            }
            statuses = try database.fetchStatuses()
        }

        let seeded = try database.getSetting(forKey: "did_seed_defaults")
        if seeded == "true" {
            // Ensure newly added built-in IDEs (e.g. Antigravity IDE) are registered in existing DBs
            var updatedIDEs = false
            let builtIns = IDEService.defaultBuiltInIDEs()
            let existingById = Dictionary(uniqueKeysWithValues: ideConfigurations.map { ($0.id, $0) })
            for ide in builtIns {
                if let existing = existingById[ide.id] {
                    if ide.id == "builtin-antigravity",
                       let targetPath = ide.applicationPath,
                       FileManager.default.fileExists(atPath: targetPath),
                       existing.applicationPath != targetPath || existing.bundleIdentifier != ide.bundleIdentifier {
                        var updated = existing
                        updated.name = ide.name
                        updated.applicationPath = targetPath
                        updated.bundleIdentifier = ide.bundleIdentifier
                        updated.updatedAt = Date()
                        try database.saveIDEConfiguration(updated)
                        updatedIDEs = true
                    }
                } else {
                    try database.saveIDEConfiguration(ide)
                    updatedIDEs = true
                }
            }
            if updatedIDEs {
                ideConfigurations = try database.fetchIDEConfigurations()
            }
            return
        }

        if workspaces.isEmpty {
            let defaults = SharedDefaultsLoader.profiles()
            for (name, desc, icon, color) in defaults {
                let ws = Workspace(name: name, description: desc, icon: icon, colorHex: color)
                try database.saveWorkspace(ws)
            }
        }

        if categories.isEmpty {
            let defaultCategories = SharedDefaultsLoader.categories()
            for (name, icon) in defaultCategories {
                try database.saveCategory(ProjectCategory(name: name, icon: icon))
            }
        }

        if ideConfigurations.isEmpty {
            for ide in IDEService.defaultBuiltInIDEs() {
                try database.saveIDEConfiguration(ide)
            }
        }

        try database.setSetting("true", forKey: "did_seed_defaults")
        try loadAll()
    }

    // MARK: - Workspaces

    public func createWorkspace(name: String, description: String, icon: String, colorHex: String) throws -> Workspace {
        let ws = Workspace(name: name, description: description, icon: icon, colorHex: colorHex)
        try database.saveWorkspace(ws)
        workspaces = try database.fetchWorkspaces()
        return ws
    }

    public func ideWorkspaces(in profileId: String) -> [IDEWorkspaceRecord] {
        ideWorkspaces.filter { $0.profileId == profileId }
    }

    @discardableResult
    public func addCodeWorkspaceToProfile(
        parsed: ParsedCodeWorkspace,
        profileId: String,
        name: String,
        ideId: String?,
        icon: String = "square.stack.3d.up.fill",
        categoryId: String? = nil,
        alsoImportFoldersAsProjects: Bool
    ) throws -> (record: IDEWorkspaceRecord, importedProjects: Int) {
        let finalName = name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? parsed.name : name.trimmingCharacters(in: .whitespacesAndNewlines)
        let record = IDEWorkspaceRecord(
            profileId: profileId,
            name: finalName,
            filePath: parsed.filePath,
            ideId: ideId,
            icon: icon,
            categoryId: categoryId
        )
        try database.saveIDEWorkspace(record)
        ideWorkspaces = try database.fetchIDEWorkspaces()

        var importedCount = 0
        if alsoImportFoldersAsProjects {
            let existingDirs = Set(projects(in: profileId).compactMap(\.directory))
            for folder in parsed.folders where !existingDirs.contains(folder.path) {
                let detectedIcon = ProjectResourceService.detectProjectIcon(in: folder.path)
                    ?? ProjectSuggestionService.heuristicIcon(forCategory: nil, tags: [], name: folder.name)
                let inferredCatId = inferCategoryId(forFolderName: folder.name)
                _ = try createProject(
                    workspaceId: profileId,
                    name: folder.name,
                    description: "",
                    icon: detectedIcon,
                    categoryId: inferredCatId,
                    status: .inProgress,
                    directory: folder.path,
                    ideId: ideId
                )
                importedCount += 1
            }
        }

        let profileName = workspaces.first(where: { $0.id == profileId })?.name ?? "Profile"
        lastBannerMessage = BannerMessage(
            title: "Added \(finalName) to \(profileName)",
            detail: "\(parsed.folders.count) folder\(parsed.folders.count == 1 ? "" : "s") in .code-workspace",
            isError: false
        )
        return (record, importedCount)
    }

    public func openIDEWorkspaceRecord(_ record: IDEWorkspaceRecord) {
        if let profile = workspaces.first(where: { $0.id == record.profileId }),
           let accountId = profile.defaultGitHubAccountId,
           let account = connectedAccounts.first(where: { $0.id == accountId }),
           account.provider == "github" {
            _ = LocalGitService.switchActiveGitHubAccount(username: account.accountName)
        }
        guard let ide = ideConfigurations.first(where: { $0.id == record.ideId }) ?? installedIDEs.first else {
            lastBannerMessage = BannerMessage(title: "IDE Not Found", detail: "Select an IDE for this .code-workspace.", isError: true)
            return
        }
        do {
            try IDEWorkspaceService.launchWorkspaceFile(at: record.filePath, with: ide)
            lastBannerMessage = BannerMessage(
                title: "Opened \(record.name)",
                detail: "Launched in \(ide.name)",
                isError: false
            )
        } catch {
            lastBannerMessage = BannerMessage(
                title: "Unable to Open Workspace",
                detail: error.localizedDescription,
                isError: true
            )
        }
    }

    public func deleteIDEWorkspaceRecord(_ record: IDEWorkspaceRecord) throws {
        try database.deleteIDEWorkspace(id: record.id)
        ideWorkspaces = try database.fetchIDEWorkspaces()
    }

    public func updateIDEWorkspaceRecord(_ record: IDEWorkspaceRecord) throws {
        try database.saveIDEWorkspace(record)
        ideWorkspaces = try database.fetchIDEWorkspaces()
        lastBannerMessage = BannerMessage(title: "Updated \(record.name)", detail: ".code-workspace settings saved.", isError: false)
    }

    public func inferCategoryId(forFolderName name: String) -> String? {
        let n = name.lowercased()
        let findCat: ([String]) -> String? = { keywords in
            self.categories.first { cat in
                let c = cat.name.lowercased()
                return keywords.contains { c.contains($0) }
            }?.id
        }

        if n.contains("mobile") || n.contains("ios") || n.contains("android") || n.contains("flutter") || n.contains("expo") || n.contains("react-native") {
            return findCat(["mobile"])
        }
        if n.contains("frontend") || n.contains("web") || n.contains("client") || n.contains("portal") || n.contains("next") || n.contains("react") || n.contains("vue") {
            return findCat(["web", "frontend"])
        }
        if n.contains("service") || n.contains("backend") || n.contains("api") || n.contains("server") || n.contains("auth") || n.contains("gateway") || n.contains("worker") || n.contains("reporting") || n.contains("reservation") || n.contains("config") {
            return findCat(["backend", "api"])
        }
        if n.contains("ai") || n.contains("ml") || n.contains("llm") || n.contains("rag") || n.contains("agent") {
            return findCat(["ai", "machine learning"])
        }
        if n.contains("auto") || n.contains("cli") || n.contains("script") || n.contains("devops") || n.contains("infra") {
            return findCat(["automation"])
        }
        return nil
    }

    public func workspaceFolderCount(for workspaceId: String) -> Int {
        projects.filter { $0.workspaceId == workspaceId && $0.hasConfiguredDirectory }.count
    }

    public func importCodeWorkspace(
        parsed: ParsedCodeWorkspace,
        workspaceName: String,
        ideId: String?,
        colorHex: String = "#3B82F6"
    ) throws -> (workspace: Workspace, projectCount: Int) {
        let ws = try createWorkspace(
            name: workspaceName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? parsed.name : workspaceName,
            description: "Imported from \(URL(fileURLWithPath: parsed.filePath).lastPathComponent) (\(parsed.folders.count) folders)",
            icon: "square.stack.3d.up.fill",
            colorHex: colorHex
        )

        var importedCount = 0
        for folder in parsed.folders {
            let detectedIcon = ProjectResourceService.detectProjectIcon(in: folder.path)
                ?? ProjectSuggestionService.heuristicIcon(forCategory: nil, tags: [], name: folder.name)
            _ = try createProject(
                workspaceId: ws.id,
                name: folder.name,
                description: "",
                icon: detectedIcon,
                status: .inProgress,
                directory: folder.path,
                ideId: ideId
            )
            importedCount += 1
        }

        lastBannerMessage = BannerMessage(
            title: "Imported \(ws.name)",
            detail: "\(importedCount) folder\(importedCount == 1 ? "" : "s") added",
            isError: false
        )
        return (ws, importedCount)
    }

    public func openWorkspaceInIDE(_ workspace: Workspace, ide: IDEConfiguration) {
        if let accountId = workspace.defaultGitHubAccountId,
           let account = connectedAccounts.first(where: { $0.id == accountId }),
           account.provider == "github" {
            _ = LocalGitService.switchActiveGitHubAccount(username: account.accountName)
        }

        let wsProjects = projects(in: workspace.id)
        do {
            _ = try IDEWorkspaceService.openWorkspaceInIDE(workspace: workspace, projects: wsProjects, ide: ide)
            let folderCount = wsProjects.filter(\.isDirectoryValid).count
            lastBannerMessage = BannerMessage(
                title: "Opened \(workspace.name) Workspace",
                detail: "\(folderCount) folder\(folderCount == 1 ? "" : "s") in \(ide.name)",
                isError: false
            )
        } catch {
            lastBannerMessage = BannerMessage(
                title: "Unable to Open Workspace",
                detail: error.localizedDescription,
                isError: true
            )
        }
    }

    public func exportCodeWorkspace(_ workspace: Workspace, to destinationURL: URL) {
        let wsProjects = projects(in: workspace.id)
        do {
            let url = try IDEWorkspaceService.writeCodeWorkspaceFile(workspace: workspace, projects: wsProjects, to: destinationURL)
            lastBannerMessage = BannerMessage(
                title: "Exported .code-workspace",
                detail: url.lastPathComponent,
                isError: false
            )
        } catch {
            lastBannerMessage = BannerMessage(
                title: "Export Failed",
                detail: error.localizedDescription,
                isError: true
            )
        }
    }

    public func updateWorkspace(_ workspace: Workspace) throws {
        var updated = workspace
        updated.updatedAt = Date()
        try database.saveWorkspace(updated)
        workspaces = try database.fetchWorkspaces()
    }

    public func deleteWorkspace(_ workspace: Workspace) throws {
        try database.deleteWorkspace(id: workspace.id)
        try loadAll()
    }

    // MARK: - Categories

    public func createCategory(name: String, icon: String) throws {
        let category = ProjectCategory(name: name, icon: icon)
        try database.saveCategory(category)
        categories = try database.fetchCategories()
    }

    public func saveCategory(_ category: ProjectCategory) throws {
        try database.saveCategory(category)
        categories = try database.fetchCategories()
    }

    public func deleteCategory(_ category: ProjectCategory) throws {
        try database.deleteCategory(id: category.id)
        try loadAll()
    }

    // MARK: - Statuses

    public func saveStatus(_ status: ProjectStatus) throws {
        try database.saveStatus(status)
        statuses = try database.fetchStatuses()
    }

    public func deleteStatus(_ status: ProjectStatus) throws {
        try database.deleteStatus(id: status.id)
        statuses = try database.fetchStatuses()
    }

    public func resolvedStatus(for project: Project) -> ProjectStatus {
        statuses.first(where: { $0.id == project.status.id }) ?? project.status
    }

    // MARK: - IDEs

    public func saveIDE(_ ide: IDEConfiguration) throws {
        var updated = ide
        updated.updatedAt = Date()
        try database.saveIDEConfiguration(updated)
        ideConfigurations = try database.fetchIDEConfigurations()
    }

    public func deleteIDE(_ ide: IDEConfiguration) throws {
        try database.deleteIDEConfiguration(id: ide.id)
        try loadAll()
    }

    // MARK: - Projects

    public func createProject(
        workspaceId: String,
        name: String,
        description: String = "",
        icon: String = "cube.box.fill",
        categoryId: String? = nil,
        status: ProjectStatus = .idea,
        directory: String? = nil,
        ideId: String? = nil,
        gitHubAccountId: String? = nil,
        tags: [String] = [],
        notes: String = "",
        landingPageUrl: String? = nil
    ) throws -> Project {
        let trimmedLanding = landingPageUrl?.trimmingCharacters(in: .whitespacesAndNewlines)
        let project = Project(
            workspaceId: workspaceId,
            categoryId: categoryId,
            name: name,
            description: description,
            icon: icon,
            directory: directory,
            ideId: ideId,
            gitHubAccountId: gitHubAccountId,
            status: status,
            tags: tags,
            notes: notes,
            landingPageUrl: (trimmedLanding?.isEmpty == false) ? trimmedLanding : nil
        )
        try database.saveProject(project)
        if !notes.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            let initialNote = ProjectNote(
                projectId: project.id,
                title: "Project Notes",
                content: notes,
                isPinned: true
            )
            try database.saveProjectNote(initialNote)
            projectNotes = try database.fetchProjectNotes()
        }
        try logActivity(
            workspaceId: workspaceId,
            projectId: project.id,
            eventType: .projectCreated,
            title: "Created project \(project.name)",
            detail: "Status: \(project.status.displayName)"
        )
        projects = try database.fetchProjects()
        return project
    }

    public func updateProject(_ project: Project, previousStatus: ProjectStatus? = nil) throws {
        var updated = project
        updated.updatedAt = Date()
        try database.saveProject(updated)
        if let previousStatus, previousStatus != updated.status {
            try logActivity(
                workspaceId: updated.workspaceId,
                projectId: updated.id,
                eventType: .statusChanged,
                title: "\(updated.name) moved to \(updated.status.displayName)",
                detail: "From \(previousStatus.displayName)"
            )
        }
        projects = try database.fetchProjects()
    }

    public func toggleFavorite(_ project: Project) throws {
        var updated = project
        updated.isFavorite.toggle()
        updated.updatedAt = Date()
        try database.saveProject(updated)
        projects = try database.fetchProjects()
    }

    public func moveProject(_ project: Project, toWorkspaceId targetWorkspaceId: String) throws {
        guard project.workspaceId != targetWorkspaceId else { return }
        guard let targetWorkspace = workspaces.first(where: { $0.id == targetWorkspaceId }) else { return }

        var updated = project
        updated.workspaceId = targetWorkspaceId
        updated.updatedAt = Date()
        try database.saveProject(updated)
        try logActivity(
            workspaceId: targetWorkspaceId,
            projectId: updated.id,
            eventType: .statusChanged,
            title: "Moved \(updated.name) to \(targetWorkspace.name)",
            detail: "Workspace updated"
        )
        projects = try database.fetchProjects()
        lastBannerMessage = BannerMessage(
            title: "Moved \(updated.name)",
            detail: "Now in \(targetWorkspace.name)",
            isError: false
        )
    }

    public func deleteProject(_ project: Project) throws {
        try database.deleteProject(id: project.id)
        try loadAll()
    }

    // MARK: - Launch & Local Actions

    public func effectiveGitHubAccount(for project: Project) -> ConnectedAccount? {
        if let accountId = project.gitHubAccountId,
           let account = connectedAccounts.first(where: { $0.id == accountId }) {
            return account
        }
        if let workspace = workspaces.first(where: { $0.id == project.workspaceId }),
           let wsAccountId = workspace.defaultGitHubAccountId,
           let account = connectedAccounts.first(where: { $0.id == wsAccountId }) {
            return account
        }
        return nil
    }

    public func setProjectsRootDirectory(_ path: String) throws {
        let trimmed = path.trimmingCharacters(in: .whitespacesAndNewlines)
        try database.setSetting(trimmed, forKey: "projects_root_directory")
        projectsRootDirectory = trimmed
    }

    public func setOrganizeByWorkspace(_ enabled: Bool) throws {
        try database.setSetting(enabled ? "true" : "false", forKey: "organize_by_workspace")
        organizeByWorkspace = enabled
    }

    public func setProjectsGroupByCategory(_ enabled: Bool) throws {
        try database.setSetting(enabled ? "true" : "false", forKey: "projects_group_by_category")
        projectsGroupByCategory = enabled
    }

    public func setProjectsCardStyle(_ styleRawValue: String) throws {
        let trimmed = styleRawValue.trimmingCharacters(in: .whitespacesAndNewlines)
        let resolved = trimmed.isEmpty ? "Default" : trimmed
        try database.setSetting(resolved, forKey: "projects_card_style")
        projectsCardStyle = resolved
    }

    public func workspaceTargetDirectory(for workspace: Workspace) -> String? {
        if let custom = workspace.defaultDirectory, !custom.isEmpty {
            return custom
        }
        guard !projectsRootDirectory.isEmpty else { return nil }
        var baseURL = URL(fileURLWithPath: projectsRootDirectory, isDirectory: true)
        if organizeByWorkspace {
            let safeWsName = workspace.name.replacingOccurrences(of: "/", with: "-")
            baseURL = baseURL.appendingPathComponent(safeWsName, isDirectory: true)
        }
        return baseURL.path
    }

    public func targetOrganizedPath(for project: Project) -> String? {
        guard let currentDir = project.directory, !currentDir.isEmpty else { return nil }
        let folderName = URL(fileURLWithPath: currentDir).lastPathComponent
        if let ws = workspaces.first(where: { $0.id == project.workspaceId }),
           let wsTarget = workspaceTargetDirectory(for: ws) {
            return URL(fileURLWithPath: wsTarget, isDirectory: true)
                .appendingPathComponent(folderName, isDirectory: true).path
        }
        guard !projectsRootDirectory.isEmpty else { return nil }
        return URL(fileURLWithPath: projectsRootDirectory, isDirectory: true)
            .appendingPathComponent(folderName, isDirectory: true).path
    }

    public func isProjectOutsideRoot(_ project: Project) -> Bool {
        guard project.isDirectoryValid,
              let current = project.directory,
              let target = targetOrganizedPath(for: project) else { return false }
        return URL(fileURLWithPath: current).standardizedFileURL.path != URL(fileURLWithPath: target).standardizedFileURL.path
    }

    public func projectsOutsideFolder(in workspaceId: String) -> [Project] {
        projects.filter { $0.workspaceId == workspaceId && isProjectOutsideRoot($0) }
    }

    @discardableResult
    public func organizeProjects(in workspaceId: String) -> (moved: Int, skipped: Int) {
        var moved = 0
        var skipped = 0
        for project in projectsOutsideFolder(in: workspaceId) {
            do {
                _ = try moveProjectDirectory(project)
                moved += 1
            } catch {
                skipped += 1
            }
        }
        let wsName = workspaces.first(where: { $0.id == workspaceId })?.name ?? "Workspace"
        lastBannerMessage = BannerMessage(
            title: "Organized \(wsName) Folders",
            detail: "\(moved) moved\(skipped > 0 ? ", \(skipped) skipped" : "")",
            isError: false
        )
        return (moved, skipped)
    }

    @discardableResult
    public func moveProjectDirectory(_ project: Project, toParentDirectory customParent: String? = nil) throws -> String {
        guard let currentPath = project.directory, !currentPath.isEmpty, project.isDirectoryValid else {
            throw IDELaunchError.missingDirectory
        }

        let sourceURL = URL(fileURLWithPath: currentPath).standardizedFileURL
        let destinationURL: URL
        if let customParent, !customParent.isEmpty {
            destinationURL = URL(fileURLWithPath: customParent, isDirectory: true)
                .appendingPathComponent(sourceURL.lastPathComponent, isDirectory: true)
                .standardizedFileURL
        } else if let targetPath = targetOrganizedPath(for: project) {
            destinationURL = URL(fileURLWithPath: targetPath).standardizedFileURL
        } else {
            throw IDELaunchError.launchFailed("No Projects Root Folder configured in Settings.")
        }

        if sourceURL.path == destinationURL.path {
            return destinationURL.path
        }

        let fm = FileManager.default
        if fm.fileExists(atPath: destinationURL.path) {
            throw IDELaunchError.launchFailed("A folder already exists at \(destinationURL.path)")
        }

        let parentURL = destinationURL.deletingLastPathComponent()
        try fm.createDirectory(at: parentURL, withIntermediateDirectories: true)
        try fm.moveItem(at: sourceURL, to: destinationURL)

        var updated = project
        updated.directory = destinationURL.path
        updated.updatedAt = Date()
        try database.saveProject(updated)
        projects = try database.fetchProjects()

        lastBannerMessage = BannerMessage(
            title: "Moved \(project.name) Folder",
            detail: destinationURL.path,
            isError: false
        )
        return destinationURL.path
    }

    public func organizeAllProjectDirectories() -> (moved: Int, skipped: Int) {
        var moved = 0
        var skipped = 0
        for project in projects where isProjectOutsideRoot(project) {
            do {
                _ = try moveProjectDirectory(project)
                moved += 1
            } catch {
                skipped += 1
            }
        }
        lastBannerMessage = BannerMessage(
            title: "Folder Organization Complete",
            detail: "\(moved) moved\(skipped > 0 ? ", \(skipped) skipped" : "")",
            isError: false
        )
        return (moved, skipped)
    }

    public func createShortcut(for project: Project, at destinationURL: URL) {
        let ide = ideConfigurations.first(where: { $0.id == project.ideId })
        let account = effectiveGitHubAccount(for: project)
        do {
            let createdURL = try IDEService.createProjectShortcut(
                project: project,
                ide: ide,
                gitHubAccount: account,
                destinationURL: destinationURL
            )
            lastBannerMessage = BannerMessage(
                title: "Shortcut Created",
                detail: createdURL.path,
                isError: false
            )
        } catch {
            lastBannerMessage = BannerMessage(
                title: "Shortcut Failed",
                detail: error.localizedDescription,
                isError: true
            )
        }
    }

    public func openProjectInIDE(_ project: Project) {
        let ide = ideConfigurations.first(where: { $0.id == project.ideId })
        let assignedAccount = effectiveGitHubAccount(for: project)

        if let assignedAccount, assignedAccount.provider == "github" {
            _ = LocalGitService.switchActiveGitHubAccount(username: assignedAccount.accountName)
        }

        do {
            try IDEService.launchProject(project, ide: ide)
            var updated = project
            updated.lastOpenedAt = Date()
            updated.updatedAt = Date()
            updated.openCount += 1
            try database.saveProject(updated)
            let accountDetail = assignedAccount.map { " • GitHub: @\($0.accountName)" } ?? ""
            try logActivity(
                workspaceId: project.workspaceId,
                projectId: project.id,
                eventType: .projectOpened,
                title: "Opened \(project.name)",
                detail: (ide.map { "in \($0.name)" } ?? "") + accountDetail
            )
            projects = try database.fetchProjects()
            lastBannerMessage = BannerMessage(
                title: "Launched \(project.name)",
                detail: (ide.map { "Opened in \($0.name)" } ?? "Opened") + accountDetail,
                isError: false
            )
        } catch {
            lastBannerMessage = BannerMessage(
                title: "Unable to Open \(project.name)",
                detail: error.localizedDescription,
                isError: true
            )
        }
    }

    public func openProjectInFinder(_ project: Project) {
        guard let dir = project.directory, !dir.isEmpty else {
            lastBannerMessage = BannerMessage(title: "No Directory", detail: "Configure a local directory in Project Settings.", isError: true)
            return
        }
        do {
            try IDEService.openInFinder(path: dir)
        } catch {
            lastBannerMessage = BannerMessage(title: "Folder Not Found", detail: error.localizedDescription, isError: true)
        }
    }

    public func openProjectInTerminal(_ project: Project) {
        guard let dir = project.directory, !dir.isEmpty else {
            lastBannerMessage = BannerMessage(title: "No Directory", detail: "Configure a local directory in Project Settings.", isError: true)
            return
        }
        do {
            try IDEService.openInTerminal(path: dir)
        } catch {
            lastBannerMessage = BannerMessage(title: "Terminal Launch Failed", detail: error.localizedDescription, isError: true)
        }
    }

    public func primaryRepositoryURL(for project: Project) -> URL? {
        let repos = repositories(for: project.id)
        if let repo = repos.first(where: { $0.isPrimary }) ?? repos.first,
           let url = normalizedExternalURL(repo.repositoryUrl) {
            return url
        }
        if let link = links(for: project.id).first(where: { $0.type == .github }),
           let url = normalizedExternalURL(link.url) {
            return url
        }
        return nil
    }

    public func resolvedLandingPageURL(for project: Project) -> URL? {
        if let explicit = project.landingPageUrl,
           let url = normalizedExternalURL(explicit) {
            return url
        }
        let webDeployments = deployments(for: project.id).filter { dep in
            let lowerURL = dep.url.lowercased()
            let lowerProvider = dep.provider.lowercased()
            let isStoreOrRelease = lowerURL.contains("play.google.com")
                || lowerURL.contains("apps.apple.com")
                || lowerURL.contains("testflight.apple.com")
                || lowerURL.contains("/releases")
                || lowerProvider.contains("play store")
                || lowerProvider.contains("app store")
                || lowerProvider.contains("testflight")
            return !isStoreOrRelease && normalizedExternalURL(dep.url) != nil
        }
        if let preferred = webDeployments.first(where: {
            $0.provider.caseInsensitiveCompare("Deployed URL") == .orderedSame
                || $0.environmentType.caseInsensitiveCompare("Production") == .orderedSame
        }) ?? webDeployments.first,
           let url = normalizedExternalURL(preferred.url) {
            return url
        }
        if let websiteLink = links(for: project.id).first(where: { $0.type == .liveWebsite }),
           let url = normalizedExternalURL(websiteLink.url) {
            return url
        }
        return nil
    }

    public func openProjectRepository(_ project: Project) {
        guard let url = primaryRepositoryURL(for: project) else {
            lastBannerMessage = BannerMessage(
                title: "No Repository Linked",
                detail: "Connect a GitHub repository in \(project.name) to open it from DevDock.",
                isError: true
            )
            return
        }
        NSWorkspace.shared.open(url)
    }

    public func openProjectLandingPage(_ project: Project) {
        guard let url = resolvedLandingPageURL(for: project) else {
            lastBannerMessage = BannerMessage(
                title: "No Landing Page Set",
                detail: "Add a Landing Page URL in Project Settings or Deployments for \(project.name).",
                isError: true
            )
            return
        }
        NSWorkspace.shared.open(url)
    }

    private func normalizedExternalURL(_ raw: String) -> URL? {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        if trimmed.contains("://") {
            return URL(string: trimmed)
        }
        if trimmed.contains(".") {
            return URL(string: "https://\(trimmed)")
        }
        return nil
    }

    public func refreshLocalGitStatus(for project: Project) async {
        guard let dir = project.directory, !dir.isEmpty else {
            localGitStatuses[project.id] = LocalGitStatus(isGitRepository: false)
            return
        }
        let status = await LocalGitService.inspect(directory: dir)
        localGitStatuses[project.id] = status
    }

    // MARK: - GitHub Accounts & Repositories

    public func connectGitHubAccount(token: String) async throws -> ConnectedAccount {
        let trimmed = token.trimmingCharacters(in: .whitespacesAndNewlines)
        let user = try await github.verifyToken(trimmed)

        if let existing = connectedAccounts.first(where: {
            $0.provider == "github" && $0.accountName.caseInsensitiveCompare(user.login) == .orderedSame
        }) {
            try keychain.saveToken(trimmed, reference: existing.credentialReference)
            var updated = existing
            updated.avatarUrl = user.avatarUrl
            updated.externalAccountId = String(user.id)
            updated.updatedAt = Date()
            try database.saveConnectedAccount(updated)
            connectedAccounts = try database.fetchConnectedAccounts()
            return updated
        }

        let accountId = UUID().uuidString
        let credRef = "com.devdock.github.\(accountId)"
        try keychain.saveToken(trimmed, reference: credRef)

        let account = ConnectedAccount(
            id: accountId,
            provider: "github",
            accountName: user.login,
            externalAccountId: String(user.id),
            avatarUrl: user.avatarUrl,
            credentialReference: credRef
        )
        try database.saveConnectedAccount(account)
        connectedAccounts = try database.fetchConnectedAccounts()
        return account
    }

    public func connectUsingLocalGitHubAccount() async throws -> (account: ConnectedAccount, source: String) {
        let accounts = try await connectAllLocalGitHubAccounts()
        guard let first = accounts.first else {
            throw GitHubError.missingCredential
        }
        return (first, "GitHub CLI (gh)")
    }

    @discardableResult
    public func connectAllLocalGitHubAccounts() async throws -> [ConnectedAccount] {
        let detectedList = await Task.detached(priority: .userInitiated) {
            LocalGitService.detectAllLocalGitHubAccounts()
        }.value

        guard !detectedList.isEmpty else {
            throw GitHubError.missingCredential
        }

        var connected: [ConnectedAccount] = []
        for entry in detectedList {
            if let existing = connectedAccounts.first(where: {
                $0.provider == "github" && $0.accountName.caseInsensitiveCompare(entry.username) == .orderedSame
            }) {
                try keychain.saveToken(entry.token, reference: existing.credentialReference)
                connected.append(existing)
            } else {
                // Verify via GitHub API if online, or save using detected username if offline
                if let user = try? await github.verifyToken(entry.token) {
                    let accountId = UUID().uuidString
                    let credRef = "com.devdock.github.\(accountId)"
                    try keychain.saveToken(entry.token, reference: credRef)
                    let account = ConnectedAccount(
                        id: accountId,
                        provider: "github",
                        accountName: user.login,
                        externalAccountId: String(user.id),
                        avatarUrl: user.avatarUrl,
                        credentialReference: credRef
                    )
                    try database.saveConnectedAccount(account)
                    connected.append(account)
                } else {
                    let accountId = UUID().uuidString
                    let credRef = "com.devdock.github.\(accountId)"
                    try keychain.saveToken(entry.token, reference: credRef)
                    let account = ConnectedAccount(
                        id: accountId,
                        provider: "github",
                        accountName: entry.username,
                        credentialReference: credRef
                    )
                    try database.saveConnectedAccount(account)
                    connected.append(account)
                }
            }
        }

        connectedAccounts = try database.fetchConnectedAccounts()
        let names = connected.map { "@\($0.accountName)" }.joined(separator: ", ")
        lastBannerMessage = BannerMessage(
            title: "Synced \(connected.count) Local GitHub Account\(connected.count == 1 ? "" : "s")",
            detail: names,
            isError: false
        )
        return connected
    }

    public func detectAndConnectLocalGitHubRepo(for project: Project) async throws -> ProjectRepository? {
        guard let dir = project.directory, !dir.isEmpty else { return nil }
        let gitStatus = await LocalGitService.inspect(directory: dir)
        guard gitStatus.isGitRepository else { return nil }

        let remoteURL = gitStatus.remoteUrls["origin"] ?? gitStatus.remoteUrls.values.first
        guard let remoteURL,
              let parsed = LocalGitService.parseGitHubOwnerRepo(from: remoteURL) else {
            return nil
        }

        return try await connectRepository(
            projectId: project.id,
            accountId: connectedAccounts.first(where: { $0.provider == "github" })?.id,
            owner: parsed.owner,
            name: parsed.repo,
            url: "https://github.com/\(parsed.owner)/\(parsed.repo)",
            defaultBranch: gitStatus.currentBranch
        )
    }

    public func disconnectAccount(_ account: ConnectedAccount) throws {
        try? keychain.deleteToken(reference: account.credentialReference)
        try database.deleteConnectedAccount(id: account.id)
        try loadAll()
    }

    public func fetchAccessibleRepos(for account: ConnectedAccount) async throws -> [GitHubRepoDTO] {
        guard let token = try keychain.loadToken(reference: account.credentialReference) else {
            throw GitHubError.missingCredential
        }
        return try await github.fetchAccessibleRepositories(token: token)
    }

    public func connectRepository(
        projectId: String,
        accountId: String?,
        owner: String,
        name: String,
        url: String,
        externalId: String? = nil,
        defaultBranch: String? = nil
    ) async throws -> ProjectRepository {
        let existingForProject = repositories.filter { $0.projectId == projectId }
        let repo = ProjectRepository(
            projectId: projectId,
            connectedAccountId: accountId,
            provider: "github",
            externalRepositoryId: externalId,
            owner: owner,
            repositoryName: name,
            repositoryUrl: url,
            defaultBranch: defaultBranch,
            isPrimary: existingForProject.isEmpty
        )
        try database.saveProjectRepository(repo)
        if let project = projects.first(where: { $0.id == projectId }) {
            try logActivity(
                workspaceId: project.workspaceId,
                projectId: project.id,
                eventType: .repoConnected,
                title: "Connected \(repo.fullName)",
                detail: "Linked to \(project.name)",
                source: "github"
            )
        }
        repositories = try database.fetchProjectRepositories()
        await syncRepository(repo)
        return repo
    }

    public func setPrimaryRepository(_ repo: ProjectRepository) throws {
        let siblings = repositories.filter { $0.projectId == repo.projectId }
        for var item in siblings {
            item.isPrimary = (item.id == repo.id)
            item.updatedAt = Date()
            try database.saveProjectRepository(item)
        }
        repositories = try database.fetchProjectRepositories()
    }

    public func disconnectRepository(_ repo: ProjectRepository) throws {
        try database.deleteProjectRepository(id: repo.id)
        try loadAll()
    }

    public func syncRepository(_ repo: ProjectRepository) async {
        syncingRepositoryIds.insert(repo.id)
        syncErrors[repo.id] = nil
        defer { syncingRepositoryIds.remove(repo.id) }

        let token = await resolveGitHubToken(for: repo)

        do {
            let result = try await github.syncRepository(repository: repo, token: token)
            try database.saveRepositoryCache(result.cache)
            try database.replacePullRequests(for: repo.id, items: result.pullRequests)
            try database.replaceIssues(for: repo.id, items: result.issues)
            try database.replaceCommits(for: repo.id, items: result.commits)

            var updatedRepo = repo
            updatedRepo.lastSyncedAt = result.cache.lastSyncedAt
            if let branch = result.defaultBranch {
                updatedRepo.defaultBranch = branch
            }
            updatedRepo.updatedAt = Date()
            try database.saveProjectRepository(updatedRepo)

            if let project = projects.first(where: { $0.id == repo.projectId }) {
                try? logActivity(
                    workspaceId: project.workspaceId,
                    projectId: project.id,
                    eventType: .repoSynced,
                    title: "Synced \(repo.fullName)",
                    detail: "\(result.cache.openPullRequestsCount) open PRs, \(result.cache.openIssuesCount) open issues",
                    source: "github"
                )
            }

            try loadAll()
        } catch {
            // Preserve existing cached data when refresh fails (PRD 10.8)
            syncErrors[repo.id] = error.localizedDescription
        }
    }

    public func syncAllRepositories(for projectId: String) async {
        let projectRepos = repositories.filter { $0.projectId == projectId }
        for repo in projectRepos {
            await syncRepository(repo)
        }
    }

    private func resolveGitHubToken(for repo: ProjectRepository) async -> String? {
        let effectiveAccountId = repo.connectedAccountId
            ?? projects.first(where: { $0.id == repo.projectId }).flatMap { effectiveGitHubAccount(for: $0)?.id }

        var token: String?
        if let accountId = effectiveAccountId,
           let account = connectedAccounts.first(where: { $0.id == accountId }) {
            token = try? keychain.loadToken(reference: account.credentialReference)
        } else if let firstAccount = connectedAccounts.first(where: { $0.provider == "github" }) {
            token = try? keychain.loadToken(reference: firstAccount.credentialReference)
        }
        if token == nil {
            token = await Task.detached(priority: .utility) {
                LocalGitService.detectLocalGitHubToken()?.token
            }.value
        }
        return token
    }

    public func fetchWorkflowRuns(for project: Project) async {
        let projectRepos = repositories.filter { $0.projectId == project.id }
        guard !projectRepos.isEmpty else {
            workflowRunsByProjectId[project.id] = []
            workflowErrorsByProjectId[project.id] = nil
            return
        }

        loadingWorkflowProjectIds.insert(project.id)
        workflowErrorsByProjectId[project.id] = nil
        defer { loadingWorkflowProjectIds.remove(project.id) }

        var allRuns: [GitHubWorkflowRun] = []
        var firstError: String?

        for repo in projectRepos {
            let token = await resolveGitHubToken(for: repo)
            do {
                let runs = try await github.fetchWorkflowRuns(repository: repo, token: token, perPage: 8)
                allRuns.append(contentsOf: runs)
            } catch {
                if firstError == nil {
                    firstError = error.localizedDescription
                }
            }
        }

        allRuns.sort { $0.updatedAt > $1.updatedAt }
        if !allRuns.isEmpty {
            workflowRunsByProjectId[project.id] = allRuns
            workflowErrorsByProjectId[project.id] = firstError
        } else {
            workflowRunsByProjectId[project.id] = workflowRunsByProjectId[project.id] ?? []
            workflowErrorsByProjectId[project.id] = firstError
        }
    }

    // MARK: - Deployments

    public func saveDeployment(_ deployment: DeploymentEnvironment) throws {
        let isNew = !deployments.contains(where: { $0.id == deployment.id })
        var updated = deployment
        updated.updatedAt = Date()
        try database.saveDeployment(updated)
        if isNew, let project = projects.first(where: { $0.id == deployment.projectId }) {
            try logActivity(
                workspaceId: project.workspaceId,
                projectId: project.id,
                eventType: .deploymentAdded,
                title: "Added \(deployment.environmentType) environment",
                detail: "\(deployment.provider) — \(deployment.url)"
            )
        }
        deployments = try database.fetchDeployments()
    }

    public func deleteDeployment(_ deployment: DeploymentEnvironment) throws {
        try database.deleteDeployment(id: deployment.id)
        deployments = try database.fetchDeployments()
    }

    // MARK: - Project Links

    public func saveProjectLink(_ link: ProjectLink) throws {
        try database.saveProjectLink(link)
        projectLinks = try database.fetchProjectLinks()
    }

    public func deleteProjectLink(_ link: ProjectLink) throws {
        try database.deleteProjectLink(id: link.id)
        projectLinks = try database.fetchProjectLinks()
    }

    // MARK: - Activity

    public func logActivity(
        workspaceId: String?,
        projectId: String?,
        eventType: ActivityEventType,
        title: String,
        detail: String = "",
        source: String = "local"
    ) throws {
        let log = ActivityLog(
            workspaceId: workspaceId,
            projectId: projectId,
            eventType: eventType,
            title: title,
            detail: detail,
            source: source
        )
        try database.appendActivityLog(log)
        activityLogs = try database.fetchActivityLogs()
    }

    public func createBackup(to url: URL) throws {
        try database.createBackup(to: url)
        lastBannerMessage = BannerMessage(
            title: "Backup Created",
            detail: url.lastPathComponent,
            isError: false
        )
    }

    public func restoreBackup(from url: URL) throws {
        try database.restoreBackup(from: url)
        try loadAll()
        try deduplicateAccounts()
        lastBannerMessage = BannerMessage(
            title: "Backup Restored",
            detail: "Loaded data from \(url.lastPathComponent)",
            isError: false
        )
    }

    public func clearGitHubCache() throws {
        try database.clearGitHubCache()
        try loadAll()
        lastBannerMessage = BannerMessage(
            title: "GitHub Cache Cleared",
            detail: "Cached PRs, issues, and commits were removed.",
            isError: false
        )
    }

    public func resetAllData() throws {
        for acc in connectedAccounts {
            try? keychain.deleteToken(reference: acc.credentialReference)
        }
        try database.resetAllData()
        try loadAll()
        try seedDefaultsIfNeeded()
        lastBannerMessage = BannerMessage(
            title: "App Data Reset",
            detail: "Restored default workspaces and categories.",
            isError: false
        )
    }

    // MARK: - Queries & Deduplicated Stats (PRD 15.1)

    public var installedIDEs: [IDEConfiguration] {
        ideConfigurations.filter(\.isAvailableOnSystem)
    }

    public func projects(in workspaceId: String) -> [Project] {
        projects.filter { $0.workspaceId == workspaceId }
    }

    public func repositories(for projectId: String) -> [ProjectRepository] {
        repositories.filter { $0.projectId == projectId }
    }

    public func deployments(for projectId: String) -> [DeploymentEnvironment] {
        deployments.filter { $0.projectId == projectId }
    }

    public func links(for projectId: String) -> [ProjectLink] {
        projectLinks.filter { $0.projectId == projectId }
    }

    // MARK: - Project Notes

    public func notes(for projectId: String) -> [ProjectNote] {
        projectNotes.filter { $0.projectId == projectId }
    }

    @discardableResult
    public func createNote(
        projectId: String,
        title: String,
        content: String,
        colorHex: String = "#8B5CF6",
        isPinned: Bool = false,
        tags: [String] = []
    ) throws -> ProjectNote {
        let trimmedTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        let note = ProjectNote(
            projectId: projectId,
            title: trimmedTitle.isEmpty ? "Untitled Note" : trimmedTitle,
            content: content,
            colorHex: colorHex,
            isPinned: isPinned,
            tags: tags
        )
        try database.saveProjectNote(note)
        projectNotes = try database.fetchProjectNotes()
        return note
    }

    public func updateNote(_ note: ProjectNote) throws {
        var updated = note
        updated.updatedAt = Date()
        try database.saveProjectNote(updated)
        projectNotes = try database.fetchProjectNotes()
    }

    public func toggleNotePin(_ note: ProjectNote) throws {
        var updated = note
        updated.isPinned.toggle()
        updated.updatedAt = Date()
        try database.saveProjectNote(updated)
        projectNotes = try database.fetchProjectNotes()
    }

    public func deleteNote(_ note: ProjectNote) throws {
        try database.deleteProjectNote(id: note.id)
        projectNotes = try database.fetchProjectNotes()
    }

    // MARK: - Status Bar Widget Configuration

    public func saveWidgetConfig(_ config: WidgetConfiguration) throws {
        let data = try JSONEncoder().encode(config)
        if let json = String(data: data, encoding: .utf8) {
            try database.setSetting(json, forKey: "widget_configuration")
        }
        widgetConfig = config
    }

    public func selectedProjects(ids: [String]) -> [Project] {
        guard !ids.isEmpty else { return [] }
        let byId = Dictionary(uniqueKeysWithValues: projects.map { ($0.id, $0) })
        var seen = Set<String>()
        return ids.compactMap { id in
            guard seen.insert(id).inserted else { return nil }
            return byId[id]
        }
    }

    public func mostOpenedProjects(limit: Int = 5, workspaceId: String? = nil, excluding excludedIds: Set<String> = []) -> [Project] {
        let filtered = filteredActiveProjects(workspaceId: workspaceId)
            .filter { !excludedIds.contains($0.id) }
        return Array(
            filtered
                .sorted { lhs, rhs in
                    if lhs.openCount != rhs.openCount {
                        return lhs.openCount > rhs.openCount
                    }
                    let lhsDate = lhs.lastOpenedAt ?? .distantPast
                    let rhsDate = rhs.lastOpenedAt ?? .distantPast
                    if lhsDate != rhsDate {
                        return lhsDate > rhsDate
                    }
                    return lhs.updatedAt > rhs.updatedAt
                }
                .prefix(max(1, limit))
        )
    }

    public func recentProjects(limit: Int = 5, workspaceId: String? = nil, excluding excludedIds: Set<String> = []) -> [Project] {
        let filtered = filteredActiveProjects(workspaceId: workspaceId)
            .filter { !excludedIds.contains($0.id) }
        return Array(
            filtered
                .sorted { ($0.lastOpenedAt ?? $0.updatedAt) > ($1.lastOpenedAt ?? $1.updatedAt) }
                .prefix(max(1, limit))
        )
    }

    public func favoriteProjects(limit: Int = 5, workspaceId: String? = nil, excluding excludedIds: Set<String> = []) -> [Project] {
        let filtered = filteredActiveProjects(workspaceId: workspaceId)
            .filter { $0.isFavorite && !excludedIds.contains($0.id) }
        return Array(
            filtered
                .sorted { ($0.lastOpenedAt ?? $0.updatedAt) > ($1.lastOpenedAt ?? $1.updatedAt) }
                .prefix(max(1, limit))
        )
    }

    public func pinnedNotes(limit: Int = 6, workspaceId: String? = nil) -> [(note: ProjectNote, project: Project)] {
        let projectMap = Dictionary(uniqueKeysWithValues: filteredActiveProjects(workspaceId: workspaceId).map { ($0.id, $0) })
        let pinned = projectNotes.filter { $0.isPinned && projectMap[$0.projectId] != nil }
        let source = pinned.isEmpty
            ? projectNotes.filter { projectMap[$0.projectId] != nil }
            : pinned
        return Array(
            source.compactMap { note in
                projectMap[note.projectId].map { (note, $0) }
            }
            .prefix(max(1, limit))
        )
    }

    private func filteredActiveProjects(workspaceId: String?) -> [Project] {
        let archivedStatusIds = Set(statuses.filter(\.isArchived).map(\.id))
        let archivedWorkspaceIds = Set(workspaces.filter(\.isArchived).map(\.id))
        return projects.filter { project in
            if let workspaceId, project.workspaceId != workspaceId {
                return false
            }
            if archivedWorkspaceIds.contains(project.workspaceId) {
                return false
            }
            if project.status.isArchived || archivedStatusIds.contains(project.status.id) {
                return false
            }
            return true
        }
    }

    public func deduplicatedRepoStats(for workspaceId: String?) -> (repoCount: Int, openPRs: Int, openIssues: Int) {
        let targetProjects: [Project]
        if let workspaceId {
            targetProjects = projects.filter { $0.workspaceId == workspaceId }
        } else {
            let visibleWorkspaceIds = Set(workspaces.filter { !$0.isArchived && $0.showOnGlobalDashboard }.map(\.id))
            targetProjects = projects.filter { visibleWorkspaceIds.contains($0.workspaceId) }
        }
        let projectIds = Set(targetProjects.map(\.id))
        let targetRepos = repositories.filter { projectIds.contains($0.projectId) }

        // Deduplicate by owner/repositoryName per PRD 15.1
        var seenFullNames = Set<String>()
        var openPRs = 0
        var openIssues = 0

        for repo in targetRepos {
            let key = repo.fullName.lowercased()
            guard !seenFullNames.contains(key) else { continue }
            seenFullNames.insert(key)
            if let cache = repositoryCaches[repo.id] {
                openPRs += cache.openPullRequestsCount
                openIssues += cache.openIssuesCount
            }
        }
        return (seenFullNames.count, openPRs, openIssues)
    }

    // MARK: - In-App Updates

    public var currentAppVersion: String {
        AppUpdateService.currentAppVersion()
    }

    public func setAutoCheckUpdates(_ enabled: Bool) {
        autoCheckUpdates = enabled
        try? database.setSetting(enabled ? "true" : "false", forKey: "auto_check_updates")
    }

    public func skipAvailableUpdate() {
        guard let release = availableUpdate else { return }
        skippedUpdateVersion = release.version
        try? database.setSetting(release.version, forKey: "skipped_update_version")
        availableUpdate = nil
        updateStatus = .upToDate(currentVersion: currentAppVersion, checkedAt: lastUpdateCheckAt ?? Date())
        showUpdateSheet = false
    }

    public func checkForUpdatesOnLaunchIfNeeded() async {
        guard autoCheckUpdates else { return }
        if let last = lastUpdateCheckAt, Date().timeIntervalSince(last) < 6 * 60 * 60 {
            return
        }
        await checkForUpdates(userInitiated: false)
    }

    public func checkForUpdates(userInitiated: Bool) async {
        switch updateStatus {
        case .checking, .downloading, .verifying, .installing, .relaunching:
            if userInitiated {
                showUpdateSheet = true
            }
            return
        default:
            break
        }

        updateStatus = .checking
        do {
            let result = try await AppUpdateService.checkForUpdates(currentVersion: currentAppVersion)
            let now = Date()
            lastUpdateCheckAt = now
            try? database.setSetting(String(now.timeIntervalSince1970), forKey: "last_update_check_at")

            if result.hasUpdate, let release = result.release {
                if !userInitiated && skippedUpdateVersion == release.version {
                    availableUpdate = nil
                    updateStatus = .upToDate(currentVersion: currentAppVersion, checkedAt: now)
                    return
                }
                availableUpdate = release
                updateStatus = .available(release)
                if userInitiated {
                    showUpdateSheet = true
                } else {
                    lastBannerMessage = BannerMessage(
                        title: "DevDock v\(release.version) Available",
                        detail: "Open Settings or About to install the update.",
                        isError: false
                    )
                }
            } else {
                availableUpdate = nil
                updateStatus = .upToDate(currentVersion: currentAppVersion, checkedAt: now)
                if userInitiated {
                    lastBannerMessage = BannerMessage(
                        title: "DevDock is Up to Date",
                        detail: "You are running the latest version (v\(currentAppVersion)).",
                        isError: false
                    )
                }
            }
        } catch {
            if userInitiated {
                updateStatus = .error(error.localizedDescription)
                lastBannerMessage = BannerMessage(
                    title: "Update Check Failed",
                    detail: error.localizedDescription,
                    isError: true
                )
            } else {
                updateStatus = .idle
            }
        }
    }

    public func downloadAndInstallAvailableUpdate() async {
        guard let release = availableUpdate else { return }
        do {
            let outcome = try await AppUpdateService.downloadAndInstall(release: release) { [weak self] stage in
                Task { @MainActor [weak self] in
                    self?.updateStatus = stage
                }
            }
            switch outcome {
            case .relaunching:
                showUpdateSheet = false
                try? await Task.sleep(for: .milliseconds(350))
                for window in NSApp.windows {
                    if let sheet = window.attachedSheet {
                        window.endSheet(sheet)
                    }
                }
                NSApp.terminate(nil)
                try? await Task.sleep(for: .milliseconds(600))
                Darwin.exit(0)
            case .openedExternalInstaller(let fileURL):
                lastBannerMessage = BannerMessage(
                    title: "Installer Opened",
                    detail: "Opened \(fileURL.lastPathComponent) to complete the update.",
                    isError: false
                )
            }
        } catch {
            updateStatus = .error(error.localizedDescription)
            lastBannerMessage = BannerMessage(
                title: "Update Failed",
                detail: error.localizedDescription,
                isError: true
            )
        }
    }
}

private enum SharedDefaultsLoader {
    private struct Payload: Decodable {
        struct Defaults: Decodable {
            struct Profile: Decodable {
                let name: String
                let description: String
                let icon: String
                let colorHex: String
            }
            struct Category: Decodable {
                let name: String
                let icon: String
            }
            let profiles: [Profile]
            let categories: [Category]
        }
        let defaults: Defaults
    }

    private static func loadPayload() -> Payload? {
        var candidates: [URL?] = [
            Bundle.main.url(forResource: "app-copy", withExtension: "json")
        ]
        #if DEBUG
        candidates.append(
            URL(fileURLWithPath: #filePath)
                .deletingLastPathComponent()
                .deletingLastPathComponent()
                .deletingLastPathComponent()
                .deletingLastPathComponent()
                .appendingPathComponent("Resources/app-copy.json")
        )
        #endif
        for case let url? in candidates {
            if let data = try? Data(contentsOf: url),
               let decoded = try? JSONDecoder().decode(Payload.self, from: data) {
                return decoded
            }
        }
        return nil
    }

    static func profiles() -> [(String, String, String, String)] {
        if let list = loadPayload()?.defaults.profiles, !list.isEmpty {
            return list.map { ($0.name, $0.description, $0.icon, $0.colorHex) }
        }
        return [
            ("Personal", "Side projects, experiments, and personal tools", "person.fill", "#3B82F6"),
            ("Office", "Work repositories, services, and team apps", "building.2.fill", "#8B5CF6"),
            ("Freelance", "Client deliverables and consulting projects", "briefcase.fill", "#10B981"),
            ("Learning", "Courses, DSA practice, and prototypes", "graduationcap.fill", "#F59E0B")
        ]
    }

    static func categories() -> [(String, String)] {
        if let list = loadPayload()?.defaults.categories, !list.isEmpty {
            return list.map { ($0.name, $0.icon) }
        }
        return [
            ("Web Development", "globe"),
            ("Mobile Application", "iphone"),
            ("Backend / API", "server.rack"),
            ("Full Stack", "square.stack.3d.up.fill"),
            ("AI / Machine Learning", "brain.head.profile"),
            ("DSA / Learning", "function"),
            ("Automation", "gearshape.2.fill"),
            ("Other", "tag.fill")
        ]
    }
}
