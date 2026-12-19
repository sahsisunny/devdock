import Foundation
import Testing
@testable import DevDockReadKit

@Suite("SafeGitInspector Tests")
struct SafeGitInspectorTests {
    private func runShellGit(_ dir: URL, _ args: [String]) throws {
        let proc = Process()
        proc.executableURL = URL(fileURLWithPath: "/usr/bin/git")
        proc.arguments = ["-C", dir.path] + args
        proc.standardOutput = Pipe()
        proc.standardError = Pipe()
        try proc.run()
        proc.waitUntilExit()
        #expect(proc.terminationStatus == 0, "git \(args.joined(separator: " ")) failed")
    }

    @Test("Returns nil git with reason for nil, missing, and non-repo directories")
    func testMissingAndNonRepo() throws {
        let nilResult = SafeGitInspector.inspect(directory: nil)
        #expect(nilResult.git == nil)
        #expect(nilResult.reason != nil)

        let missingPath = FileManager.default.temporaryDirectory
            .appendingPathComponent("devdock-missing-\(UUID().uuidString)").path
        let missingResult = SafeGitInspector.inspect(directory: missingPath)
        #expect(missingResult.git == nil)
        #expect(missingResult.reason == "directory not found")

        let plainDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("devdock-plain-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: plainDir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: plainDir) }

        let nonRepo = SafeGitInspector.inspect(directory: plainDir.path)
        #expect(nonRepo.git == nil)
        #expect(nonRepo.reason == "not a git repository")
    }

    @Test("Inspects real git repo, detects dirty state, returns ISO-8601 date, and strips remote credentials")
    func testInspectRealRepo() throws {
        let repoDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("devdock-git-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: repoDir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: repoDir) }

        try runShellGit(repoDir, ["init", "-b", "main"])
        try runShellGit(repoDir, ["config", "user.name", "Test User"])
        try runShellGit(repoDir, ["config", "user.email", "test@example.com"])
        try runShellGit(repoDir, ["remote", "add", "origin", "https://alice:ghp_secret1234567890abcdef1234@github.com/acme/demo.git"])

        let readme = repoDir.appendingPathComponent("README.md")
        try "hello".write(to: readme, atomically: true, encoding: .utf8)
        try runShellGit(repoDir, ["add", "README.md"])
        try runShellGit(repoDir, ["commit", "-m", "Initial commit"])

        // Clean check
        let clean = SafeGitInspector.inspect(directory: repoDir.path)
        let cleanGit = try #require(clean.git)
        #expect(clean.reason == nil)
        #expect(cleanGit.branch == "main")
        #expect(cleanGit.isDirty == false)
        #expect(cleanGit.remote == "https://github.com/acme/demo.git")
        #expect(cleanGit.redacted == true)
        #expect(cleanGit.lastCommit?.subject == "Initial commit")
        #expect(cleanGit.lastCommit?.author == "Test User")
        #expect(cleanGit.lastCommit?.hash.isEmpty == false)
        // ISO-8601 date includes 'T'
        #expect(cleanGit.lastCommit?.date.contains("T") == true)

        // Dirty check
        try "untracked".write(to: repoDir.appendingPathComponent("draft.txt"), atomically: true, encoding: .utf8)
        let dirty = SafeGitInspector.inspect(directory: repoDir.path)
        #expect(dirty.git?.isDirty == true)
    }
}
