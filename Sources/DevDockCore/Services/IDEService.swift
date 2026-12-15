import AppKit
import Foundation

public enum IDELaunchError: Error, LocalizedError, Sendable {
    case missingDirectory
    case directoryNotFound(String)
    case ideNotConfigured
    case ideUnavailable(String)
    case launchFailed(String)

    public var errorDescription: String? {
        switch self {
        case .missingDirectory:
            return "No local directory is configured for this project. Add a folder in Project Settings first."
        case .directoryNotFound(let path):
            return "The configured directory does not exist at:\n\(path)"
        case .ideNotConfigured:
            return "No preferred IDE is configured for this project. Choose an IDE in Project Settings."
        case .ideUnavailable(let name):
            return "\(name) could not be found on this Mac. Verify its application path or CLI launcher in Settings."
        case .launchFailed(let message):
            return "Failed to launch IDE: \(message)"
        }
    }
}

public enum IDEService {
    public static func defaultBuiltInIDEs() -> [IDEConfiguration] {
        let now = Date()
        return [
            IDEConfiguration(
                id: "builtin-vscode",
                name: "Visual Studio Code",
                applicationPath: firstExistingPath(["/Applications/Visual Studio Code.app", "\(NSHomeDirectory())/Applications/Visual Studio Code.app"]),
                cliCommand: "code",
                bundleIdentifier: "com.microsoft.VSCode",
                iconName: "chevron.left.forwardslash.chevron.right",
                isBuiltIn: true,
                createdAt: now,
                updatedAt: now
            ),
            IDEConfiguration(
                id: "builtin-cursor",
                name: "Cursor",
                applicationPath: firstExistingPath(["/Applications/Cursor.app", "\(NSHomeDirectory())/Applications/Cursor.app"]),
                cliCommand: "cursor",
                bundleIdentifier: "com.todesktop.230313mzl4w4u92",
                iconName: "cursorarrow.rays",
                isBuiltIn: true,
                createdAt: now,
                updatedAt: now
            ),
            IDEConfiguration(
                id: "builtin-antigravity",
                name: "Antigravity",
                applicationPath: firstExistingPath(["/Applications/Antigravity.app", "\(NSHomeDirectory())/Applications/Antigravity.app"]),
                cliCommand: "agy",
                bundleIdentifier: "com.google.antigravity",
                iconName: "sparkles",
                isBuiltIn: true,
                createdAt: now,
                updatedAt: now
            ),
            IDEConfiguration(
                id: "builtin-xcode",
                name: "Xcode",
                applicationPath: firstExistingPath(["/Applications/Xcode.app", "/Applications/Xcode-beta.app"]),
                cliCommand: "xed",
                bundleIdentifier: "com.apple.dt.Xcode",
                iconName: "hammer.fill",
                isBuiltIn: true,
                createdAt: now,
                updatedAt: now
            ),
            IDEConfiguration(
                id: "builtin-zed",
                name: "Zed",
                applicationPath: firstExistingPath(["/Applications/Zed.app", "\(NSHomeDirectory())/Applications/Zed.app"]),
                cliCommand: "zed",
                bundleIdentifier: "dev.zed.Zed",
                iconName: "bolt.fill",
                isBuiltIn: true,
                createdAt: now,
                updatedAt: now
            ),
            IDEConfiguration(
                id: "builtin-webstorm",
                name: "WebStorm",
                applicationPath: firstExistingPath(["/Applications/WebStorm.app", "\(NSHomeDirectory())/Applications/WebStorm.app"]),
                cliCommand: "webstorm",
                bundleIdentifier: "com.jetbrains.WebStorm",
                iconName: "globe",
                isBuiltIn: true,
                createdAt: now,
                updatedAt: now
            ),
            IDEConfiguration(
                id: "builtin-intellij",
                name: "IntelliJ IDEA",
                applicationPath: firstExistingPath([
                    "/Applications/IntelliJ IDEA.app",
                    "/Applications/IntelliJ IDEA CE.app",
                    "\(NSHomeDirectory())/Applications/IntelliJ IDEA.app"
                ]),
                cliCommand: "idea",
                bundleIdentifier: "com.jetbrains.intellij",
                iconName: "cpu.fill",
                isBuiltIn: true,
                createdAt: now,
                updatedAt: now
            ),
            IDEConfiguration(
                id: "builtin-android-studio",
                name: "Android Studio",
                applicationPath: firstExistingPath(["/Applications/Android Studio.app", "\(NSHomeDirectory())/Applications/Android Studio.app"]),
                cliCommand: "studio",
                bundleIdentifier: "com.google.android.studio",
                iconName: "iphone",
                isBuiltIn: true,
                createdAt: now,
                updatedAt: now
            )
        ]
    }

    private static func firstExistingPath(_ candidates: [String]) -> String? {
        candidates.first(where: { FileManager.default.fileExists(atPath: $0) }) ?? candidates.first
    }

    @MainActor
    public static func launchProject(_ project: Project, ide: IDEConfiguration?) throws {
        guard let directory = project.directory, !directory.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            throw IDELaunchError.missingDirectory
        }

        var isDir: ObjCBool = false
        guard FileManager.default.fileExists(atPath: directory, isDirectory: &isDir), isDir.boolValue else {
            throw IDELaunchError.directoryNotFound(directory)
        }

        guard let ide else {
            throw IDELaunchError.ideNotConfigured
        }

        // Prefer launching via native .app bundle using `/usr/bin/open -a <app> <dir>`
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
            let dirURL = URL(fileURLWithPath: directory)

            // Electron apps like Antigravity (without CFBundleDocumentTypes for folders)
            // require passing the directory directly to the bundle executable so a running
            // instance opens the folder via single-instance IPC.
            let isAntigravity = ide.bundleIdentifier == "com.google.antigravity"
                || appURL.lastPathComponent.lowercased().contains("antigravity")
            if isAntigravity, let execURL = Bundle(url: appURL)?.executableURL {
                let process = Process()
                process.executableURL = execURL
                process.arguments = [dirURL.path]
                process.standardOutput = Pipe()
                process.standardError = Pipe()
                do {
                    try process.run()
                    return
                } catch {
                    throw IDELaunchError.launchFailed(error.localizedDescription)
                }
            }

            let config = NSWorkspace.OpenConfiguration()
            config.activates = true

            // Use safe Process `/usr/bin/open` with argument array so spaces and special characters are preserved cleanly
            let process = Process()
            process.executableURL = URL(fileURLWithPath: "/usr/bin/open")
            process.arguments = ["-a", appURL.path, dirURL.path]
            do {
                try process.run()
                process.waitUntilExit()
                if process.terminationStatus == 0 {
                    return
                }
            } catch {
                // Fall through to CLI or NSWorkspace fallback
            }

            NSWorkspace.shared.open([dirURL], withApplicationAt: appURL, configuration: config) { _, _ in }
            return
        }

        // Fallback to CLI executable with safe argument array (no shell interpolation)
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
                process.arguments = [directory]
                do {
                    try process.run()
                    return
                } catch {
                    throw IDELaunchError.launchFailed(error.localizedDescription)
                }
            }
        }

        throw IDELaunchError.ideUnavailable(ide.name)
    }

    @MainActor
    public static func openInFinder(path: String) throws {
        var isDir: ObjCBool = false
        guard FileManager.default.fileExists(atPath: path, isDirectory: &isDir), isDir.boolValue else {
            throw IDELaunchError.directoryNotFound(path)
        }
        NSWorkspace.shared.selectFile(nil, inFileViewerRootedAtPath: path)
    }

    @MainActor
    public static func openInTerminal(path: String) throws {
        var isDir: ObjCBool = false
        guard FileManager.default.fileExists(atPath: path, isDirectory: &isDir), isDir.boolValue else {
            throw IDELaunchError.directoryNotFound(path)
        }
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/open")
        process.arguments = ["-a", "Terminal", path]
        try process.run()
    }

    @MainActor
    public static func createProjectShortcut(
        project: Project,
        ide: IDEConfiguration?,
        gitHubAccount: ConnectedAccount?,
        destinationURL: URL
    ) throws -> URL {
        guard let directory = project.directory, !directory.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            throw IDELaunchError.missingDirectory
        }
        var isDir: ObjCBool = false
        guard FileManager.default.fileExists(atPath: directory, isDirectory: &isDir), isDir.boolValue else {
            throw IDELaunchError.directoryNotFound(directory)
        }
        guard let ide else {
            throw IDELaunchError.ideNotConfigured
        }

        // Build the shell command that switches gh account (if assigned) and opens the IDE
        func shellSingleQuote(_ value: String) -> String {
            "'" + value.replacingOccurrences(of: "'", with: "'\\''") + "'"
        }

        var shellParts: [String] = []
        if let gitHubAccount, gitHubAccount.provider == "github" {
            let ghPaths = ["/opt/homebrew/bin/gh", "/usr/local/bin/gh", "/usr/bin/gh"]
            if let ghPath = ghPaths.first(where: { FileManager.default.isExecutableFile(atPath: $0) }) {
                shellParts.append("\(shellSingleQuote(ghPath)) auth switch --hostname github.com --user \(shellSingleQuote(gitHubAccount.accountName)) >/dev/null 2>&1 || true")
            }
        }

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
                shellParts.append("\(shellSingleQuote(execURL.path)) \(shellSingleQuote(directory)) >/dev/null 2>&1 &")
            } else {
                shellParts.append("/usr/bin/open -a \(shellSingleQuote(appURL.path)) \(shellSingleQuote(directory))")
            }
        } else if let cli = ide.cliCommand, !cli.isEmpty {
            let candidatePaths = [
                "\(NSHomeDirectory())/.antigravity/antigravity/bin/\(cli)",
                "/usr/local/bin/\(cli)",
                "/opt/homebrew/bin/\(cli)",
                "/usr/bin/\(cli)"
            ]
            guard let executable = candidatePaths.first(where: { FileManager.default.isExecutableFile(atPath: $0) }) else {
                throw IDELaunchError.ideUnavailable(ide.name)
            }
            shellParts.append("\(shellSingleQuote(executable)) \(shellSingleQuote(directory)) >/dev/null 2>&1 &")
        } else {
            throw IDELaunchError.ideUnavailable(ide.name)
        }

        let fullShell = shellParts.joined(separator: "; ")
        let escapedForAppleScript = fullShell
            .replacingOccurrences(of: "\\", with: "\\\\")
            .replacingOccurrences(of: "\"", with: "\\\"")
        let appleScript = "do shell script \"\(escapedForAppleScript)\""

        let finalURL = destinationURL.pathExtension.lowercased() == "app"
            ? destinationURL
            : destinationURL.appendingPathExtension("app")

        if FileManager.default.fileExists(atPath: finalURL.path) {
            try FileManager.default.removeItem(at: finalURL)
        }

        let compileProcess = Process()
        compileProcess.executableURL = URL(fileURLWithPath: "/usr/bin/osacompile")
        compileProcess.arguments = ["-o", finalURL.path, "-e", appleScript]
        let errPipe = Pipe()
        compileProcess.standardError = errPipe
        try compileProcess.run()
        compileProcess.waitUntilExit()

        guard compileProcess.terminationStatus == 0 else {
            let errData = errPipe.fileHandleForReading.readDataToEndOfFile()
            let errMsg = String(data: errData, encoding: .utf8) ?? "osacompile failed"
            throw IDELaunchError.launchFailed(errMsg)
        }

        // Apply project's custom icon (or IDE icon) to the .app shortcut
        if project.icon.hasPrefix("/"), let img = NSImage(contentsOfFile: project.icon) {
            NSWorkspace.shared.setIcon(img, forFile: finalURL.path, options: [])
        } else if let appURL = resolvedAppURL {
            let ideImg = NSWorkspace.shared.icon(forFile: appURL.path)
            NSWorkspace.shared.setIcon(ideImg, forFile: finalURL.path, options: [])
        }

        return finalURL
    }
}
