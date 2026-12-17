import Foundation

public enum GitHubError: Error, LocalizedError, Sendable {
    case invalidURL
    case unauthorized
    case rateLimited(resetDate: Date?)
    case httpError(statusCode: Int, message: String)
    case decodingError(String)
    case networkError(String)
    case missingCredential

    public var errorDescription: String? {
        switch self {
        case .invalidURL:
            return "Invalid GitHub API URL."
        case .unauthorized:
            return "GitHub authorization failed or token was revoked. Please reconnect your account."
        case .rateLimited(let resetDate):
            if let resetDate {
                let formatted = RelativeDateTimeFormatter().localizedString(for: resetDate, relativeTo: Date())
                return "GitHub API rate limit exceeded. Resets \(formatted)."
            }
            return "GitHub API rate limit exceeded. Please try again later."
        case .httpError(let code, let message):
            return "GitHub API error (\(code)): \(message)"
        case .decodingError(let msg):
            return "Failed to parse GitHub response: \(msg)"
        case .networkError(let msg):
            return "Network error: \(msg)"
        case .missingCredential:
            return "No GitHub token found in Keychain for this account."
        }
    }
}

public struct GitHubUserDTO: Codable, Sendable {
    public let id: Int
    public let login: String
    public let name: String?
    public let avatarUrl: String?

    enum CodingKeys: String, CodingKey {
        case id, login, name
        case avatarUrl = "avatar_url"
    }
}

public struct GitHubRepoDTO: Codable, Identifiable, Hashable, Sendable {
    public let id: Int
    public let name: String
    public let fullName: String
    public let description: String?
    public let htmlUrl: String
    public let isPrivate: Bool
    public let defaultBranch: String?
    public let language: String?
    public let stargazersCount: Int
    public let forksCount: Int
    public let openIssuesCount: Int
    public let updatedAt: String?
    public let owner: OwnerDTO

    public struct OwnerDTO: Codable, Hashable, Sendable {
        public let login: String
    }

    enum CodingKeys: String, CodingKey {
        case id, name, description, language, owner
        case fullName = "full_name"
        case htmlUrl = "html_url"
        case isPrivate = "private"
        case defaultBranch = "default_branch"
        case stargazersCount = "stargazers_count"
        case forksCount = "forks_count"
        case openIssuesCount = "open_issues_count"
        case updatedAt = "updated_at"
    }
}

public struct GitHubSyncResult: Sendable {
    public let cache: RepositoryCache
    public let pullRequests: [CachedPullRequest]
    public let issues: [CachedIssue]
    public let commits: [CachedCommit]
    public let defaultBranch: String?
}

public final class GitHubService: Sendable {
    private let session: URLSession

    public init(session: URLSession = .shared) {
        self.session = session
    }

    public func verifyToken(_ token: String) async throws -> GitHubUserDTO {
        let data = try await request(path: "/user", token: token)
        return try decode(GitHubUserDTO.self, from: data)
    }

    public func fetchAccessibleRepositories(token: String, page: Int = 1, perPage: Int = 100) async throws -> [GitHubRepoDTO] {
        let path = "/user/repos?sort=updated&per_page=\(perPage)&page=\(page)&affiliation=owner,collaborator,organization_member"
        let data = try await request(path: path, token: token)
        return try decode([GitHubRepoDTO].self, from: data)
    }

    public func fetchWorkflowRuns(
        repository: ProjectRepository,
        token: String?,
        perPage: Int = 10
    ) async throws -> [GitHubWorkflowRun] {
        let owner = repository.owner
        let repoName = repository.repositoryName
        let path = "/repos/\(owner)/\(repoName)/actions/runs?per_page=\(perPage)"
        let data = try await request(path: path, token: token)
        let response = try decode(WorkflowRunsResponseDTO.self, from: data)
        let now = Date()
        return response.workflowRuns.map { dto in
            GitHubWorkflowRun(
                id: dto.id,
                repositoryId: repository.id,
                repositoryFullName: repository.fullName,
                name: dto.name ?? "Workflow",
                displayTitle: dto.displayTitle ?? dto.name ?? "Run #\(dto.runNumber)",
                status: dto.status ?? "completed",
                conclusion: dto.conclusion,
                headBranch: dto.headBranch,
                event: dto.event ?? "push",
                runNumber: dto.runNumber,
                htmlUrl: dto.htmlUrl,
                createdAt: parseISO(dto.createdAt) ?? now,
                updatedAt: parseISO(dto.updatedAt) ?? now
            )
        }
    }

    public func syncRepository(
        repository: ProjectRepository,
        token: String?
    ) async throws -> GitHubSyncResult {
        let owner = repository.owner
        let repoName = repository.repositoryName

        async let repoDataTask = request(path: "/repos/\(owner)/\(repoName)", token: token)
        async let prsDataTask = request(path: "/repos/\(owner)/\(repoName)/pulls?state=all&per_page=30&sort=updated&direction=desc", token: token)
        async let issuesDataTask = request(path: "/repos/\(owner)/\(repoName)/issues?state=all&per_page=30&sort=updated&direction=desc", token: token)
        async let commitsDataTask = request(path: "/repos/\(owner)/\(repoName)/commits?per_page=20", token: token)

        let (repoData, prsData, issuesData, commitsData) = try await (repoDataTask, prsDataTask, issuesDataTask, commitsDataTask)

        let repoDTO = try decode(GitHubRepoDTO.self, from: repoData)
        let prDTOs = try decode([PullRequestDTO].self, from: prsData)
        let issueDTOs = try decode([IssueDTO].self, from: issuesData)
        let commitDTOs = try decode([CommitDTO].self, from: commitsData)

        let now = Date()

        let pullRequests = prDTOs.map { dto in
            let isMerged = dto.mergedAt != nil
            return CachedPullRequest(
                id: "\(repository.id)-pr-\(dto.number)",
                repositoryId: repository.id,
                number: dto.number,
                title: dto.title,
                state: isMerged ? "merged" : dto.state,
                isDraft: dto.draft ?? false,
                isMerged: isMerged,
                author: dto.user?.login ?? "unknown",
                sourceBranch: dto.head?.ref ?? "",
                targetBranch: dto.base?.ref ?? "",
                htmlUrl: dto.htmlUrl,
                createdAt: parseISO(dto.createdAt) ?? now,
                updatedAt: parseISO(dto.updatedAt) ?? now
            )
        }

        // GitHub's /issues endpoint includes PRs; filter them out via pull_request == nil
        let issues = issueDTOs
            .filter { $0.pullRequest == nil }
            .map { dto in
                CachedIssue(
                    id: "\(repository.id)-issue-\(dto.number)",
                    repositoryId: repository.id,
                    number: dto.number,
                    title: dto.title,
                    state: dto.state,
                    labels: dto.labels.map(\.name),
                    assignees: dto.assignees.map(\.login),
                    milestone: dto.milestone?.title,
                    htmlUrl: dto.htmlUrl,
                    createdAt: parseISO(dto.createdAt) ?? now,
                    updatedAt: parseISO(dto.updatedAt) ?? now
                )
            }

        let commits = commitDTOs.map { dto in
            CachedCommit(
                sha: dto.sha,
                repositoryId: repository.id,
                message: dto.commit.message.split(separator: "\n").first.map(String.init) ?? dto.commit.message,
                author: dto.author?.login ?? dto.commit.author.name,
                committedAt: parseISO(dto.commit.author.date) ?? now,
                htmlUrl: dto.htmlUrl
            )
        }

        let openPRCount = pullRequests.filter { $0.state == "open" }.count
        let openIssueCount = max(0, repoDTO.openIssuesCount - openPRCount)
        let latestCommit = commits.first

        let cache = RepositoryCache(
            repositoryId: repository.id,
            description: repoDTO.description,
            visibility: repoDTO.isPrivate ? "private" : "public",
            primaryLanguage: repoDTO.language,
            starsCount: repoDTO.stargazersCount,
            forksCount: repoDTO.forksCount,
            openIssuesCount: openIssueCount,
            openPullRequestsCount: openPRCount,
            latestCommitSha: latestCommit?.sha,
            latestCommitMessage: latestCommit?.message,
            latestCommitAuthor: latestCommit?.author,
            latestCommitDate: latestCommit?.committedAt,
            lastUpdatedAt: parseISO(repoDTO.updatedAt),
            lastSyncedAt: now
        )

        return GitHubSyncResult(
            cache: cache,
            pullRequests: pullRequests,
            issues: issues,
            commits: commits,
            defaultBranch: repoDTO.defaultBranch
        )
    }

    // MARK: - Networking

    private func request(path: String, token: String?) async throws -> Data {
        guard let url = URL(string: "https://api.github.com\(path)") else {
            throw GitHubError.invalidURL
        }

        var req = URLRequest(url: url)
        req.httpMethod = "GET"
        req.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        req.setValue("2022-11-28", forHTTPHeaderField: "X-GitHub-Api-Version")
        req.setValue("DevDock-macOS/1.0", forHTTPHeaderField: "User-Agent")
        if let token, !token.isEmpty {
            req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        }

        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await session.data(for: req)
        } catch {
            throw GitHubError.networkError(error.localizedDescription)
        }

        guard let httpResponse = response as? HTTPURLResponse else {
            throw GitHubError.networkError("Invalid server response.")
        }

        switch httpResponse.statusCode {
        case 200...299:
            return data
        case 401:
            throw GitHubError.unauthorized
        case 403, 429:
            let remaining = httpResponse.value(forHTTPHeaderField: "X-RateLimit-Remaining")
            if remaining == "0" || httpResponse.statusCode == 429 {
                let resetHeader = httpResponse.value(forHTTPHeaderField: "X-RateLimit-Reset")
                let resetDate = resetHeader.flatMap(TimeInterval.init).map { Date(timeIntervalSince1970: $0) }
                throw GitHubError.rateLimited(resetDate: resetDate)
            }
            let message = extractMessage(from: data) ?? "Forbidden"
            throw GitHubError.httpError(statusCode: httpResponse.statusCode, message: message)
        default:
            let message = extractMessage(from: data) ?? HTTPURLResponse.localizedString(forStatusCode: httpResponse.statusCode)
            throw GitHubError.httpError(statusCode: httpResponse.statusCode, message: message)
        }
    }

    private func extractMessage(from data: Data) -> String? {
        struct ErrorBody: Decodable { let message: String? }
        return (try? JSONDecoder().decode(ErrorBody.self, from: data))?.message
    }

    private func decode<T: Decodable>(_ type: T.Type, from data: Data) throws -> T {
        do {
            return try JSONDecoder().decode(type, from: data)
        } catch {
            throw GitHubError.decodingError(error.localizedDescription)
        }
    }

    private func parseISO(_ string: String?) -> Date? {
        guard let string else { return nil }
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let d = formatter.date(from: string) { return d }
        let fallback = ISO8601DateFormatter()
        return fallback.date(from: string)
    }

    // MARK: - Internal DTOs

    private struct PullRequestDTO: Decodable {
        let number: Int
        let title: String
        let state: String
        let draft: Bool?
        let htmlUrl: String
        let createdAt: String
        let updatedAt: String
        let mergedAt: String?
        let user: UserRef?
        let head: BranchRef?
        let base: BranchRef?

        struct UserRef: Decodable { let login: String }
        struct BranchRef: Decodable { let ref: String }

        enum CodingKeys: String, CodingKey {
            case number, title, state, draft, user, head, base
            case htmlUrl = "html_url"
            case createdAt = "created_at"
            case updatedAt = "updated_at"
            case mergedAt = "merged_at"
        }
    }

    private struct IssueDTO: Decodable {
        let number: Int
        let title: String
        let state: String
        let htmlUrl: String
        let createdAt: String
        let updatedAt: String
        let labels: [LabelDTO]
        let assignees: [UserRef]
        let milestone: MilestoneDTO?
        let pullRequest: PullRequestRef?

        struct LabelDTO: Decodable { let name: String }
        struct UserRef: Decodable { let login: String }
        struct MilestoneDTO: Decodable { let title: String }
        struct PullRequestRef: Decodable {}

        enum CodingKeys: String, CodingKey {
            case number, title, state, labels, assignees, milestone
            case htmlUrl = "html_url"
            case createdAt = "created_at"
            case updatedAt = "updated_at"
            case pullRequest = "pull_request"
        }
    }

    private struct CommitDTO: Decodable {
        let sha: String
        let htmlUrl: String
        let commit: CommitDetailDTO
        let author: AuthorRef?

        struct CommitDetailDTO: Decodable {
            let message: String
            let author: CommitAuthorDTO
        }
        struct CommitAuthorDTO: Decodable {
            let name: String
            let date: String
        }
        struct AuthorRef: Decodable {
            let login: String
        }

        enum CodingKeys: String, CodingKey {
            case sha, commit, author
            case htmlUrl = "html_url"
        }
    }

    private struct WorkflowRunsResponseDTO: Decodable {
        let workflowRuns: [WorkflowRunDTO]

        enum CodingKeys: String, CodingKey {
            case workflowRuns = "workflow_runs"
        }
    }

    private struct WorkflowRunDTO: Decodable {
        let id: Int
        let name: String?
        let displayTitle: String?
        let status: String?
        let conclusion: String?
        let headBranch: String?
        let event: String?
        let runNumber: Int
        let htmlUrl: String
        let createdAt: String?
        let updatedAt: String?

        enum CodingKeys: String, CodingKey {
            case id
            case name
            case displayTitle = "display_title"
            case status
            case conclusion
            case headBranch = "head_branch"
            case event
            case runNumber = "run_number"
            case htmlUrl = "html_url"
            case createdAt = "created_at"
            case updatedAt = "updated_at"
        }
    }
}
