import Foundation

#if canImport(FoundationModels)
import FoundationModels

@available(macOS 26.0, *)
@Generable
struct GeneratedProjectMetadata {
    @Guide(description: "A clean, concise project title (2 to 5 words, Title Case).")
    var title: String

    @Guide(description: "A crisp 1-2 sentence developer-friendly description of what the project does.")
    var description: String

    @Guide(description: "The single best matching category name from the provided list.")
    var categoryName: String

    @Guide(description: "The single best matching workspace name from the provided workspace list.")
    var workspaceName: String

    @Guide(description: "3 to 5 short lowercase technical tags (e.g. swift, macos, react, api).")
    var tags: [String]
}

@available(macOS 26.0, *)
@Generable
struct GeneratedTextSummary {
    @Guide(description: "A concise, developer-focused summary in 2 to 4 sentences.")
    var summary: String

    @Guide(description: "Up to 3 short actionable bullet points or highlights.")
    var highlights: [String]
}

@available(macOS 26.0, *)
@Generable
struct GeneratedSearchRanking {
    @Guide(description: "Up to 5 matching project names ordered from best match to least match.")
    var matchingProjectNames: [String]
}
#endif

public struct AISummaryResult: Equatable, Sendable {
    public let summary: String
    public let highlights: [String]
    public let usedAppleIntelligence: Bool

    public init(summary: String, highlights: [String], usedAppleIntelligence: Bool) {
        self.summary = summary
        self.highlights = highlights
        self.usedAppleIntelligence = usedAppleIntelligence
    }
}

public struct ProjectSuggestion: Equatable, Sendable {
    public let title: String
    public let description: String
    public let categoryName: String?
    public let workspaceName: String?
    public let tags: [String]
    public let suggestedIcon: String
    public let usedAppleIntelligence: Bool
    public let statusNote: String

    public init(
        title: String,
        description: String,
        categoryName: String?,
        workspaceName: String? = nil,
        tags: [String],
        suggestedIcon: String = "cube.box.fill",
        usedAppleIntelligence: Bool,
        statusNote: String
    ) {
        self.title = title
        self.description = description
        self.categoryName = categoryName
        self.workspaceName = workspaceName
        self.tags = tags
        self.suggestedIcon = suggestedIcon
        self.usedAppleIntelligence = usedAppleIntelligence
        self.statusNote = statusNote
    }
}

public enum ProjectSuggestionService {
    public static var isAppleIntelligenceAvailable: Bool {
        #if canImport(FoundationModels)
        if #available(macOS 26.0, *) {
            return SystemLanguageModel.default.availability == .available
        }
        #endif
        return false
    }

    public static func availabilityDescription() -> String {
        #if canImport(FoundationModels)
        if #available(macOS 26.0, *) {
            switch SystemLanguageModel.default.availability {
            case .available:
                return "Apple Intelligence is ready (on-device)."
            case .unavailable(let reason):
                switch reason {
                case .deviceNotEligible:
                    return "Apple Intelligence is not supported on this Mac; using local heuristic."
                case .appleIntelligenceNotEnabled:
                    return "Enable Apple Intelligence in System Settings for AI suggestions; using local heuristic."
                case .modelNotReady:
                    return "Apple Intelligence model is still downloading; using local heuristic."
                @unknown default:
                    return "Apple Intelligence is currently unavailable; using local heuristic."
                }
            }
        }
        #endif
        return "Requires macOS 26+ with Apple Intelligence; using local heuristic."
    }

    public static func prewarm() {
        #if canImport(FoundationModels)
        if #available(macOS 26.0, *), SystemLanguageModel.default.availability == .available {
            let session = LanguageModelSession()
            session.prewarm()
        }
        #endif
    }

    public static func suggest(
        directory: String?,
        existingTitle: String,
        existingNotes: String,
        availableCategories: [String],
        availableWorkspaces: [String] = []
    ) async -> ProjectSuggestion {
        let context = await Task.detached(priority: .userInitiated) {
            gatherProjectContext(
                directory: directory,
                existingTitle: existingTitle,
                existingNotes: existingNotes
            )
        }.value

        #if canImport(FoundationModels)
        if #available(macOS 26.0, *), SystemLanguageModel.default.availability == .available {
            do {
                let aiSuggestion = try await withThrowingTaskGroup(of: ProjectSuggestion.self) { group in
                    group.addTask {
                        try await generateWithAppleIntelligence(
                            context: context,
                            availableCategories: availableCategories,
                            availableWorkspaces: availableWorkspaces
                        )
                    }
                    group.addTask {
                        try await Task.sleep(for: .seconds(5))
                        throw CancellationError()
                    }
                    guard let first = try await group.next() else {
                        throw CancellationError()
                    }
                    group.cancelAll()
                    return first
                }
                return aiSuggestion
            } catch {
                // Fall back to deterministic local heuristic if model generation fails or times out
                return heuristicSuggestion(
                    context: context,
                    availableCategories: availableCategories,
                    availableWorkspaces: availableWorkspaces,
                    note: "Apple Intelligence fallback; used local heuristic."
                )
            }
        }
        #endif

        return heuristicSuggestion(
            context: context,
            availableCategories: availableCategories,
            availableWorkspaces: availableWorkspaces,
            note: availabilityDescription()
        )
    }

    public static func summarizeProjectBrief(
        project: Project,
        gitStatus: LocalGitStatus?,
        openPRs: [CachedPullRequest],
        openIssues: [CachedIssue],
        recentCommits: [CachedCommit]
    ) async -> AISummaryResult {
        var contextLines: [String] = [
            "Project: \(project.name) (Status: \(project.status.displayName))",
            project.description.isEmpty ? "" : "Description: \(project.description)",
            project.notes.isEmpty ? "" : "Notes: \(String(project.notes.prefix(400)))"
        ]
        if let gitStatus, gitStatus.isGitRepository {
            contextLines.append("Local Git: branch=\(gitStatus.currentBranch ?? "HEAD"), staged=\(gitStatus.stagedCount), modified=\(gitStatus.modifiedCount), untracked=\(gitStatus.untrackedCount)")
        }
        if !openPRs.isEmpty {
            let prTitles = openPRs.prefix(5).map { "#\($0.number) \($0.title)" }.joined(separator: "; ")
            contextLines.append("Open PRs (\(openPRs.count)): \(prTitles)")
        }
        if !openIssues.isEmpty {
            let issueTitles = openIssues.prefix(5).map { "#\($0.number) \($0.title)" }.joined(separator: "; ")
            contextLines.append("Open Issues (\(openIssues.count)): \(issueTitles)")
        }
        if !recentCommits.isEmpty {
            let commitMsgs = recentCommits.prefix(5).map { "\($0.shortSha): \($0.message)" }.joined(separator: "; ")
            contextLines.append("Recent Commits: \(commitMsgs)")
        }
        let prompt = contextLines.filter { !$0.isEmpty }.joined(separator: "\n")

        let fallback = AISummaryResult(
            summary: "\(project.name) is currently \(project.status.displayName). \(openPRs.count) open PRs, \(openIssues.count) open issues, and \(recentCommits.count) recent commits tracked.",
            highlights: [
                gitStatus?.isGitRepository == true ? "Branch: \(gitStatus?.currentBranch ?? "HEAD") (\(gitStatus?.isClean == true ? "clean" : "uncommitted changes"))" : "No local Git status",
                openPRs.first.map { "Top PR: #\($0.number) \($0.title)" } ?? "No open pull requests",
                openIssues.first.map { "Top Issue: #\($0.number) \($0.title)" } ?? "No open issues"
            ],
            usedAppleIntelligence: false
        )

        return await generateSummaryWithAppleIntelligence(
            instructions: "You are DevDock's on-device engineering assistant. Summarize the project's current state and highlight the most important next focus areas concisely.",
            prompt: prompt,
            fallback: fallback
        )
    }

    public static func summarizeItems(title: String, items: [String]) async -> AISummaryResult {
        guard !items.isEmpty else {
            return AISummaryResult(summary: "No items to summarize.", highlights: [], usedAppleIntelligence: false)
        }
        let joined = items.prefix(20).joined(separator: "\n")
        let fallback = AISummaryResult(
            summary: "\(items.count) \(title.lowercased()) loaded.",
            highlights: Array(items.prefix(3)),
            usedAppleIntelligence: false
        )
        return await generateSummaryWithAppleIntelligence(
            instructions: "You are DevDock's on-device engineering assistant. Summarize these \(title) into a concise overview and up to 3 key themes or priorities.",
            prompt: joined,
            fallback: fallback
        )
    }

    public static func rankProjectsForQuery(_ query: String, projects: [Project]) async -> [Project] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, !projects.isEmpty else { return projects }

        #if canImport(FoundationModels)
        if #available(macOS 26.0, *), SystemLanguageModel.default.availability == .available {
            do {
                let session = LanguageModelSession(
                    instructions: "Match the user's natural language search query against the list of developer projects and return the best matching project names."
                )
                let catalog = projects.prefix(30).map { p in
                    "- \(p.name) | \(p.status.displayName) | \(p.description) | tags: \(p.tags.joined(separator: ","))"
                }.joined(separator: "\n")
                let prompt = "Query: \(trimmed)\n\nProjects:\n\(catalog)"
                let response = try await session.respond(to: prompt, generating: GeneratedSearchRanking.self)
                let rankedNames = response.content.matchingProjectNames
                var ordered: [Project] = []
                for name in rankedNames {
                    if let match = projects.first(where: { $0.name.caseInsensitiveCompare(name) == .orderedSame }),
                       !ordered.contains(where: { $0.id == match.id }) {
                        ordered.append(match)
                    }
                }
                if !ordered.isEmpty {
                    return ordered
                }
            } catch {
                // Fall back to substring matching
            }
        }
        #endif

        let q = trimmed.lowercased()
        return projects.filter {
            $0.name.lowercased().contains(q)
            || $0.description.lowercased().contains(q)
            || $0.tags.contains(where: { $0.lowercased().contains(q) })
        }
    }

    private static func generateSummaryWithAppleIntelligence(
        instructions: String,
        prompt: String,
        fallback: AISummaryResult
    ) async -> AISummaryResult {
        #if canImport(FoundationModels)
        if #available(macOS 26.0, *), SystemLanguageModel.default.availability == .available {
            do {
                let session = LanguageModelSession(instructions: instructions)
                let response = try await session.respond(to: prompt, generating: GeneratedTextSummary.self)
                return AISummaryResult(
                    summary: response.content.summary.trimmingCharacters(in: .whitespacesAndNewlines),
                    highlights: response.content.highlights.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty },
                    usedAppleIntelligence: true
                )
            } catch {
                return fallback
            }
        }
        #endif
        return fallback
    }

    // MARK: - Apple Intelligence (FoundationModels)

    #if canImport(FoundationModels)
    @available(macOS 26.0, *)
    private static func generateWithAppleIntelligence(
        context: ProjectContext,
        availableCategories: [String],
        availableWorkspaces: [String]
    ) async throws -> ProjectSuggestion {
        let session = LanguageModelSession(
            instructions: """
            You are DevDock's on-device assistant. Given local project metadata (folder name, README excerpt, manifest files, or user notes), suggest a clean project title, a concise 1-2 sentence description, the best matching category and workspace from the provided lists, and 3-5 lowercase technical tags. Never invent capabilities not supported by the context.
            """
        )

        let categoryList = availableCategories.isEmpty ? "Other" : availableCategories.joined(separator: ", ")
        let workspaceList = availableWorkspaces.isEmpty ? "Personal" : availableWorkspaces.joined(separator: ", ")
        let prompt = """
        Available categories: \(categoryList)
        Available workspaces: \(workspaceList)

        Folder name: \(context.folderName ?? "None")
        Existing title: \(context.existingTitle.isEmpty ? "None" : context.existingTitle)
        Top-level files: \(context.topLevelFiles.joined(separator: ", "))
        Manifest snippet:
        \(context.manifestSnippet ?? "None")

        README / Notes excerpt:
        \(context.readmeOrNotes ?? "None")
        """

        let response = try await session.respond(to: prompt, generating: GeneratedProjectMetadata.self)
        let generated = response.content

        let matchedCategory = availableCategories.first {
            $0.caseInsensitiveCompare(generated.categoryName) == .orderedSame
        } ?? availableCategories.first

        let matchedWorkspace = availableWorkspaces.first {
            $0.caseInsensitiveCompare(generated.workspaceName) == .orderedSame
        } ?? availableWorkspaces.first

        let cleanTags = Array(
            Set(generated.tags.map { $0.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() }.filter { !$0.isEmpty })
        ).sorted().prefix(5)

        let nameForIcon = context.existingTitle.isEmpty ? generated.title : context.existingTitle
        let resolvedIcon = heuristicIcon(forCategory: matchedCategory, tags: Array(cleanTags), name: nameForIcon)

        return ProjectSuggestion(
            title: generated.title.trimmingCharacters(in: .whitespacesAndNewlines),
            description: generated.description.trimmingCharacters(in: .whitespacesAndNewlines),
            categoryName: matchedCategory,
            workspaceName: matchedWorkspace,
            tags: Array(cleanTags),
            suggestedIcon: resolvedIcon,
            usedAppleIntelligence: true,
            statusNote: "Suggested on-device with Apple Intelligence"
        )
    }
    #endif

    // MARK: - Local Context & Heuristic Fallback

    private struct ProjectContext: Sendable {
        let folderName: String?
        let existingTitle: String
        let topLevelFiles: [String]
        let manifestSnippet: String?
        let readmeOrNotes: String?
    }

    private static func gatherProjectContext(
        directory: String?,
        existingTitle: String,
        existingNotes: String
    ) -> ProjectContext {
        guard let directory, !directory.isEmpty else {
            return ProjectContext(
                folderName: nil,
                existingTitle: existingTitle,
                topLevelFiles: [],
                manifestSnippet: nil,
                readmeOrNotes: existingNotes.isEmpty ? nil : String(existingNotes.prefix(1500))
            )
        }

        let url = URL(fileURLWithPath: directory)
        let folderName = url.lastPathComponent
        let fm = FileManager.default
        let entries = (try? fm.contentsOfDirectory(atPath: directory))?
            .filter { !$0.hasPrefix(".") }
            .sorted()
            .prefix(15)
            .map { $0 } ?? []

        var readmeText: String?
        for candidate in ["README.md", "readme.md", "README.txt", "README"] {
            let path = url.appendingPathComponent(candidate).path
            if let content = try? String(contentsOfFile: path, encoding: .utf8), !content.isEmpty {
                readmeText = String(content.prefix(500))
                break
            }
        }
        if readmeText == nil && !existingNotes.isEmpty {
            readmeText = String(existingNotes.prefix(500))
        }

        var manifestSnippet: String?
        for manifest in ["Package.swift", "package.json", "pyproject.toml", "Cargo.toml", "go.mod"] {
            let path = url.appendingPathComponent(manifest).path
            if let content = try? String(contentsOfFile: path, encoding: .utf8), !content.isEmpty {
                manifestSnippet = "[\(manifest)]\n" + String(content.prefix(350))
                break
            }
        }

        return ProjectContext(
            folderName: folderName,
            existingTitle: existingTitle,
            topLevelFiles: entries,
            manifestSnippet: manifestSnippet,
            readmeOrNotes: readmeText
        )
    }

    private static func heuristicSuggestion(
        context: ProjectContext,
        availableCategories: [String],
        availableWorkspaces: [String],
        note: String
    ) -> ProjectSuggestion {
        let rawTitle = !context.existingTitle.isEmpty
            ? context.existingTitle
            : (context.folderName ?? "Untitled Project")
        let title = rawTitle
            .replacingOccurrences(of: "-", with: " ")
            .replacingOccurrences(of: "_", with: " ")
            .capitalized

        var tags: [String] = []
        let filesLower = Set(context.topLevelFiles.map { $0.lowercased() })
        var categoryGuess = "Other"

        if filesLower.contains("package.swift") {
            tags.append(contentsOf: ["swift", "macos"])
            categoryGuess = "Mobile Application"
        }
        if filesLower.contains("package.json") {
            tags.append(contentsOf: ["typescript", "web"])
            categoryGuess = "Web Development"
        }
        if filesLower.contains("pyproject.toml") || filesLower.contains("requirements.txt") {
            tags.append("python")
            categoryGuess = "AI / Machine Learning"
        }
        if filesLower.contains("cargo.toml") {
            tags.append("rust")
            categoryGuess = "Backend / API"
        }
        if filesLower.contains("go.mod") {
            tags.append("go")
            categoryGuess = "Backend / API"
        }

        let matchedCategory = availableCategories.first {
            $0.caseInsensitiveCompare(categoryGuess) == .orderedSame
        } ?? availableCategories.first

        var description = "Local development project"
        if let readme = context.readmeOrNotes {
            let firstParagraph = readme
                .components(separatedBy: "\n\n")
                .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                .first { !$0.isEmpty && !$0.hasPrefix("#") && !$0.hasPrefix("```") }
            if let firstParagraph {
                description = String(firstParagraph.prefix(180))
            }
        }

        let uniqueTags = Array(Set(tags)).sorted()
        return ProjectSuggestion(
            title: title,
            description: description,
            categoryName: matchedCategory,
            workspaceName: availableWorkspaces.first,
            tags: uniqueTags,
            suggestedIcon: heuristicIcon(forCategory: matchedCategory, tags: uniqueTags, name: title),
            usedAppleIntelligence: false,
            statusNote: note
        )
    }

    public struct IconOption: Hashable, Sendable {
        public let symbol: String
        public let label: String
        public init(symbol: String, label: String) {
            self.symbol = symbol
            self.label = label
        }
    }

    public static let projectIconOptions: [IconOption] = [
        IconOption(symbol: "server.rack", label: "Backend / Server"),
        IconOption(symbol: "network", label: "API / Microservice"),
        IconOption(symbol: "cylinder.split.1x2.fill", label: "Database / Storage"),
        IconOption(symbol: "globe", label: "Frontend / Web App"),
        IconOption(symbol: "macwindow", label: "Web Dashboard / UI"),
        IconOption(symbol: "iphone", label: "Mobile App"),
        IconOption(symbol: "laptopcomputer", label: "Desktop App"),
        IconOption(symbol: "sparkles", label: "AI / ML Service"),
        IconOption(symbol: "brain.head.profile", label: "AI Agent / LLM"),
        IconOption(symbol: "lock.shield.fill", label: "Auth & Security"),
        IconOption(symbol: "chart.bar.fill", label: "Analytics / Reporting"),
        IconOption(symbol: "cloud.fill", label: "Cloud / Deployment"),
        IconOption(symbol: "terminal.fill", label: "CLI / Script"),
        IconOption(symbol: "gearshape.2.fill", label: "DevOps / Config"),
        IconOption(symbol: "shippingbox.fill", label: "Package / SDK"),
        IconOption(symbol: "bolt.fill", label: "Automation / Worker"),
        IconOption(symbol: "hammer.fill", label: "Build Tool / Utility"),
        IconOption(symbol: "cpu.fill", label: "System / Core Engine"),
        IconOption(symbol: "doc.text.fill", label: "Docs / Knowledge Base"),
        IconOption(symbol: "cube.box.fill", label: "General Project")
    ]

    public static var supportedSFSymbols: [String] {
        projectIconOptions.map(\.symbol)
    }

    public static func iconLabel(for symbol: String) -> String {
        projectIconOptions.first(where: { $0.symbol == symbol })?.label ?? symbol
    }

    public static func heuristicIcon(forCategory category: String?, tags: [String], name: String) -> String {
        let joined = ([name, category ?? ""] + tags).joined(separator: " ").lowercased()
        if joined.contains("auth") || joined.contains("security") || joined.contains("oauth") { return "lock.shield.fill" }
        if joined.contains("db") || joined.contains("database") || joined.contains("postgres") || joined.contains("redis") || joined.contains("storage") { return "cylinder.split.1x2.fill" }
        if joined.contains("report") || joined.contains("analytic") || joined.contains("chart") || joined.contains("metric") || joined.contains("billing") { return "chart.bar.fill" }
        if joined.contains("config") || joined.contains("setting") || joined.contains("infra") || joined.contains("devops") { return "gearshape.2.fill" }
        if joined.contains("agent") || joined.contains("llm") || joined.contains("rag") { return "brain.head.profile" }
        if joined.contains("ai") || joined.contains("genie") || joined.contains("ml") || joined.contains("intelligence") { return "sparkles" }
        if joined.contains("mobile") || joined.contains("ios") || joined.contains("android") || joined.contains("flutter") || joined.contains("expo") { return "iphone" }
        if joined.contains("desktop") || joined.contains("macos") { return "laptopcomputer" }
        if joined.contains("dashboard") || joined.contains("portal") || joined.contains("admin") { return "macwindow" }
        if joined.contains("frontend") || joined.contains("web") || joined.contains("react") || joined.contains("next") || joined.contains("vue") { return "globe" }
        if joined.contains("gateway") || joined.contains("graphql") || joined.contains("grpc") || joined.contains("api") { return "network" }
        if joined.contains("service") || joined.contains("backend") || joined.contains("server") || joined.contains("reservation") { return "server.rack" }
        if joined.contains("cloud") || joined.contains("deploy") || joined.contains("docker") { return "cloud.fill" }
        if joined.contains("cli") || joined.contains("terminal") || joined.contains("script") { return "terminal.fill" }
        if joined.contains("sdk") || joined.contains("package") || joined.contains("library") { return "shippingbox.fill" }
        if joined.contains("worker") || joined.contains("automation") || joined.contains("cron") { return "bolt.fill" }
        if joined.contains("doc") || joined.contains("wiki") { return "doc.text.fill" }
        return "cube.box.fill"
    }
}
