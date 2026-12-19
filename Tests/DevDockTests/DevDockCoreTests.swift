import Foundation
import Testing
@testable import DevDockCore

final class InMemoryCredentialStore: CredentialStore, @unchecked Sendable {
    private var storage: [String: String] = [:]
    private let lock = NSLock()

    func saveToken(_ token: String, reference: String) throws {
        lock.lock()
        defer { lock.unlock() }
        storage[reference] = token
    }

    func loadToken(reference: String) throws -> String? {
        lock.lock()
        defer { lock.unlock() }
        return storage[reference]
    }

    func deleteToken(reference: String) throws {
        lock.lock()
        defer { lock.unlock() }
        storage.removeValue(forKey: reference)
    }
}

@Suite("DevDockCore Tests")
struct DevDockCoreTests {
    private func makeTempDB() throws -> DatabaseManager {
        let tempDir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)
        let dbPath = tempDir.appendingPathComponent("test.sqlite").path
        return try DatabaseManager(databasePath: dbPath)
    }

    @Test("Default seeding creates workspaces, categories, and IDEs")
    @MainActor
    func testDefaultSeeding() throws {
        let db = try makeTempDB()
        let store = try DevDockStore(database: db, keychain: InMemoryCredentialStore())

        #expect(store.workspaces.count == 4)
        #expect(store.workspaces.map(\.name).contains("Personal"))
        #expect(store.workspaces.map(\.name).contains("Office"))
        #expect(store.categories.count >= 8)
        #expect(store.ideConfigurations.count >= 7)
    }

    @Test("Create idea project without directory or repository and delete safely")
    @MainActor
    func testProjectCRUDAndSafeDelete() throws {
        let db = try makeTempDB()
        let store = try DevDockStore(database: db, keychain: InMemoryCredentialStore())
        let ws = try #require(store.workspaces.first)

        let tempProjectFolder = FileManager.default.temporaryDirectory.appendingPathComponent("keep-me-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: tempProjectFolder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tempProjectFolder) }

        let idea = try store.createProject(
            workspaceId: ws.id,
            name: "AI CLI Tool",
            description: "Idea before directory",
            status: .idea
        )
        #expect(idea.directory == nil)
        #expect(idea.status == .idea)

        var withDir = idea
        withDir.directory = tempProjectFolder.path
        try store.updateProject(withDir)
        #expect(store.projects.first(where: { $0.id == idea.id })?.isDirectoryValid == true)

        try store.deleteProject(withDir)
        #expect(store.projects.contains(where: { $0.id == idea.id }) == false)
        // Local folder must NEVER be deleted
        #expect(FileManager.default.fileExists(atPath: tempProjectFolder.path) == true)
    }

    @Test("Deduplicated repository stats do not double-count shared repos")
    @MainActor
    func testDeduplicatedRepoStats() throws {
        let db = try makeTempDB()
        let store = try DevDockStore(database: db, keychain: InMemoryCredentialStore())
        let ws = try #require(store.workspaces.first)

        let p1 = try store.createProject(workspaceId: ws.id, name: "Web App")
        let p2 = try store.createProject(workspaceId: ws.id, name: "Admin Portal")

        let repo1 = ProjectRepository(
            projectId: p1.id,
            owner: "acme",
            repositoryName: "monorepo",
            repositoryUrl: "https://github.com/acme/monorepo",
            isPrimary: true
        )
        let repo2 = ProjectRepository(
            projectId: p2.id,
            owner: "acme",
            repositoryName: "monorepo",
            repositoryUrl: "https://github.com/acme/monorepo",
            isPrimary: true
        )

        try db.saveProjectRepository(repo1)
        try db.saveProjectRepository(repo2)
        try db.saveRepositoryCache(RepositoryCache(repositoryId: repo1.id, openIssuesCount: 5, openPullRequestsCount: 2))
        try db.saveRepositoryCache(RepositoryCache(repositoryId: repo2.id, openIssuesCount: 5, openPullRequestsCount: 2))
        try store.loadAll()

        let stats = store.deduplicatedRepoStats(for: ws.id)
        #expect(stats.repoCount == 1)
        #expect(stats.openPRs == 2)
        #expect(stats.openIssues == 5)
    }

    @Test("LocalGitService handles non-git directory gracefully")
    func testLocalGitNonRepo() {
        let tempDir = FileManager.default.temporaryDirectory.appendingPathComponent("non-git-\(UUID().uuidString)", isDirectory: true)
        try? FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tempDir) }

        let status = LocalGitService.inspectSync(directory: tempDir.path)
        #expect(status.isGitRepository == false)
    }

    @Test("IDE launch validates missing directory")
    @MainActor
    func testIDELaunchValidation() throws {
        let project = Project(workspaceId: "ws-1", name: "No Dir")
        do {
            try IDEService.launchProject(project, ide: nil)
            Issue.record("Expected IDELaunchError.missingDirectory")
        } catch IDELaunchError.missingDirectory {
            // expected
        }
    }

    @Test("installedIDEs excludes non-existent custom IDE paths")
    @MainActor
    func testInstalledIDEsFiltering() throws {
        let db = try makeTempDB()
        let store = try DevDockStore(database: db, keychain: InMemoryCredentialStore())

        let missingIDE = IDEConfiguration(
            name: "NonExistentEditor",
            applicationPath: "/Applications/NonExistentEditor-\(UUID().uuidString).app",
            cliCommand: "nonexistent-cli-\(UUID().uuidString)",
            bundleIdentifier: "com.example.nonexistent.\(UUID().uuidString)",
            isBuiltIn: false
        )
        try store.saveIDE(missingIDE)

        #expect(store.ideConfigurations.contains(where: { $0.id == missingIDE.id }))
        #expect(store.installedIDEs.contains(where: { $0.id == missingIDE.id }) == false)
    }

    @Test("Moving a project directly between workspaces updates workspaceId")
    @MainActor
    func testMoveProjectToWorkspace() throws {
        let db = try makeTempDB()
        let store = try DevDockStore(database: db, keychain: InMemoryCredentialStore())
        let sourceWs = store.workspaces[0]
        let targetWs = store.workspaces[1]

        let project = try store.createProject(workspaceId: sourceWs.id, name: "Movable App")
        #expect(project.workspaceId == sourceWs.id)

        try store.moveProject(project, toWorkspaceId: targetWs.id)
        let moved = try #require(store.projects.first(where: { $0.id == project.id }))
        #expect(moved.workspaceId == targetWs.id)
    }

    @Test("ProjectSuggestionService suggests title, description, and tags from directory")
    func testProjectSuggestionService() async throws {
        let tempDir = FileManager.default.temporaryDirectory.appendingPathComponent("my-swift-cli-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tempDir) }

        try "// swift-tools-version: 6.0\n".write(to: tempDir.appendingPathComponent("Package.swift"), atomically: true, encoding: .utf8)
        try "# My Swift CLI\n\nA fast command-line tool for managing developer workflows.\n".write(to: tempDir.appendingPathComponent("README.md"), atomically: true, encoding: .utf8)

        let suggestion = await ProjectSuggestionService.suggest(
            directory: tempDir.path,
            existingTitle: "",
            existingNotes: "",
            availableCategories: ["Mobile Application", "Web Development", "Other"]
        )

        #expect(!suggestion.title.isEmpty)
        #expect(!suggestion.description.isEmpty)
        #expect(!suggestion.tags.isEmpty)
        #expect(suggestion.categoryName != nil)
    }

    @Test("parseGitHubOwnerRepo handles HTTPS and SSH remotes")
    func testParseGitHubRemote() {
        let https = LocalGitService.parseGitHubOwnerRepo(from: "https://github.com/apple/swift.git")
        #expect(https?.owner == "apple")
        #expect(https?.repo == "swift")

        let ssh = LocalGitService.parseGitHubOwnerRepo(from: "git@github.com:google/devdock.git")
        #expect(ssh?.owner == "google")
        #expect(ssh?.repo == "devdock")
    }

    @Test("Effective GitHub account inherits from workspace and allows project override")
    @MainActor
    func testEffectiveGitHubAccountResolution() throws {
        let db = try makeTempDB()
        let store = try DevDockStore(database: db, keychain: InMemoryCredentialStore())

        let accWork = ConnectedAccount(accountName: "fountane-sunny", credentialReference: "ref-work")
        let accPersonal = ConnectedAccount(accountName: "sahsisunny", credentialReference: "ref-personal")
        try db.saveConnectedAccount(accWork)
        try db.saveConnectedAccount(accPersonal)

        var ws = store.workspaces[0]
        ws.defaultGitHubAccountId = accWork.id
        try store.updateWorkspace(ws)
        try store.loadAll()

        var project = try store.createProject(workspaceId: ws.id, name: "Client Portal")
        #expect(store.effectiveGitHubAccount(for: project)?.accountName == "fountane-sunny")

        project.gitHubAccountId = accPersonal.id
        try store.updateProject(project)
        #expect(store.effectiveGitHubAccount(for: project)?.accountName == "sahsisunny")
    }

    @Test("deduplicateAccounts removes duplicate GitHub accounts and preserves references")
    @MainActor
    func testDeduplicateAccounts() throws {
        let db = try makeTempDB()
        let keychain = InMemoryCredentialStore()
        let acc1 = ConnectedAccount(accountName: "fountane-sunny", credentialReference: "ref-1")
        let acc2 = ConnectedAccount(accountName: "fountane-sunny", credentialReference: "ref-2")
        let acc3 = ConnectedAccount(accountName: "sahsisunny", credentialReference: "ref-3")
        try db.saveConnectedAccount(acc1)
        try db.saveConnectedAccount(acc2)
        try db.saveConnectedAccount(acc3)
        try keychain.saveToken("tok1", reference: "ref-1")
        try keychain.saveToken("tok2", reference: "ref-2")

        let store = try DevDockStore(database: db, keychain: keychain)
        #expect(store.connectedAccounts.count == 2)
        #expect(try keychain.loadToken(reference: "ref-2") == nil)
    }

    @Test("createBackup and restoreBackup round-trip database state")
    @MainActor
    func testBackupAndRestore() throws {
        let db = try makeTempDB()
        let store = try DevDockStore(database: db, keychain: InMemoryCredentialStore())
        let ws = store.workspaces[0]
        _ = try store.createProject(workspaceId: ws.id, name: "Backed Up Project")

        let backupURL = FileManager.default.temporaryDirectory.appendingPathComponent("devdock-test-backup-\(UUID().uuidString).sqlite")
        defer { try? FileManager.default.removeItem(at: backupURL) }

        try store.createBackup(to: backupURL)
        try store.resetAllData()
        #expect(store.projects.isEmpty)

        try store.restoreBackup(from: backupURL)
        #expect(store.projects.contains(where: { $0.name == "Backed Up Project" }))
    }

    @Test("Categories and Statuses support add, edit, and delete")
    @MainActor
    func testCategoryAndStatusCRUD() throws {
        let db = try makeTempDB()
        let store = try DevDockStore(database: db, keychain: InMemoryCredentialStore())

        try store.createCategory(name: "Game Dev", icon: "gamecontroller.fill")
        var createdCat = try #require(store.categories.first(where: { $0.name == "Game Dev" }))
        createdCat.name = "3D Graphics"
        try store.saveCategory(createdCat)
        #expect(store.categories.contains(where: { $0.name == "3D Graphics" }))
        try store.deleteCategory(createdCat)
        #expect(store.categories.contains(where: { $0.id == createdCat.id }) == false)

        var customStatus = ProjectStatus(name: "In Review", systemImage: "eye.fill", colorHex: "#EC4899")
        try store.saveStatus(customStatus)
        #expect(store.statuses.contains(where: { $0.name == "In Review" }))
        customStatus.name = "QA Review"
        try store.saveStatus(customStatus)
        #expect(store.statuses.contains(where: { $0.name == "QA Review" }))
        try store.deleteStatus(customStatus)
        #expect(store.statuses.contains(where: { $0.id == customStatus.id }) == false)
    }

    @Test("ProjectResourceService infers link types and detects deployment configs")
    func testSmartDeploymentAndLinkDetection() throws {
        #expect(ProjectResourceService.inferLinkType(from: "https://www.figma.com/file/abc") == .figma)
        #expect(ProjectResourceService.inferLinkType(from: "https://supabase.com/dashboard/project/xyz") == .database)
        #expect(ProjectResourceService.inferLinkType(from: "https://linear.app/team/issue/1") == .projectBoard)

        let tempDir = FileManager.default.temporaryDirectory.appendingPathComponent("web-proj-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tempDir) }
        try "{}".write(to: tempDir.appendingPathComponent("vercel.json"), atomically: true, encoding: .utf8)

        let project = Project(workspaceId: "ws", name: "My Web App", directory: tempDir.path)
        let deps = ProjectResourceService.suggestDeployments(for: project, category: nil, existingDeployments: [])
        #expect(deps.contains(where: { $0.provider == "Vercel" }))

        let webCat = ProjectCategory(name: "Web Development")
        let links = ProjectResourceService.suggestResourceLinks(for: project, category: webCat, repos: [], existingLinks: [])
        #expect(links.contains(where: { $0.type == .figma }))
    }

    @Test("moveProjectDirectory organizes local folder into unified root directory")
    @MainActor
    func testOrganizeProjectFolderIntoRoot() throws {
        let db = try makeTempDB()
        let store = try DevDockStore(database: db, keychain: InMemoryCredentialStore())
        let ws = store.workspaces[0]

        let tempBase = FileManager.default.temporaryDirectory.appendingPathComponent("devdock-org-\(UUID().uuidString)", isDirectory: true)
        let scatteredDir = tempBase.appendingPathComponent("scattered/my-app", isDirectory: true)
        let rootDir = tempBase.appendingPathComponent("UnifiedRoot", isDirectory: true)
        try FileManager.default.createDirectory(at: scatteredDir, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: rootDir, withIntermediateDirectories: true)
        try "hello".write(to: scatteredDir.appendingPathComponent("README.md"), atomically: true, encoding: .utf8)
        defer { try? FileManager.default.removeItem(at: tempBase) }

        try store.setProjectsRootDirectory(rootDir.path)
        try store.setOrganizeByWorkspace(true)

        let project = try store.createProject(workspaceId: ws.id, name: "My App", directory: scatteredDir.path)
        #expect(store.isProjectOutsideRoot(project) == true)

        let result = store.organizeAllProjectDirectories()
        #expect(result.moved == 1)
        #expect(result.skipped == 0)

        let expectedPath = rootDir.appendingPathComponent(ws.name).appendingPathComponent("my-app").path
        let updated = try #require(store.projects.first(where: { $0.id == project.id }))
        #expect(updated.directory == expectedPath)
        #expect(FileManager.default.fileExists(atPath: expectedPath + "/README.md"))
        #expect(store.isProjectOutsideRoot(updated) == false)
    }

    @Test("detectProjectIcon finds app icon inside project directory")
    func testDetectProjectIcon() throws {
        let tempDir = FileManager.default.temporaryDirectory.appendingPathComponent("icon-proj-\(UUID().uuidString)", isDirectory: true)
        let assetsDir = tempDir.appendingPathComponent("assets/images", isDirectory: true)
        try FileManager.default.createDirectory(at: assetsDir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tempDir) }

        let iconFile = assetsDir.appendingPathComponent("icon.png")
        try Data([0x89, 0x50, 0x4E, 0x47]).write(to: iconFile)

        let detected = ProjectResourceService.detectProjectIcon(in: tempDir.path)
        #expect(detected == iconFile.path)
    }

    @Test("Projects persist independent visibleTabs configurations")
    @MainActor
    func testPerProjectVisibleTabsPersistence() throws {
        let db = try makeTempDB()
        let store = try DevDockStore(database: db, keychain: InMemoryCredentialStore())
        let ws = store.workspaces[0]

        var p1 = try store.createProject(workspaceId: ws.id, name: "Idea Only")
        let p2 = try store.createProject(workspaceId: ws.id, name: "Full Repo")

        p1.visibleTabs = ["Overview", "Links & Resources", "Settings"]
        try store.updateProject(p1)

        try store.loadAll()
        let loadedP1 = try #require(store.projects.first(where: { $0.id == p1.id }))
        let loadedP2 = try #require(store.projects.first(where: { $0.id == p2.id }))
        #expect(loadedP1.visibleTabs == ["Overview", "Links & Resources", "Settings"])
        #expect(loadedP2.visibleTabs == nil)
    }

    @Test("organizeProjects(in:) moves projects into workspace-specific defaultDirectory")
    @MainActor
    func testPerWorkspaceFolderOrganization() throws {
        let db = try makeTempDB()
        let store = try DevDockStore(database: db, keychain: InMemoryCredentialStore())
        var personalWs = store.workspaces[0]

        let tempBase = FileManager.default.temporaryDirectory.appendingPathComponent("ws-org-\(UUID().uuidString)", isDirectory: true)
        let scattered = tempBase.appendingPathComponent("old-place/paisio", isDirectory: true)
        let personalRoot = tempBase.appendingPathComponent("PersonalProjects", isDirectory: true)
        try FileManager.default.createDirectory(at: scattered, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: personalRoot, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tempBase) }

        personalWs.defaultDirectory = personalRoot.path
        try store.updateWorkspace(personalWs)

        let p = try store.createProject(workspaceId: personalWs.id, name: "Paisio", directory: scattered.path)
        #expect(store.projectsOutsideFolder(in: personalWs.id).count == 1)

        let res = store.organizeProjects(in: personalWs.id)
        #expect(res.moved == 1)
        let updated = try #require(store.projects.first(where: { $0.id == p.id }))
        #expect(updated.directory == personalRoot.appendingPathComponent("paisio").path)
    }

    @Test("createProjectShortcut creates a launchable .app bundle")
    @MainActor
    func testCreateProjectShortcut() throws {
        let tempBase = FileManager.default.temporaryDirectory.appendingPathComponent("shortcut-test-\(UUID().uuidString)", isDirectory: true)
        let projectDir = tempBase.appendingPathComponent("my-project", isDirectory: true)
        try FileManager.default.createDirectory(at: projectDir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tempBase) }

        let ide = IDEConfiguration(
            name: "TextEdit",
            applicationPath: "/System/Applications/TextEdit.app",
            isBuiltIn: true
        )
        let project = Project(workspaceId: "ws", name: "My Shortcut App", directory: projectDir.path, ideId: ide.id)
        let destURL = tempBase.appendingPathComponent("My Shortcut App.app")

        let created = try IDEService.createProjectShortcut(
            project: project,
            ide: ide,
            gitHubAccount: nil,
            destinationURL: destURL
        )
        #expect(FileManager.default.fileExists(atPath: created.path))
        #expect(FileManager.default.fileExists(atPath: created.appendingPathComponent("Contents/MacOS/applet").path))
    }

    @Test("IDEWorkspaceService parses, imports, and writes .code-workspace files")
    @MainActor
    func testCodeWorkspaceImportAndExport() throws {
        let tempBase = FileManager.default.temporaryDirectory.appendingPathComponent("codews-test-\(UUID().uuidString)", isDirectory: true)
        let folderA = tempBase.appendingPathComponent("frontend", isDirectory: true)
        let folderB = tempBase.appendingPathComponent("backend", isDirectory: true)
        try FileManager.default.createDirectory(at: folderA, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: folderB, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tempBase) }

        let wsFile = tempBase.appendingPathComponent("FullStack.code-workspace")
        let content = """
        {
          // Multi-root workspace
          "folders": [
            { "name": "Web Frontend", "path": "./frontend" },
            { "path": "\(folderB.path)" },
          ]
        }
        """
        try content.write(to: wsFile, atomically: true, encoding: .utf8)

        let parsed = try IDEWorkspaceService.parseCodeWorkspace(at: wsFile)
        #expect(parsed.name == "FullStack")
        #expect(parsed.folders.count == 2)
        #expect(parsed.folders[0].name == "Web Frontend")
        #expect(parsed.folders[0].exists == true)

        let db = try makeTempDB()
        let store = try DevDockStore(database: db, keychain: InMemoryCredentialStore())
        let imported = try store.importCodeWorkspace(parsed: parsed, workspaceName: "FullStack", ideId: nil)
        #expect(imported.projectCount == 2)
        #expect(store.workspaceFolderCount(for: imported.workspace.id) == 2)

        let exportedFile = tempBase.appendingPathComponent("Exported.code-workspace")
        let written = try IDEWorkspaceService.writeCodeWorkspaceFile(
            workspace: imported.workspace,
            projects: store.projects(in: imported.workspace.id),
            to: exportedFile
        )
        let reParsed = try IDEWorkspaceService.parseCodeWorkspace(at: written)
        #expect(reParsed.folders.count == 2)
    }

    @Test("Add .code-workspace to an existing Profile without creating a new Profile")
    @MainActor
    func testAddCodeWorkspaceToProfile() throws {
        let db = try makeTempDB()
        let store = try DevDockStore(database: db, keychain: InMemoryCredentialStore())
        let tempBase = FileManager.default.temporaryDirectory
            .appendingPathComponent("DevDockProfileWorkspaceTest-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: tempBase, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tempBase) }

        let folderA = tempBase.appendingPathComponent("alpha", isDirectory: true)
        let folderB = tempBase.appendingPathComponent("beta", isDirectory: true)
        try FileManager.default.createDirectory(at: folderA, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: folderB, withIntermediateDirectories: true)

        let wsFile = tempBase.appendingPathComponent("Stack.code-workspace")
        let json = """
        {
          "folders": [
            { "path": "alpha" },
            { "path": "beta" }
          ]
        }
        """
        try json.write(to: wsFile, atomically: true, encoding: .utf8)

        let parsed = try IDEWorkspaceService.parseCodeWorkspace(at: wsFile)
        let initialProfilesCount = store.workspaces.count
        let personalId = try #require(store.workspaces.first?.id)
        let firstIDEId = store.ideConfigurations.first?.id

        let result = try store.addCodeWorkspaceToProfile(
            parsed: parsed,
            profileId: personalId,
            name: "Stack",
            ideId: firstIDEId,
            alsoImportFoldersAsProjects: true
        )

        #expect(store.workspaces.count == initialProfilesCount)
        #expect(result.record.profileId == personalId)
        #expect(result.record.name == "Stack")
        #expect(result.record.ideId == firstIDEId)
        #expect(result.importedProjects == 2)
        #expect(store.ideWorkspaces(in: personalId).contains(where: { $0.id == result.record.id }))
        #expect(store.workspaceFolderCount(for: personalId) == 2)
        #expect(try IDEWorkspaceService.parseCodeWorkspace(at: URL(fileURLWithPath: result.record.filePath)).folders.count == 2)

        var updatedRecord = result.record
        updatedRecord.name = "Stack Renamed"
        updatedRecord.icon = "server.rack"
        updatedRecord.categoryId = store.categories.first?.id
        try store.updateIDEWorkspaceRecord(updatedRecord)

        let fetched = try #require(store.ideWorkspaces(in: personalId).first(where: { $0.id == updatedRecord.id }))
        #expect(fetched.name == "Stack Renamed")
        #expect(fetched.icon == "server.rack")
        #expect(fetched.categoryId == store.categories.first?.id)

        try store.deleteIDEWorkspaceRecord(updatedRecord)
        #expect(!store.ideWorkspaces(in: personalId).contains(where: { $0.id == result.record.id }))
    }

    @Test("Multiple project notes CRUD, pinning, and cascade delete")
    @MainActor
    func testMultipleProjectNotes() throws {
        let db = try makeTempDB()
        let store = try DevDockStore(database: db, keychain: InMemoryCredentialStore())
        let ws = try #require(store.workspaces.first)

        let project = try store.createProject(
            workspaceId: ws.id,
            name: "Notes App",
            notes: "Initial legacy note"
        )
        #expect(store.notes(for: project.id).count == 1)
        #expect(store.notes(for: project.id).first?.content == "Initial legacy note")

        let second = try store.createNote(
            projectId: project.id,
            title: "Architecture",
            content: "- [ ] Add widgets\n- [x] Setup SQLite",
            colorHex: "#3B82F6",
            isPinned: false,
            tags: ["todo", "swift"]
        )
        #expect(store.notes(for: project.id).count == 2)

        try store.toggleNotePin(second)
        #expect(store.notes(for: project.id).first(where: { $0.id == second.id })?.isPinned == true)

        var edited = second
        edited.title = "Updated Architecture"
        try store.updateNote(edited)
        #expect(store.notes(for: project.id).first(where: { $0.id == second.id })?.title == "Updated Architecture")

        try store.deleteNote(second)
        #expect(store.notes(for: project.id).count == 1)

        try store.deleteProject(project)
        #expect(store.notes(for: project.id).isEmpty)
    }

    @Test("Most opened projects ranking and widget configuration persistence")
    @MainActor
    func testMostOpenedAndWidgetConfig() throws {
        let db = try makeTempDB()
        let store = try DevDockStore(database: db, keychain: InMemoryCredentialStore())
        let ws = try #require(store.workspaces.first)

        var p1 = try store.createProject(workspaceId: ws.id, name: "Low Opens")
        p1.openCount = 2
        try store.updateProject(p1)

        var p2 = try store.createProject(workspaceId: ws.id, name: "High Opens")
        p2.openCount = 15
        try store.updateProject(p2)

        let top = store.mostOpenedProjects(limit: 2)
        #expect(top.first?.id == p2.id)
        #expect(top.first?.openCount == 15)

        var cfg = store.widgetConfig
        cfg.maxProjectsInStatusBar = 8
        cfg.statusBarSections = [.mostOpened, .recent]
        cfg.statusBarWorkspaceFilterId = ws.id
        cfg.statusBarShowOpenCounts = false
        cfg.statusBarSelectedProjectIds = [p1.id]
        try store.saveWidgetConfig(cfg)

        let reloaded = try DevDockStore(database: db, keychain: InMemoryCredentialStore())
        #expect(reloaded.widgetConfig.maxProjectsInStatusBar == 8)
        #expect(reloaded.widgetConfig.statusBarSections == [.mostOpened, .recent])
        #expect(reloaded.widgetConfig.statusBarWorkspaceFilterId == ws.id)
        #expect(reloaded.widgetConfig.statusBarShowOpenCounts == false)
        #expect(reloaded.widgetConfig.statusBarSelectedProjectIds == [p1.id])

        // Legacy JSON migration compatibility
        let legacyJSON = """
        {
          "showStatusBarWidget": true,
          "maxProjectsInStatusBar": 3,
          "workspaceFilterId": "\(ws.id)",
          "showOpenCounts": false
        }
        """
        let decodedLegacy = try JSONDecoder().decode(WidgetConfiguration.self, from: Data(legacyJSON.utf8))
        #expect(decodedLegacy.statusBarWorkspaceFilterId == ws.id)
        #expect(decodedLegacy.statusBarShowOpenCounts == false)

        // Repository & Landing Page URL resolution
        var p3 = try store.createProject(workspaceId: ws.id, name: "Landing Test", landingPageUrl: "example.com")
        #expect(store.resolvedLandingPageURL(for: p3)?.absoluteString == "https://example.com")

        p3.landingPageUrl = nil
        try store.updateProject(p3)
        let storeLink = DeploymentEnvironment(projectId: p3.id, name: "Play Store", environmentType: "Production", provider: "Google Play Store", url: "https://play.google.com/store/apps/details?id=com.test")
        let webDeploy = DeploymentEnvironment(projectId: p3.id, name: "Website", environmentType: "Production", provider: "Deployed URL", url: "https://web.example.com")
        try store.saveDeployment(storeLink)
        try store.saveDeployment(webDeploy)
        #expect(store.resolvedLandingPageURL(for: p3)?.absoluteString == "https://web.example.com")

        let repo = ProjectRepository(
            projectId: p3.id,
            owner: "sahsisunny",
            repositoryName: "devdock",
            repositoryUrl: "https://github.com/sahsisunny/devdock",
            isPrimary: true
        )
        try db.saveProjectRepository(repo)
        try store.loadAll()
        #expect(store.primaryRepositoryURL(for: p3)?.absoluteString == "https://github.com/sahsisunny/devdock")
    }

    @Test("Deployment suggestions extract real project URLs, Play/App Store IDs, and platform signals")
    func testDeploymentSuggestionsAndWorkflowDetection() throws {
        let tempDir = FileManager.default.temporaryDirectory.appendingPathComponent("deploy-suggest-\(UUID().uuidString)", isDirectory: true)
        let androidAppDir = tempDir.appendingPathComponent("android/app", isDirectory: true)
        let iosDir = tempDir.appendingPathComponent("ios", isDirectory: true)
        let workflowsDir = tempDir.appendingPathComponent(".github/workflows", isDirectory: true)
        try FileManager.default.createDirectory(at: androidAppDir, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: iosDir, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: workflowsDir, withIntermediateDirectories: true)
        try "name: CI".write(to: workflowsDir.appendingPathComponent("ci.yml"), atomically: true, encoding: .utf8)
        try "defaultConfig {\n  applicationId = \"com.acme.mobile\"\n}".write(
            to: androidAppDir.appendingPathComponent("build.gradle.kts"),
            atomically: true,
            encoding: .utf8
        )
        try "{\"homepage\": \"https://mobile.acme.dev\"}".write(
            to: tempDir.appendingPathComponent("package.json"),
            atomically: true,
            encoding: .utf8
        )
        defer { try? FileManager.default.removeItem(at: tempDir) }

        let workflows = ProjectResourceService.detectLocalWorkflowFiles(in: tempDir.path)
        #expect(workflows == ["ci.yml"])

        let project = Project(workspaceId: "ws-1", name: "Mobile App", directory: tempDir.path)
        let repo = ProjectRepository(
            projectId: project.id,
            owner: "acme",
            repositoryName: "mobile-app",
            repositoryUrl: "https://github.com/acme/mobile-app",
            isPrimary: true
        )
        let suggestions = ProjectResourceService.suggestDeployments(
            for: project,
            category: nil,
            repos: [repo],
            existingDeployments: []
        )

        #expect(suggestions.contains(where: { $0.provider == "GitHub Actions" }))
        #expect(suggestions.contains(where: {
            $0.provider == "Google Play Store" && $0.url == "https://play.google.com/store/apps/details?id=com.acme.mobile"
        }))
        #expect(suggestions.contains(where: { $0.provider == "App Store" }))
        #expect(suggestions.contains(where: { $0.url == "https://mobile.acme.dev" && !$0.needsUserURL }))
    }

    @Test("AppUpdateService parses semantic versions, selects macOS assets, and verifies SHA256SUMS")
    func testAppUpdateServiceHelpers() throws {
        #expect(AppUpdateService.isNewerVersion("1.2.0", than: "1.1.0") == true)
        #expect(AppUpdateService.isNewerVersion("v2.0.0", than: "1.9.9") == true)
        #expect(AppUpdateService.isNewerVersion("1.1.0", than: "1.1.0") == false)
        #expect(AppUpdateService.isNewerVersion("1.0.9", than: "1.1.0") == false)
        #expect(AppUpdateService.isNewerVersion("1.2.0-beta.1", than: "1.2.0") == false)
        #expect(AppUpdateService.isNewerVersion("1.2.0", than: "1.2.0-beta.1") == true)

        let assets = [
            AppReleaseAsset(name: "DevDock-1.2.0.dmg", downloadURL: URL(string: "https://example.com/DevDock.dmg")!, sizeBytes: 1000),
            AppReleaseAsset(name: "DevDock-1.2.0-macOS.zip", downloadURL: URL(string: "https://example.com/DevDock-macOS.zip")!, sizeBytes: 900),
            AppReleaseAsset(name: "DevDock-1.2.0-win-x64-setup.exe", downloadURL: URL(string: "https://example.com/setup.exe")!, sizeBytes: 2000),
            AppReleaseAsset(name: "SHA256SUMS.txt", downloadURL: URL(string: "https://example.com/SHA256SUMS.txt")!, sizeBytes: 256)
        ]

        let selected = AppUpdateService.selectMacOSAsset(from: assets)
        #expect(selected?.asset.name == "DevDock-1.2.0-macOS.zip")
        #expect(selected?.isZip == true)
        #expect(AppUpdateService.selectChecksumsAsset(from: assets)?.name == "SHA256SUMS.txt")

        let tempFile = FileManager.default.temporaryDirectory.appendingPathComponent("devdock-sha-test-\(UUID().uuidString).txt")
        try "hello devdock".write(to: tempFile, atomically: true, encoding: .utf8)
        defer { try? FileManager.default.removeItem(at: tempFile) }

        let digest = try AppUpdateService.sha256Hex(of: tempFile)
        let sums = AppUpdateService.parseSHA256Sums("""
        \(digest)  DevDock-1.2.0-macOS.zip
        0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef *DevDock-1.2.0.dmg
        """)
        #expect(sums["DevDock-1.2.0-macOS.zip"] == digest)
        #expect(sums["DevDock-1.2.0.dmg"] == "0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef")

        let parsed = AppUpdateService.parseReleaseNotes("""
        ## DevDock v1.1.1

        Developer Workspace & Project Command Center for macOS, Windows, and Linux.

        ### What's Changed
        - Align **Swift** & Electron with `Landing Page` actions (85fd150)
        - Fix menu bar status icon contrast

        ### Downloads
        - `DevDock-1.1.1.dmg`
        """, releaseTitle: "DevDock v1.1.1")
        #expect(parsed.count == 4)
        #expect(parsed[0] == .paragraph("Developer Workspace & Project Command Center for macOS, Windows, and Linux."))
        #expect(parsed[1] == .heading("What's Changed"))
        #expect(parsed[2] == .bullet(text: "Align **Swift** & Electron with `Landing Page` actions", commitHash: "85fd150"))
        #expect(parsed[3] == .bullet(text: "Fix menu bar status icon contrast", commitHash: nil))
    }

    @Test("Projects browser view preferences persist in database settings")
    @MainActor
    func testProjectsViewPreferencesPersistence() throws {
        let db = try makeTempDB()
        let store = try DevDockStore(database: db, keychain: InMemoryCredentialStore())

        #expect(store.projectsGroupByCategory == false)
        #expect(store.projectsCardStyle == "Default")

        try store.setProjectsGroupByCategory(true)
        try store.setProjectsCardStyle("Compact")

        let reloaded = try DevDockStore(database: db, keychain: InMemoryCredentialStore())
        #expect(reloaded.projectsGroupByCategory == true)
        #expect(reloaded.projectsCardStyle == "Compact")

        try reloaded.setProjectsGroupByCategory(false)
        try reloaded.setProjectsCardStyle("List")

        let reloadedAgain = try DevDockStore(database: db, keychain: InMemoryCredentialStore())
        #expect(reloadedAgain.projectsGroupByCategory == false)
        #expect(reloadedAgain.projectsCardStyle == "List")
    }

    @Test("Widget project queries deduplicate excluded IDs and selected IDs")
    @MainActor
    func testWidgetProjectDeduplication() throws {
        let db = try makeTempDB()
        let store = try DevDockStore(database: db, keychain: InMemoryCredentialStore())
        let ws = store.workspaces[0]

        var p1 = try store.createProject(workspaceId: ws.id, name: "Alpha")
        p1.openCount = 10
        p1.isFavorite = true
        try store.updateProject(p1)

        var p2 = try store.createProject(workspaceId: ws.id, name: "Beta")
        p2.openCount = 5
        p2.isFavorite = true
        try store.updateProject(p2)

        var p3 = try store.createProject(workspaceId: ws.id, name: "Gamma")
        p3.openCount = 1
        p3.isFavorite = false
        try store.updateProject(p3)

        let selected = store.selectedProjects(ids: [p1.id, p1.id, p2.id])
        #expect(selected.map(\.id) == [p1.id, p2.id])

        var seen = Set([p1.id])
        let mostOpened = store.mostOpenedProjects(limit: 5, workspaceId: ws.id, excluding: seen)
        #expect(mostOpened.map(\.id) == [p2.id, p3.id])

        seen.formUnion(mostOpened.map(\.id))
        let favorites = store.favoriteProjects(limit: 5, workspaceId: ws.id, excluding: seen)
        #expect(favorites.isEmpty)

        let recent = store.recentProjects(limit: 5, workspaceId: ws.id, excluding: [p1.id, p2.id])
        #expect(recent.map(\.id) == [p3.id])
    }
}
