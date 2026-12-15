import Foundation

public enum LocalGitService {
    public static func inspect(directory: String) async -> LocalGitStatus {
        await Task.detached(priority: .utility) {
            inspectSync(directory: directory)
        }.value
    }

    public static func inspectSync(directory: String) -> LocalGitStatus {
        var isDir: ObjCBool = false
        guard FileManager.default.fileExists(atPath: directory, isDirectory: &isDir), isDir.boolValue else {
            return LocalGitStatus(isGitRepository: false)
        }

        // Check if directory is inside a git work tree
        let checkResult = runGit(directory: directory, arguments: ["rev-parse", "--is-inside-work-tree"])
        guard checkResult.exitCode == 0, checkResult.stdout.trimmingCharacters(in: .whitespacesAndNewlines) == "true" else {
            return LocalGitStatus(isGitRepository: false)
        }

        // Porcelain v2 status with branch info
        let statusOutput = runGit(directory: directory, arguments: ["status", "--porcelain=v2", "--branch"]).stdout
        var branch: String?
        var ahead = 0
        var behind = 0
        var modified = 0
        var staged = 0
        var untracked = 0

        for line in statusOutput.split(separator: "\n", omittingEmptySubsequences: true) {
            if line.hasPrefix("# branch.head ") {
                let name = String(line.dropFirst("# branch.head ".count))
                branch = name == "(detached)" ? "HEAD (detached)" : name
            } else if line.hasPrefix("# branch.ab ") {
                let parts = line.dropFirst("# branch.ab ".count).split(separator: " ")
                for part in parts {
                    if part.hasPrefix("+"), let val = Int(part.dropFirst()) {
                        ahead = val
                    } else if part.hasPrefix("-"), let val = Int(part.dropFirst()) {
                        behind = val
                    }
                }
            } else if line.hasPrefix("? ") {
                untracked += 1
            } else if line.hasPrefix("1 ") || line.hasPrefix("2 ") {
                let parts = line.split(separator: " ", maxSplits: 2)
                if parts.count >= 2 {
                    let xy = String(parts[1])
                    if xy.count == 2 {
                        let x = xy.first!
                        let y = xy.last!
                        if x != "." { staged += 1 }
                        if y != "." { modified += 1 }
                    }
                }
            }
        }

        // Latest commit
        var commitSha: String?
        var commitMessage: String?
        var commitAuthor: String?
        var commitDate: String?
        let logResult = runGit(directory: directory, arguments: ["log", "-1", "--format=%h%n%s%n%an%n%ar"])
        if logResult.exitCode == 0 {
            let lines = logResult.stdout.split(separator: "\n", omittingEmptySubsequences: false).map(String.init)
            if lines.count >= 4 {
                commitSha = lines[0]
                commitMessage = lines[1]
                commitAuthor = lines[2]
                commitDate = lines[3]
            }
        }

        // Remotes
        var remotes: [String: String] = [:]
        let remoteResult = runGit(directory: directory, arguments: ["remote", "-v"])
        if remoteResult.exitCode == 0 {
            for line in remoteResult.stdout.split(separator: "\n", omittingEmptySubsequences: true) {
                let parts = line.split(whereSeparator: { $0 == "\t" || $0 == " " })
                if parts.count >= 2 {
                    let name = String(parts[0])
                    let url = String(parts[1])
                    if remotes[name] == nil {
                        remotes[name] = url
                    }
                }
            }
        }

        return LocalGitStatus(
            isGitRepository: true,
            currentBranch: branch,
            aheadCount: ahead,
            behindCount: behind,
            modifiedCount: modified,
            stagedCount: staged,
            untrackedCount: untracked,
            latestCommitSha: commitSha,
            latestCommitMessage: commitMessage,
            latestCommitAuthor: commitAuthor,
            latestCommitDate: commitDate,
            remoteUrls: remotes
        )
    }

    public struct DetectedLocalGitHubAccount: Sendable, Equatable {
        public let username: String
        public let source: String
        public let token: String
        public let isActive: Bool
    }

    public static func detectAllLocalGitHubAccounts() -> [DetectedLocalGitHubAccount] {
        var results: [DetectedLocalGitHubAccount] = []
        let ghPaths = ["/opt/homebrew/bin/gh", "/usr/local/bin/gh", "/usr/bin/gh"]

        if let ghPath = ghPaths.first(where: { FileManager.default.isExecutableFile(atPath: $0) }) {
            let statusProc = Process()
            statusProc.executableURL = URL(fileURLWithPath: ghPath)
            statusProc.arguments = ["auth", "status", "--hostname", "github.com"]
            let outPipe = Pipe()
            let errPipe = Pipe()
            statusProc.standardOutput = outPipe
            statusProc.standardError = errPipe

            if (try? statusProc.run()) != nil {
                let outData = outPipe.fileHandleForReading.readDataToEndOfFile()
                let errData = errPipe.fileHandleForReading.readDataToEndOfFile()
                statusProc.waitUntilExit()
                let combined = (String(data: outData, encoding: .utf8) ?? "") + "\n" + (String(data: errData, encoding: .utf8) ?? "")

                var parsedUsers: [(username: String, isActive: Bool)] = []
                let lines = combined.split(separator: "\n", omittingEmptySubsequences: false).map(String.init)
                for (idx, line) in lines.enumerated() {
                    if let range = line.range(of: "account ") {
                        let after = line[range.upperBound...]
                        if let username = after.split(separator: " ").first.map(String.init), !username.isEmpty {
                            let nextLine = idx + 1 < lines.count ? lines[idx + 1] : ""
                            let isActive = nextLine.contains("Active account: true")
                            if !parsedUsers.contains(where: { $0.username == username }) {
                                parsedUsers.append((username, isActive))
                            }
                        }
                    }
                }

                for entry in parsedUsers {
                    let tokenProc = Process()
                    tokenProc.executableURL = URL(fileURLWithPath: ghPath)
                    tokenProc.arguments = ["auth", "token", "--hostname", "github.com", "--user", entry.username]
                    let tokenPipe = Pipe()
                    tokenProc.standardOutput = tokenPipe
                    tokenProc.standardError = Pipe()
                    if (try? tokenProc.run()) != nil {
                        let tokenData = tokenPipe.fileHandleForReading.readDataToEndOfFile()
                        tokenProc.waitUntilExit()
                        if tokenProc.terminationStatus == 0,
                           let token = String(data: tokenData, encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines),
                           !token.isEmpty {
                            results.append(DetectedLocalGitHubAccount(
                                username: entry.username,
                                source: "GitHub CLI (gh)",
                                token: token,
                                isActive: entry.isActive
                            ))
                        }
                    }
                }
            }
        }

        if results.isEmpty, let single = detectLocalGitHubToken() {
            results.append(DetectedLocalGitHubAccount(
                username: "local-git",
                source: single.source,
                token: single.token,
                isActive: true
            ))
        }

        return results
    }

    @discardableResult
    public static func switchActiveGitHubAccount(username: String) -> Bool {
        let ghPaths = ["/opt/homebrew/bin/gh", "/usr/local/bin/gh", "/usr/bin/gh"]
        guard let ghPath = ghPaths.first(where: { FileManager.default.isExecutableFile(atPath: $0) }) else {
            return false
        }
        let process = Process()
        process.executableURL = URL(fileURLWithPath: ghPath)
        process.arguments = ["auth", "switch", "--hostname", "github.com", "--user", username]
        process.standardOutput = Pipe()
        process.standardError = Pipe()
        guard (try? process.run()) != nil else { return false }
        process.waitUntilExit()
        return process.terminationStatus == 0
    }

    public static func detectLocalGitHubToken() -> (source: String, token: String)? {
        let ghPaths = ["/opt/homebrew/bin/gh", "/usr/local/bin/gh", "/usr/bin/gh"]
        if let ghPath = ghPaths.first(where: { FileManager.default.isExecutableFile(atPath: $0) }) {
            let process = Process()
            process.executableURL = URL(fileURLWithPath: ghPath)
            process.arguments = ["auth", "token"]
            let pipe = Pipe()
            process.standardOutput = pipe
            process.standardError = Pipe()
            if (try? process.run()) != nil {
                let data = pipe.fileHandleForReading.readDataToEndOfFile()
                process.waitUntilExit()
                if process.terminationStatus == 0,
                   let token = String(data: data, encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines),
                   !token.isEmpty {
                    return ("GitHub CLI (gh)", token)
                }
            }
        }

        // Fallback: macOS Git Credential Helper (e.g. osxkeychain)
        let gitPaths = ["/usr/bin/git", "/opt/homebrew/bin/git", "/usr/local/bin/git"]
        if let gitPath = gitPaths.first(where: { FileManager.default.isExecutableFile(atPath: $0) }) {
            let process = Process()
            process.executableURL = URL(fileURLWithPath: gitPath)
            process.arguments = ["credential", "fill"]
            let inputPipe = Pipe()
            let outputPipe = Pipe()
            process.standardInput = inputPipe
            process.standardOutput = outputPipe
            process.standardError = Pipe()
            if (try? process.run()) != nil {
                if let inputData = "protocol=https\nhost=github.com\n\n".data(using: .utf8) {
                    inputPipe.fileHandleForWriting.write(inputData)
                    inputPipe.fileHandleForWriting.closeFile()
                }
                let data = outputPipe.fileHandleForReading.readDataToEndOfFile()
                process.waitUntilExit()
                if process.terminationStatus == 0, let output = String(data: data, encoding: .utf8) {
                    for line in output.split(separator: "\n") where line.hasPrefix("password=") {
                        let token = String(line.dropFirst("password=".count)).trimmingCharacters(in: .whitespacesAndNewlines)
                        if !token.isEmpty {
                            return ("Git Credential Helper", token)
                        }
                    }
                }
            }
        }

        return nil
    }

    public static func localGitUserInfo() -> (name: String?, email: String?) {
        let gitPaths = ["/usr/bin/git", "/opt/homebrew/bin/git", "/usr/local/bin/git"]
        guard let gitPath = gitPaths.first(where: { FileManager.default.isExecutableFile(atPath: $0) }) else {
            return (nil, nil)
        }
        func readConfig(_ key: String) -> String? {
            let process = Process()
            process.executableURL = URL(fileURLWithPath: gitPath)
            process.arguments = ["config", "--global", key]
            let pipe = Pipe()
            process.standardOutput = pipe
            process.standardError = Pipe()
            guard (try? process.run()) != nil else { return nil }
            let data = pipe.fileHandleForReading.readDataToEndOfFile()
            process.waitUntilExit()
            guard process.terminationStatus == 0 else { return nil }
            let val = String(data: data, encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines)
            return (val?.isEmpty == false) ? val : nil
        }
        return (readConfig("user.name"), readConfig("user.email"))
    }

    public static func parseGitHubOwnerRepo(from remoteURL: String) -> (owner: String, repo: String)? {
        var cleaned = remoteURL.trimmingCharacters(in: .whitespacesAndNewlines)
        if cleaned.hasSuffix(".git") {
            cleaned = String(cleaned.dropLast(4))
        }

        if let range = cleaned.range(of: "github.com[:/]", options: .regularExpression) {
            let remainder = String(cleaned[range.upperBound...])
            let parts = remainder.split(separator: "/").map(String.init)
            if parts.count >= 2 {
                return (parts[0], parts[1])
            }
        }
        return nil
    }

    private static func runGit(directory: String, arguments: [String]) -> (exitCode: Int32, stdout: String) {
        let gitPaths = ["/usr/bin/git", "/opt/homebrew/bin/git", "/usr/local/bin/git"]
        guard let gitPath = gitPaths.first(where: { FileManager.default.isExecutableFile(atPath: $0) }) else {
            return (-1, "")
        }

        let process = Process()
        process.executableURL = URL(fileURLWithPath: gitPath)
        process.arguments = ["-C", directory] + arguments

        let pipe = Pipe()
        process.standardOutput = pipe
        process.standardError = Pipe()

        do {
            try process.run()
            let data = pipe.fileHandleForReading.readDataToEndOfFile()
            process.waitUntilExit()
            let output = String(data: data, encoding: .utf8) ?? ""
            return (process.terminationStatus, output)
        } catch {
            return (-1, "")
        }
    }
}
