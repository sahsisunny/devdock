import Foundation

public struct SuggestedDeployment: Identifiable, Equatable, Sendable {
    public let id = UUID()
    public let name: String
    public let environmentType: String
    public let provider: String
    public let url: String
    public let reason: String

    public init(name: String, environmentType: String, provider: String, url: String, reason: String) {
        self.name = name
        self.environmentType = environmentType
        self.provider = provider
        self.url = url
        self.reason = reason
    }
}

public struct SuggestedResourceLink: Identifiable, Equatable, Sendable {
    public let id = UUID()
    public let title: String
    public let url: String
    public let type: ProjectLinkType
    public let description: String
    public let reason: String

    public init(title: String, url: String, type: ProjectLinkType, description: String, reason: String) {
        self.title = title
        self.url = url
        self.type = type
        self.description = description
        self.reason = reason
    }
}

public enum ProjectResourceService {
    public static func inferLinkType(from urlString: String) -> ProjectLinkType {
        let lower = urlString.lowercased()
        if lower.contains("github.com") { return .github }
        if lower.contains("figma.com") { return .figma }
        if lower.contains("swagger") || lower.contains("postman") || lower.contains("insomnia") || lower.contains("/api") { return .api }
        if lower.contains("supabase") || lower.contains("neon.tech") || lower.contains("planetscale") || lower.contains("mongodb.com") || lower.contains("firebase.google.com") { return .database }
        if lower.contains("linear.app") || lower.contains("atlassian.net") || lower.contains("trello.com") || lower.contains("asana.com") { return .projectBoard }
        if lower.contains("docs.") || lower.contains("notion.so") || lower.contains("gitbook") || lower.contains("readme") { return .documentation }
        if lower.contains("staging") || lower.contains("preview") { return .staging }
        return .liveWebsite
    }

    public static func checkDeploymentHealth(urlString: String) async -> DeploymentStatus {
        guard let url = URL(string: urlString),
              let scheme = url.scheme?.lowercased(),
              scheme == "http" || scheme == "https" else {
            return .unknown
        }

        var request = URLRequest(url: url)
        request.httpMethod = "HEAD"
        request.timeoutInterval = 8

        do {
            let (_, response) = try await URLSession.shared.data(for: request)
            if let http = response as? HTTPURLResponse {
                if (200...399).contains(http.statusCode) {
                    return .live
                } else if http.statusCode == 405 {
                    // Some servers disallow HEAD; retry with GET
                    var getReq = URLRequest(url: url)
                    getReq.httpMethod = "GET"
                    getReq.timeoutInterval = 8
                    let (_, getResp) = try await URLSession.shared.data(for: getReq)
                    if let getHttp = getResp as? HTTPURLResponse, (200...399).contains(getHttp.statusCode) {
                        return .live
                    }
                    return .failed
                } else {
                    return .failed
                }
            }
            return .unknown
        } catch {
            return .failed
        }
    }

    public static func suggestDeployments(
        for project: Project,
        category: ProjectCategory?,
        existingDeployments: [DeploymentEnvironment]
    ) -> [SuggestedDeployment] {
        var suggestions: [SuggestedDeployment] = []
        let slug = project.name
            .lowercased()
            .replacingOccurrences(of: " ", with: "-")
            .filter { $0.isLetter || $0.isNumber || $0 == "-" }
        let safeSlug = slug.isEmpty ? "app" : slug

        // 1. Inspect local directory for deployment provider configs
        if let dir = project.directory, !dir.isEmpty {
            let fm = FileManager.default
            let checks: [(file: String, provider: String, url: String, reason: String)] = [
                ("vercel.json", "Vercel", "https://\(safeSlug).vercel.app", "Detected vercel.json"),
                ("netlify.toml", "Netlify", "https://\(safeSlug).netlify.app", "Detected netlify.toml"),
                ("wrangler.toml", "Cloudflare Pages", "https://\(safeSlug).pages.dev", "Detected wrangler.toml"),
                ("wrangler.jsonc", "Cloudflare Pages", "https://\(safeSlug).pages.dev", "Detected wrangler.jsonc"),
                ("firebase.json", "Firebase Hosting", "https://\(safeSlug).web.app", "Detected firebase.json"),
                ("render.yaml", "Render", "https://\(safeSlug).onrender.com", "Detected render.yaml"),
                ("railway.json", "Railway", "https://\(safeSlug).up.railway.app", "Detected railway.json")
            ]
            for check in checks {
                let path = URL(fileURLWithPath: dir).appendingPathComponent(check.file).path
                if fm.fileExists(atPath: path) {
                    suggestions.append(SuggestedDeployment(
                        name: "\(check.provider) Production",
                        environmentType: "Production",
                        provider: check.provider,
                        url: check.url,
                        reason: check.reason
                    ))
                }
            }
        }

        // 2. Category / Project Type defaults if none detected yet
        let catName = category?.name.lowercased() ?? ""
        if suggestions.isEmpty {
            if catName.contains("backend") || catName.contains("api") {
                suggestions.append(SuggestedDeployment(
                    name: "Production API",
                    environmentType: "Production",
                    provider: "Railway",
                    url: "https://api.\(safeSlug).com",
                    reason: "API & Backend template"
                ))
                suggestions.append(SuggestedDeployment(
                    name: "Staging API",
                    environmentType: "Staging",
                    provider: "Render",
                    url: "https://staging-api.\(safeSlug).com",
                    reason: "API & Backend template"
                ))
            } else if catName.contains("web") || catName.contains("full stack") {
                suggestions.append(SuggestedDeployment(
                    name: "Production Web",
                    environmentType: "Production",
                    provider: "Vercel",
                    url: "https://\(safeSlug).vercel.app",
                    reason: "Web / Full Stack template"
                ))
                suggestions.append(SuggestedDeployment(
                    name: "Preview / Staging",
                    environmentType: "Staging",
                    provider: "Vercel",
                    url: "https://staging-\(safeSlug).vercel.app",
                    reason: "Web / Full Stack template"
                ))
            } else if catName.contains("mobile") {
                suggestions.append(SuggestedDeployment(
                    name: "TestFlight / Beta",
                    environmentType: "Staging",
                    provider: "Custom URL",
                    url: "https://testflight.apple.com",
                    reason: "Mobile app distribution"
                ))
            }
        }

        let existingNames = Set(existingDeployments.map { $0.name.lowercased() })
        return suggestions.filter { !existingNames.contains($0.name.lowercased()) }
    }

    public static func suggestResourceLinks(
        for project: Project,
        category: ProjectCategory?,
        repos: [ProjectRepository],
        existingLinks: [ProjectLink]
    ) -> [SuggestedResourceLink] {
        var suggestions: [SuggestedResourceLink] = []
        let existingUrls = Set(existingLinks.map { $0.url.lowercased() })

        // 1. From connected GitHub repositories
        for repo in repos.prefix(2) {
            let base = repo.repositoryUrl.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
            suggestions.append(SuggestedResourceLink(
                title: "\(repo.repositoryName) Actions",
                url: "\(base)/actions",
                type: .github,
                description: "CI/CD workflows on GitHub",
                reason: "Connected repo \(repo.fullName)"
            ))
        }

        // 2. From local directory files
        if let dir = project.directory, !dir.isEmpty {
            let fm = FileManager.default
            if fm.fileExists(atPath: URL(fileURLWithPath: dir).appendingPathComponent("openapi.yaml").path)
                || fm.fileExists(atPath: URL(fileURLWithPath: dir).appendingPathComponent("swagger.json").path) {
                suggestions.append(SuggestedResourceLink(
                    title: "OpenAPI / Swagger Docs",
                    url: "http://localhost:8080/docs",
                    type: .api,
                    description: "Local API specification",
                    reason: "Detected OpenAPI/Swagger spec"
                ))
            }
        }

        // 3. Based on Category / Project Type
        let catName = category?.name.lowercased() ?? ""
        if catName.contains("web") || catName.contains("full stack") || catName.contains("mobile") {
            suggestions.append(SuggestedResourceLink(
                title: "Figma Designs",
                url: "https://www.figma.com",
                type: .figma,
                description: "UI/UX design system & screens",
                reason: "Recommended for \(category?.name ?? "UI") projects"
            ))
        }
        if catName.contains("backend") || catName.contains("api") || catName.contains("full stack") {
            suggestions.append(SuggestedResourceLink(
                title: "Database Console",
                url: "https://supabase.com/dashboard",
                type: .database,
                description: "Database tables & SQL editor",
                reason: "Recommended for \(category?.name ?? "Backend") projects"
            ))
        }

        return suggestions.filter { !existingUrls.contains($0.url.lowercased()) }
    }

    public static func detectProjectIcon(in directory: String) -> String? {
        let fm = FileManager.default
        var isDir: ObjCBool = false
        guard fm.fileExists(atPath: directory, isDirectory: &isDir), isDir.boolValue else { return nil }

        let rootURL = URL(fileURLWithPath: directory, isDirectory: true)
        let directCandidates = [
            "assets/images/icon.png",
            "assets/icon.png",
            "assets/logo.png",
            "assets/adaptive-icon.png",
            "public/apple-touch-icon.png",
            "public/icon.png",
            "public/logo.png",
            "app/icon.png",
            "src/app/icon.png",
            "src-tauri/icons/128x128.png",
            "src-tauri/icons/icon.png",
            "build/icon.png",
            "resources/icon.png",
            "android/app/src/main/res/mipmap-xxxhdpi/ic_launcher.png",
            "android/app/src/main/res/mipmap-xxhdpi/ic_launcher.png",
            "icon.png",
            "logo.png",
            "app-icon.png"
        ]

        for relative in directCandidates {
            let candidateURL = rootURL.appendingPathComponent(relative)
            if fm.fileExists(atPath: candidateURL.path) {
                return candidateURL.path
            }
        }

        // Scan shallowly (max depth 4) for AppIcon.appiconset/*.png (Xcode / iOS / macOS / React Native)
        if let enumerator = fm.enumerator(
            at: rootURL,
            includingPropertiesForKeys: [.isRegularFileKey, .fileSizeKey],
            options: [.skipsHiddenFiles, .skipsPackageDescendants]
        ) {
            var bestIconPath: String?
            var bestSize: Int = 0
            for case let fileURL as URL in enumerator {
                let relPath = fileURL.path.replacingOccurrences(of: rootURL.path, with: "")
                if relPath.contains("node_modules") || relPath.contains(".build") || relPath.contains("Pods") {
                    enumerator.skipDescendants()
                    continue
                }
                if enumerator.level > 5 {
                    enumerator.skipDescendants()
                    continue
                }
                let lower = fileURL.path.lowercased()
                if lower.contains("appicon.appiconset/") && (lower.hasSuffix(".png") || lower.hasSuffix(".icns")) {
                    let size = (try? fileURL.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0
                    if size > bestSize {
                        bestSize = size
                        bestIconPath = fileURL.path
                    }
                }
            }
            if let bestIconPath {
                return bestIconPath
            }
        }

        return nil
    }
}
