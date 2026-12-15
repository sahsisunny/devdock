import AppKit
import Foundation

public struct ParsedCodeWorkspaceFolder: Identifiable, Equatable, Sendable {
    public let id = UUID()
    public let name: String
    public let path: String
    public let exists: Bool

    public init(name: String, path: String, exists: Bool) {
        self.name = name
        self.path = path
        self.exists = exists
    }
}

public struct ParsedCodeWorkspace: Equatable, Sendable {
    public let name: String
    public let filePath: String
    public let folders: [ParsedCodeWorkspaceFolder]

    public init(name: String, filePath: String, folders: [ParsedCodeWorkspaceFolder]) {
        self.name = name
        self.filePath = filePath
        self.folders = folders
    }
}

public enum IDEWorkspaceError: Error, LocalizedError, Sendable {
    case invalidFile(String)
    case noFoldersInWorkspace

    public var errorDescription: String? {
        switch self {
        case .invalidFile(let msg):
            return "Could not read .code-workspace file: \(msg)"
        case .noFoldersInWorkspace:
            return "This workspace has no configured local project folders to open."
        }
    }
}

public enum IDEWorkspaceService {
    public static func parseCodeWorkspace(at fileURL: URL) throws -> ParsedCodeWorkspace {
        let rawText: String
        do {
            rawText = try String(contentsOf: fileURL, encoding: .utf8)
        } catch {
            throw IDEWorkspaceError.invalidFile(error.localizedDescription)
        }

        // Strip simple // line comments and trailing commas common in VS Code / Cursor / Antigravity workspace files
        let cleaned = stripJSONCommentsAndTrailingCommas(rawText)
        guard let data = cleaned.data(using: .utf8),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let folderDicts = json["folders"] as? [[String: Any]] else {
            throw IDEWorkspaceError.invalidFile("Missing or invalid 'folders' array.")
        }

        let baseDir = fileURL.deletingLastPathComponent()
        let fm = FileManager.default
        var folders: [ParsedCodeWorkspaceFolder] = []

        for entry in folderDicts {
            guard let rawPath = entry["path"] as? String, !rawPath.isEmpty else { continue }
            let resolvedURL: URL
            if rawPath.hasPrefix("/") {
                resolvedURL = URL(fileURLWithPath: rawPath).standardizedFileURL
            } else {
                resolvedURL = baseDir.appendingPathComponent(rawPath).standardizedFileURL
            }
            var isDir: ObjCBool = false
            let exists = fm.fileExists(atPath: resolvedURL.path, isDirectory: &isDir) && isDir.boolValue
            let displayName = (entry["name"] as? String).flatMap { $0.isEmpty ? nil : $0 } ?? resolvedURL.lastPathComponent
            folders.append(ParsedCodeWorkspaceFolder(name: displayName, path: resolvedURL.path, exists: exists))
        }

        let wsName = fileURL.deletingPathExtension().lastPathComponent
        return ParsedCodeWorkspace(name: wsName, filePath: fileURL.path, folders: folders)
    }

    public static func writeCodeWorkspaceFile(
        workspace: Workspace,
        projects: [Project],
        to destinationURL: URL
    ) throws -> URL {
        let validProjects = projects.filter { $0.isDirectoryValid }
        guard !validProjects.isEmpty else {
            throw IDEWorkspaceError.noFoldersInWorkspace
        }

        let folderEntries: [[String: String]] = validProjects.compactMap { project in
            guard let dir = project.directory else { return nil }
            return ["name": project.name, "path": dir]
        }

        let payload: [String: Any] = [
            "folders": folderEntries,
            "settings": [:]
        ]

        let data = try JSONSerialization.data(withJSONObject: payload, options: [.prettyPrinted, .sortedKeys])
        try FileManager.default.createDirectory(at: destinationURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        try data.write(to: destinationURL, options: .atomic)
        return destinationURL
    }

    @MainActor
    public static func openWorkspaceInIDE(
        workspace: Workspace,
        projects: [Project],
        ide: IDEConfiguration
    ) throws -> URL {
        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        let wsDir = appSupport.appendingPathComponent("DevDock/ide-workspaces", isDirectory: true)
        let safeName = workspace.name
            .replacingOccurrences(of: "/", with: "-")
            .replacingOccurrences(of: " ", with: "-")
        let fileURL = wsDir.appendingPathComponent("\(safeName)-\(workspace.id.prefix(8)).code-workspace")
        _ = try writeCodeWorkspaceFile(workspace: workspace, projects: projects, to: fileURL)

        let dummyProject = Project(workspaceId: workspace.id, name: workspace.name, directory: fileURL.path, ideId: ide.id)
        try launchFileOrFolder(fileURL.path, with: ide, fallbackProject: dummyProject)
        return fileURL
    }

    @MainActor
    public static func launchWorkspaceFile(at filePath: String, with ide: IDEConfiguration) throws {
        guard FileManager.default.fileExists(atPath: filePath) else {
            throw IDEWorkspaceError.invalidFile("File not found at \(filePath)")
        }
        let dummyProject = Project(workspaceId: "", name: "", directory: filePath, ideId: ide.id)
        try launchFileOrFolder(filePath, with: ide, fallbackProject: dummyProject)
    }

    @MainActor
    private static func launchFileOrFolder(_ path: String, with ide: IDEConfiguration, fallbackProject: Project) throws {
        let resolvedAppURL: URL? = {
            if let appPath = ide.applicationPath, !appPath.isEmpty, FileManager.default.fileExists(atPath: appPath) {
                return URL(fileURLWithPath: appPath)
            }
            if let bundleId = ide.bundleIdentifier, !bundleId.isEmpty {
                return NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleId)
            }
            return nil
        }()

        if let appURL = resolvedAppURL {
            let isAntigravity = ide.bundleIdentifier == "com.google.antigravity"
                || appURL.lastPathComponent.lowercased().contains("antigravity")
            if isAntigravity, let execURL = Bundle(url: appURL)?.executableURL {
                let process = Process()
                process.executableURL = execURL
                process.arguments = [path]
                process.standardOutput = Pipe()
                process.standardError = Pipe()
                try process.run()
                return
            }

            let process = Process()
            process.executableURL = URL(fileURLWithPath: "/usr/bin/open")
            process.arguments = ["-a", appURL.path, path]
            try process.run()
            process.waitUntilExit()
            if process.terminationStatus == 0 {
                return
            }
        }

        if let cli = ide.cliCommand, !cli.isEmpty {
            let candidatePaths = [
                "\(NSHomeDirectory())/.antigravity/antigravity/bin/\(cli)",
                "/usr/local/bin/\(cli)",
                "/opt/homebrew/bin/\(cli)",
                "/usr/bin/\(cli)"
            ]
            if let executable = candidatePaths.first(where: { FileManager.default.isExecutableFile(atPath: $0) }) {
                let process = Process()
                process.executableURL = URL(fileURLWithPath: executable)
                process.arguments = [path]
                try process.run()
                return
            }
        }

        throw IDELaunchError.ideUnavailable(ide.name)
    }

    private static func stripJSONCommentsAndTrailingCommas(_ input: String) -> String {
        let lines = input.components(separatedBy: .newlines).map { line -> String in
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            if trimmed.hasPrefix("//") { return "" }
            return line
        }
        var joined = lines.joined(separator: "\n")
        // Remove trailing commas before } or ]
        if let regex = try? NSRegularExpression(pattern: ",\\s*([\\]}])", options: []) {
            let range = NSRange(joined.startIndex..<joined.endIndex, in: joined)
            joined = regex.stringByReplacingMatches(in: joined, options: [], range: range, withTemplate: "$1")
        }
        return joined
    }
}
