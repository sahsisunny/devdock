import Foundation

public struct SafeGitCommit: Codable, Equatable, Sendable {
    public let hash: String
    public let subject: String
    public let author: String
    public let date: String

    public init(hash: String, subject: String, author: String, date: String) {
        self.hash = hash
        self.subject = subject
        self.author = author
        self.date = date
    }
}

public struct SafeGitInfo: Codable, Equatable, Sendable {
    public let branch: String?
    public let isDirty: Bool
    public let ahead: Int?
    public let behind: Int?
    public let remote: String?
    public let lastCommit: SafeGitCommit?
    public let redacted: Bool

    public init(
        branch: String?,
        isDirty: Bool,
        ahead: Int? = nil,
        behind: Int? = nil,
        remote: String? = nil,
        lastCommit: SafeGitCommit? = nil,
        redacted: Bool = false
    ) {
        self.branch = branch
        self.isDirty = isDirty
        self.ahead = ahead
        self.behind = behind
        self.remote = remote
        self.lastCommit = lastCommit
        self.redacted = redacted
    }
}

public struct SafeGitResult: Codable, Equatable, Sendable {
    public let git: SafeGitInfo?
    public let reason: String?

    public init(git: SafeGitInfo?, reason: String? = nil) {
        self.git = git
        self.reason = reason
    }
}

public enum SafeGitInspector {
    public static let perCommandTimeoutSeconds: TimeInterval = 3.0
    public static let overallTimeoutSeconds: TimeInterval = 6.0
    public static let maxOutputBytes: Int = 256 * 1024

    private static let gitCandidates = [
        "/usr/bin/git",
        "/opt/homebrew/bin/git",
        "/usr/local/bin/git"
    ]

    public static func inspect(
        directory: String?,
        perCommandTimeout: TimeInterval = perCommandTimeoutSeconds,
        overallTimeout: TimeInterval = overallTimeoutSeconds
    ) -> SafeGitResult {
        guard let directory, !directory.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            return SafeGitResult(git: nil, reason: "no project directory configured")
        }

        var isDir: ObjCBool = false
        guard FileManager.default.fileExists(atPath: directory, isDirectory: &isDir), isDir.boolValue else {
            return SafeGitResult(git: nil, reason: "directory not found")
        }

        guard let gitPath = gitCandidates.first(where: { FileManager.default.isExecutableFile(atPath: $0) }) else {
            return SafeGitResult(git: nil, reason: "git executable unavailable")
        }

        let deadline = Date().addingTimeInterval(overallTimeout)

        func remainingTimeout() -> TimeInterval? {
            let left = deadline.timeIntervalSinceNow
            guard left > 0.05 else { return nil }
            return min(perCommandTimeout, left)
        }

        guard let t1 = remainingTimeout() else {
            return SafeGitResult(git: nil, reason: "git inspection timed out")
        }
        let check = runGit(
            gitPath: gitPath,
            directory: directory,
            subcommand: ["rev-parse", "--is-inside-work-tree"],
            timeout: t1
        )
        if check.timedOut {
            return SafeGitResult(git: nil, reason: "git inspection timed out")
        }
        guard check.exitCode == 0,
              check.stdout.trimmingCharacters(in: .whitespacesAndNewlines) == "true" else {
            return SafeGitResult(git: nil, reason: "not a git repository")
        }

        var didRedact = false

        // 1) Branch + dirty state + ahead/behind
        guard let t2 = remainingTimeout() else {
            return SafeGitResult(git: nil, reason: "git inspection timed out")
        }
        let statusRes = runGit(
            gitPath: gitPath,
            directory: directory,
            subcommand: ["status", "--porcelain=v2", "--branch"],
            timeout: t2
        )
        if statusRes.timedOut {
            return SafeGitResult(git: nil, reason: "git inspection timed out")
        }

        var branch: String?
        var ahead: Int?
        var behind: Int?
        var isDirty = false

        if statusRes.exitCode == 0 {
            for rawLine in statusRes.stdout.split(separator: "\n", omittingEmptySubsequences: true) {
                let line = String(rawLine)
                if line.hasPrefix("# branch.head ") {
                    let rawBranch = String(line.dropFirst("# branch.head ".count))
                    let cleaned = Redactor.redact(rawBranch == "(detached)" ? "HEAD (detached)" : rawBranch)
                    branch = cleaned.text
                    didRedact = didRedact || cleaned.redacted
                } else if line.hasPrefix("# branch.ab ") {
                    let parts = line.dropFirst("# branch.ab ".count).split(separator: " ")
                    for part in parts {
                        if part.hasPrefix("+"), let val = Int(part.dropFirst()) {
                            ahead = val
                        } else if part.hasPrefix("-"), let val = Int(part.dropFirst()) {
                            behind = val
                        }
                    }
                } else if !line.hasPrefix("# ") {
                    isDirty = true
                }
            }
        }

        // 2) Latest commit with ISO-8601 author date (%aI)
        var lastCommit: SafeGitCommit?
        if let t3 = remainingTimeout() {
            let logRes = runGit(
                gitPath: gitPath,
                directory: directory,
                subcommand: ["log", "-1", "--format=%h%x1f%s%x1f%an%x1f%aI"],
                timeout: t3
            )
            if !logRes.timedOut && logRes.exitCode == 0 {
                let trimmed = logRes.stdout.trimmingCharacters(in: .newlines)
                let fields = trimmed.components(separatedBy: "\u{1f}")
                if fields.count >= 4 {
                    let hash = fields[0]
                    let subjectRed = Redactor.redact(fields[1])
                    let authorRed = Redactor.redact(fields[2])
                    let dateStr = fields[3]
                    didRedact = didRedact || subjectRed.redacted || authorRed.redacted
                    lastCommit = SafeGitCommit(
                        hash: hash,
                        subject: subjectRed.text,
                        author: authorRed.text,
                        date: dateStr
                    )
                }
            }
        }

        // 3) Remote origin URL with embedded credentials stripped
        var remote: String?
        if let t4 = remainingTimeout() {
            let remoteRes = runGit(
                gitPath: gitPath,
                directory: directory,
                subcommand: ["config", "--get", "remote.origin.url"],
                timeout: t4
            )
            if !remoteRes.timedOut && remoteRes.exitCode == 0 {
                let rawRemote = remoteRes.stdout.trimmingCharacters(in: .whitespacesAndNewlines)
                if !rawRemote.isEmpty {
                    let stripped = Redactor.stripURLCredentials(rawRemote)
                    remote = stripped.text
                    didRedact = didRedact || stripped.redacted
                }
            }
        }

        return SafeGitResult(
            git: SafeGitInfo(
                branch: branch,
                isDirty: isDirty,
                ahead: ahead,
                behind: behind,
                remote: remote,
                lastCommit: lastCommit,
                redacted: didRedact
            ),
            reason: nil
        )
    }

    private struct CommandOutput: Sendable {
        let exitCode: Int32
        let stdout: String
        let timedOut: Bool
    }

    private static func runGit(
        gitPath: String,
        directory: String,
        subcommand: [String],
        timeout: TimeInterval
    ) -> CommandOutput {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: gitPath)
        process.arguments = [
            "--no-optional-locks",
            "-c", "core.fsmonitor=false",
            "-C", directory
        ] + subcommand

        var env = ProcessInfo.processInfo.environment
        env["GIT_TERMINAL_PROMPT"] = "0"
        env["GIT_OPTIONAL_LOCKS"] = "0"
        process.environment = env

        let outPipe = Pipe()
        process.standardOutput = outPipe
        process.standardError = Pipe()
        process.standardInput = Pipe()

        let buffer = CappedDataBuffer(maxBytes: maxOutputBytes)
        let readGroup = DispatchGroup()
        readGroup.enter()
        let readHandle = outPipe.fileHandleForReading

        DispatchQueue.global(qos: .utility).async {
            defer { readGroup.leave() }
            while true {
                let chunk = readHandle.availableData
                if chunk.isEmpty { break }
                buffer.append(chunk)
            }
        }

        let exited = DispatchSemaphore(value: 0)
        process.terminationHandler = { _ in
            exited.signal()
        }

        do {
            try process.run()
        } catch {
            try? readHandle.close()
            _ = readGroup.wait(timeout: .now() + 0.5)
            return CommandOutput(exitCode: -1, stdout: "", timedOut: false)
        }

        let waitResult = exited.wait(timeout: .now() + timeout)
        if waitResult == .timedOut {
            process.terminate()
            if exited.wait(timeout: .now() + 0.5) == .timedOut {
                kill(process.processIdentifier, SIGKILL)
                _ = exited.wait(timeout: .now() + 0.5)
            }
            try? readHandle.close()
            _ = readGroup.wait(timeout: .now() + 0.5)
            return CommandOutput(exitCode: -1, stdout: "", timedOut: true)
        }

        _ = readGroup.wait(timeout: .now() + 1.0)
        let output = String(decoding: buffer.snapshot(), as: UTF8.self)
        return CommandOutput(exitCode: process.terminationStatus, stdout: output, timedOut: false)
    }
}

private final class CappedDataBuffer: @unchecked Sendable {
    private let lock = NSLock()
    private let maxBytes: Int
    private var data = Data()

    init(maxBytes: Int) {
        self.maxBytes = maxBytes
    }

    func append(_ chunk: Data) {
        lock.lock()
        defer { lock.unlock() }
        let remaining = maxBytes - data.count
        guard remaining > 0 else { return }
        if chunk.count <= remaining {
            data.append(chunk)
        } else {
            data.append(chunk.prefix(remaining))
        }
    }

    func snapshot() -> Data {
        lock.lock()
        defer { lock.unlock() }
        return data
    }
}
