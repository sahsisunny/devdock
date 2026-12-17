import Foundation

public struct SuggestedDeployment: Identifiable, Equatable, Sendable {
    public let id = UUID()
    public let name: String
    public let environmentType: String
    public let provider: String
    public let url: String
    public let reason: String
    public let needsUserURL: Bool

    public init(
        name: String,
        environmentType: String,
        provider: String,
        url: String,
        reason: String,
        needsUserURL: Bool = false
    ) {
        self.name = name
        self.environmentType = environmentType
        self.provider = provider
        self.url = url
        self.reason = reason
        self.needsUserURL = needsUserURL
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

    public static func detectLocalWorkflowFiles(in directory: String?) -> [String] {
        guard let directory, !directory.isEmpty else { return [] }
        let workflowsDir = URL(fileURLWithPath: directory).appendingPathComponent(".github/workflows", isDirectory: true)
        guard let items = try? FileManager.default.contentsOfDirectory(atPath: workflowsDir.path) else {
            return []
        }
        return items
            .filter { $0.hasSuffix(".yml") || $0.hasSuffix(".yaml") }
            .sorted()
    }

    public static func suggestDeployments(
        for project: Project,
        category: ProjectCategory?,
        repos: [ProjectRepository] = [],
        existingDeployments: [DeploymentEnvironment]
    ) -> [SuggestedDeployment] {
        var suggestions: [SuggestedDeployment] = []
        let slug = project.name
            .lowercased()
            .replacingOccurrences(of: " ", with: "-")
            .filter { $0.isLetter || $0.isNumber || $0 == "-" }
        let safeSlug = slug.isEmpty ? "app" : slug
        let packageSlug = safeSlug.replacingOccurrences(of: "-", with: "")
        var hasDetectedHosting = false
        var hasDetectedDistribution = false

        // 1. Connected GitHub repository Actions & Releases
        let primaryRepo = repos.first(where: { $0.isPrimary }) ?? repos.first
        if let primaryRepo {
            let repoBase = primaryRepo.repositoryUrl.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
            suggestions.append(SuggestedDeployment(
                name: "GitHub Actions",
                environmentType: "CI/CD",
                provider: "GitHub Actions",
                url: "\(repoBase)/actions",
                reason: "Workflows in \(primaryRepo.fullName)",
                needsUserURL: false
            ))
            suggestions.append(SuggestedDeployment(
                name: "GitHub Releases",
                environmentType: "Distribution",
                provider: "GitHub Releases",
                url: "\(repoBase)/releases",
                reason: "Releases in \(primaryRepo.fullName)",
                needsUserURL: false
            ))
            hasDetectedDistribution = true
        }

        // 2. Inspect local directory for real URLs, workflows, hosting configs, and platform targets
        if let dir = project.directory, !dir.isEmpty {
            let fm = FileManager.default
            let dirURL = URL(fileURLWithPath: dir)

            // 2a. Inspect .github/workflows/*.yml contents for deploy signals
            let workflowFiles = detectLocalWorkflowFiles(in: dir)
            var workflowBlob = ""
            for wf in workflowFiles.prefix(8) {
                let wfURL = dirURL.appendingPathComponent(".github/workflows/\(wf)")
                if let text = readLimitedUTF8(at: wfURL, maxBytes: 8192) {
                    workflowBlob += "\n" + text.lowercased()
                }
            }

            if !workflowFiles.isEmpty {
                if workflowBlob.contains("deploy-pages") || workflowBlob.contains("github-pages") {
                    let pagesURL: String
                    if let primaryRepo {
                        pagesURL = "https://\(primaryRepo.owner.lowercased()).github.io/\(primaryRepo.repositoryName)"
                    } else {
                        pagesURL = "https://\(safeSlug).github.io"
                    }
                    suggestions.append(SuggestedDeployment(
                        name: "GitHub Pages",
                        environmentType: "Production",
                        provider: "Deployed URL",
                        url: pagesURL,
                        reason: "Detected GitHub Pages workflow",
                        needsUserURL: primaryRepo == nil
                    ))
                    hasDetectedHosting = true
                }
                if workflowBlob.contains("upload-google-play") || workflowBlob.contains("fastlane supply") {
                    suggestions.append(SuggestedDeployment(
                        name: "Google Play Store",
                        environmentType: "Play Store",
                        provider: "Google Play Store",
                        url: "https://play.google.com/store/apps/details?id=com.example.\(packageSlug)",
                        reason: "Detected Play Store deploy workflow",
                        needsUserURL: true
                    ))
                    hasDetectedDistribution = true
                }
                if workflowBlob.contains("upload-testflight") || workflowBlob.contains("pilot") {
                    suggestions.append(SuggestedDeployment(
                        name: "TestFlight Beta",
                        environmentType: "Preview",
                        provider: "TestFlight",
                        url: "https://testflight.apple.com",
                        reason: "Detected TestFlight workflow",
                        needsUserURL: true
                    ))
                    hasDetectedDistribution = true
                }
            }

            // 2b. Extract real URL from CNAME
            if let cname = readLimitedUTF8(at: dirURL.appendingPathComponent("CNAME"), maxBytes: 512)?
                .trimmingCharacters(in: .whitespacesAndNewlines)
                .components(separatedBy: .newlines).first?
                .trimmingCharacters(in: .whitespacesAndNewlines),
               !cname.isEmpty, !cname.contains(" ") {
                let domainURL = cname.hasPrefix("http") ? cname : "https://\(cname)"
                suggestions.append(SuggestedDeployment(
                    name: "Custom Domain",
                    environmentType: "Production",
                    provider: "Deployed URL",
                    url: domainURL,
                    reason: "Extracted from CNAME",
                    needsUserURL: false
                ))
                hasDetectedHosting = true
            }

            // 2c. Extract real homepage / npm package from package.json & web/package.json
            for pkgRel in ["package.json", "web/package.json"] {
                let pkgURL = dirURL.appendingPathComponent(pkgRel)
                if let jsonObj = readJSONDictionary(at: pkgURL) {
                    if let homepage = jsonObj["homepage"] as? String,
                       let parsed = URL(string: homepage),
                       parsed.scheme?.hasPrefix("http") == true,
                       !(parsed.host?.contains("github.com") ?? false) {
                        suggestions.append(SuggestedDeployment(
                            name: pkgRel.hasPrefix("web/") ? "Web Landing Page" : "Live Website",
                            environmentType: "Production",
                            provider: "Deployed URL",
                            url: homepage,
                            reason: "Extracted homepage from \(pkgRel)",
                            needsUserURL: false
                        ))
                        hasDetectedHosting = true
                    }
                    if pkgRel == "package.json",
                       (jsonObj["private"] as? Bool) != true,
                       let pkgName = jsonObj["name"] as? String,
                       !pkgName.isEmpty,
                       !fm.fileExists(atPath: dirURL.appendingPathComponent("Package.swift").path) {
                        suggestions.append(SuggestedDeployment(
                            name: "npm Package",
                            environmentType: "Distribution",
                            provider: "Custom URL",
                            url: "https://www.npmjs.com/package/\(pkgName)",
                            reason: "Public package '\(pkgName)'",
                            needsUserURL: false
                        ))
                        hasDetectedDistribution = true
                    }
                }
            }

            // 2d. Fly.io (fly.toml), Firebase (.firebaserc / firebase.json), Cloudflare (wrangler.toml)
            if let flyText = readLimitedUTF8(at: dirURL.appendingPathComponent("fly.toml"), maxBytes: 4096) {
                let appName = extractTOMLOrYAMLValue(key: "app", in: flyText) ?? safeSlug
                suggestions.append(SuggestedDeployment(
                    name: "Fly.io Production",
                    environmentType: "Production",
                    provider: "Deployed URL",
                    url: "https://\(appName).fly.dev",
                    reason: "Detected fly.toml (\(appName))",
                    needsUserURL: true
                ))
                hasDetectedHosting = true
            }

            if let firebaseRC = readJSONDictionary(at: dirURL.appendingPathComponent(".firebaserc")),
               let projects = firebaseRC["projects"] as? [String: Any],
               let defaultId = projects["default"] as? String, !defaultId.isEmpty {
                suggestions.append(SuggestedDeployment(
                    name: "Firebase Hosting",
                    environmentType: "Production",
                    provider: "Firebase Hosting",
                    url: "https://\(defaultId).web.app",
                    reason: "Firebase project '\(defaultId)'",
                    needsUserURL: false
                ))
                hasDetectedHosting = true
            } else if fm.fileExists(atPath: dirURL.appendingPathComponent("firebase.json").path) {
                suggestions.append(SuggestedDeployment(
                    name: "Firebase Hosting",
                    environmentType: "Production",
                    provider: "Firebase Hosting",
                    url: "https://\(safeSlug).web.app",
                    reason: "Detected firebase.json",
                    needsUserURL: true
                ))
                hasDetectedHosting = true
            }

            for wranglerRel in ["wrangler.toml", "wrangler.jsonc"] {
                let wranglerURL = dirURL.appendingPathComponent(wranglerRel)
                if let text = readLimitedUTF8(at: wranglerURL, maxBytes: 4096) {
                    let workerName = extractTOMLOrYAMLValue(key: "name", in: text) ?? safeSlug
                    suggestions.append(SuggestedDeployment(
                        name: "Cloudflare Pages",
                        environmentType: "Production",
                        provider: "Cloudflare Pages",
                        url: "https://\(workerName).pages.dev",
                        reason: "Detected \(wranglerRel) (\(workerName))",
                        needsUserURL: true
                    ))
                    hasDetectedHosting = true
                    break
                }
            }

            // 2e. Vercel, Netlify, Render, Railway configs (root + web/)
            let hostingChecks: [(path: String, name: String, provider: String, url: String, reason: String)] = [
                ("vercel.json", "Vercel Production", "Vercel", "https://\(safeSlug).vercel.app", "Detected vercel.json"),
                ("web/vercel.json", "Vercel Web App", "Vercel", "https://\(safeSlug).vercel.app", "Detected web/vercel.json"),
                ("netlify.toml", "Netlify Production", "Netlify", "https://\(safeSlug).netlify.app", "Detected netlify.toml"),
                ("web/netlify.toml", "Netlify Web Site", "Netlify", "https://\(safeSlug).netlify.app", "Detected web/netlify.toml"),
                ("render.yaml", "Render Production", "Render", "https://\(safeSlug).onrender.com", "Detected render.yaml"),
                ("railway.json", "Railway Production", "Railway", "https://\(safeSlug).up.railway.app", "Detected railway.json")
            ]
            for check in hostingChecks {
                if fm.fileExists(atPath: dirURL.appendingPathComponent(check.path).path) {
                    suggestions.append(SuggestedDeployment(
                        name: check.name,
                        environmentType: "Production",
                        provider: check.provider,
                        url: check.url,
                        reason: check.reason,
                        needsUserURL: true
                    ))
                    hasDetectedHosting = true
                }
            }

            // 2f. Android / Google Play Store detection with real applicationId parsing
            let androidPackageId = detectAndroidPackageId(in: dirURL)
            let hasAndroid = androidPackageId != nil
                || fm.fileExists(atPath: dirURL.appendingPathComponent("android").path)
                || fm.fileExists(atPath: dirURL.appendingPathComponent("app/build.gradle").path)
                || fm.fileExists(atPath: dirURL.appendingPathComponent("app/build.gradle.kts").path)
                || fm.fileExists(atPath: dirURL.appendingPathComponent("eas.json").path)
            if hasAndroid {
                let realID = androidPackageId ?? "com.example.\(packageSlug)"
                suggestions.append(SuggestedDeployment(
                    name: "Google Play Store",
                    environmentType: "Play Store",
                    provider: "Google Play Store",
                    url: "https://play.google.com/store/apps/details?id=\(realID)",
                    reason: androidPackageId != nil ? "Android ID: \(realID)" : "Detected Android project",
                    needsUserURL: androidPackageId == nil
                ))
                hasDetectedDistribution = true
            }

            // 2g. Apple Platform Detection: differentiate iOS vs macOS Desktop
            let rootFiles = (try? fm.contentsOfDirectory(atPath: dir)) ?? []
            let hasXcodeProj = rootFiles.contains(where: { $0.hasSuffix(".xcodeproj") || $0.hasSuffix(".xcworkspace") })
            let hasIOSFolder = fm.fileExists(atPath: dirURL.appendingPathComponent("ios").path)
            let hasPodfile = fm.fileExists(atPath: dirURL.appendingPathComponent("Podfile").path)
            let packageSwiftText = readLimitedUTF8(at: dirURL.appendingPathComponent("Package.swift"), maxBytes: 4096) ?? ""
            let hasElectronDesktop = fm.fileExists(atPath: dirURL.appendingPathComponent("electron/electron-builder.yml").path)
                || fm.fileExists(atPath: dirURL.appendingPathComponent("electron-builder.yml").path)
            let hasMacDMGScript = fm.fileExists(atPath: dirURL.appendingPathComponent("scripts/package-dmg.sh").path)
                || fm.fileExists(atPath: dirURL.appendingPathComponent("scripts/build-app.sh").path)

            let isExplicitMacOnly = (packageSwiftText.contains(".macOS(") && !packageSwiftText.contains(".iOS("))
                || hasMacDMGScript
                || hasElectronDesktop
            let isIOSApp = hasIOSFolder || hasPodfile || packageSwiftText.contains(".iOS(")

            if isIOSApp {
                let iosBundleId = detectAppleBundleId(in: dirURL)
                suggestions.append(SuggestedDeployment(
                    name: "App Store",
                    environmentType: "App Store",
                    provider: "App Store",
                    url: "https://apps.apple.com/app/\(safeSlug)",
                    reason: iosBundleId.map { "iOS app (\($0))" } ?? "Detected iOS project",
                    needsUserURL: true
                ))
                suggestions.append(SuggestedDeployment(
                    name: "TestFlight Beta",
                    environmentType: "Preview",
                    provider: "TestFlight",
                    url: "https://testflight.apple.com",
                    reason: "iOS beta testing",
                    needsUserURL: true
                ))
                hasDetectedDistribution = true
            } else if isExplicitMacOnly || hasXcodeProj {
                let macBundleId = detectAppleBundleId(in: dirURL)
                if hasElectronDesktop || hasMacDMGScript || macBundleId != nil {
                    suggestions.append(SuggestedDeployment(
                        name: "Mac App Store",
                        environmentType: "App Store",
                        provider: "Mac App Store",
                        url: "https://apps.apple.com/app/\(safeSlug)",
                        reason: macBundleId.map { "macOS app (\($0))" } ?? "macOS desktop listing",
                        needsUserURL: true
                    ))
                    hasDetectedDistribution = true
                }
            }
        }

        // 3. Category fallback ONLY when concrete signals weren't already detected
        let catName = category?.name.lowercased() ?? ""
        if !hasDetectedHosting && !hasDetectedDistribution {
            if catName.contains("mobile") {
                suggestions.append(SuggestedDeployment(
                    name: "Google Play Store",
                    environmentType: "Play Store",
                    provider: "Google Play Store",
                    url: "https://play.google.com/store/apps/details?id=com.example.\(packageSlug)",
                    reason: "Mobile app store listing",
                    needsUserURL: true
                ))
                suggestions.append(SuggestedDeployment(
                    name: "App Store",
                    environmentType: "App Store",
                    provider: "App Store",
                    url: "https://apps.apple.com/app/\(safeSlug)",
                    reason: "iOS App Store listing",
                    needsUserURL: true
                ))
            } else if catName.contains("backend") || catName.contains("api") {
                suggestions.append(SuggestedDeployment(
                    name: "Production API",
                    environmentType: "Production",
                    provider: "Deployed URL",
                    url: "https://api.\(safeSlug).com",
                    reason: "API & Backend template",
                    needsUserURL: true
                ))
                suggestions.append(SuggestedDeployment(
                    name: "Staging API",
                    environmentType: "Staging",
                    provider: "Deployed URL",
                    url: "https://staging-api.\(safeSlug).com",
                    reason: "API & Backend template",
                    needsUserURL: true
                ))
            } else if catName.contains("web") || catName.contains("full stack") || catName.contains("frontend") {
                suggestions.append(SuggestedDeployment(
                    name: "Live Deployed URL",
                    environmentType: "Production",
                    provider: "Deployed URL",
                    url: "https://\(safeSlug).com",
                    reason: "Web production URL",
                    needsUserURL: true
                ))
            } else if !catName.contains("desktop") {
                suggestions.append(SuggestedDeployment(
                    name: "Deployed URL",
                    environmentType: "Production",
                    provider: "Deployed URL",
                    url: "https://\(safeSlug).com",
                    reason: "Live website or docs URL",
                    needsUserURL: true
                ))
            }
        }

        let existingKeys = Set(existingDeployments.map { "\($0.name.lowercased())::\($0.provider.lowercased())" })
        var seen = Set<String>()
        return suggestions.filter { item in
            let key = "\(item.name.lowercased())::\(item.provider.lowercased())"
            guard !existingKeys.contains(key), !seen.contains(key) else { return false }
            seen.insert(key)
            return true
        }
    }

    private static func readLimitedUTF8(at url: URL, maxBytes: Int) -> String? {
        guard let handle = try? FileHandle(forReadingFrom: url) else { return nil }
        defer { try? handle.close() }
        guard let data = try? handle.read(upToCount: maxBytes) else { return nil }
        return String(data: data, encoding: .utf8)
    }

    private static func readJSONDictionary(at url: URL) -> [String: Any]? {
        guard let data = try? Data(contentsOf: url),
              let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            return nil
        }
        return obj
    }

    private static func extractTOMLOrYAMLValue(key: String, in text: String) -> String? {
        for rawLine in text.components(separatedBy: .newlines) {
            let line = rawLine.trimmingCharacters(in: .whitespaces)
            guard !line.hasPrefix("#") else { continue }
            for sep in ["=", ":"] {
                let parts = line.components(separatedBy: sep)
                if parts.count >= 2,
                   parts[0].trimmingCharacters(in: .whitespaces) == key {
                    let val = parts.dropFirst().joined(separator: sep)
                        .trimmingCharacters(in: .whitespaces)
                        .trimmingCharacters(in: CharacterSet(charactersIn: "\"'"))
                    if !val.isEmpty { return val }
                }
            }
        }
        return nil
    }

    private static func detectAndroidPackageId(in dirURL: URL) -> String? {
        let gradleCandidates = [
            "android/app/build.gradle.kts",
            "android/app/build.gradle",
            "app/build.gradle.kts",
            "app/build.gradle"
        ]
        for rel in gradleCandidates {
            if let text = readLimitedUTF8(at: dirURL.appendingPathComponent(rel), maxBytes: 16384) {
                for line in text.components(separatedBy: .newlines) {
                    let trimmed = line.trimmingCharacters(in: .whitespaces)
                    if trimmed.hasPrefix("applicationId") {
                        let cleaned = trimmed
                            .replacingOccurrences(of: "applicationId", with: "")
                            .replacingOccurrences(of: "=", with: "")
                            .trimmingCharacters(in: .whitespaces)
                            .trimmingCharacters(in: CharacterSet(charactersIn: "\"'"))
                        if cleaned.contains("."), !cleaned.contains("$") {
                            return cleaned
                        }
                    }
                }
            }
        }
        if let appJSON = readJSONDictionary(at: dirURL.appendingPathComponent("app.json")) {
            let root = (appJSON["expo"] as? [String: Any]) ?? appJSON
            if let android = root["android"] as? [String: Any],
               let pkg = android["package"] as? String, !pkg.isEmpty {
                return pkg
            }
        }
        return nil
    }

    private static func detectAppleBundleId(in dirURL: URL) -> String? {
        let plistCandidates = ["Resources/Info.plist", "Info.plist"]
        for rel in plistCandidates {
            let url = dirURL.appendingPathComponent(rel)
            if let data = try? Data(contentsOf: url),
               let plist = try? PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any],
               let bid = plist["CFBundleIdentifier"] as? String,
               !bid.isEmpty, !bid.contains("$(") {
                return bid
            }
        }
        if let appJSON = readJSONDictionary(at: dirURL.appendingPathComponent("app.json")) {
            let root = (appJSON["expo"] as? [String: Any]) ?? appJSON
            if let ios = root["ios"] as? [String: Any],
               let bid = ios["bundleIdentifier"] as? String, !bid.isEmpty {
                return bid
            }
        }
        return nil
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
