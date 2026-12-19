import Foundation
import Testing
@testable import DevDockCore

@Suite("MCPHelperManager Tests")
struct MCPHelperManagerTests {
    @Test("Detects unstable AppTranslocation and /Volumes/ app locations")
    func testAppLocationDetection() {
        #expect(MCPHelperManager.checkAppLocation(bundlePath: "/Applications/DevDock.app") == .stable)
        #expect(MCPHelperManager.checkAppLocation(bundlePath: "/Users/me/Applications/DevDock.app") == .stable)

        let translocated = "/private/var/folders/xx/T/AppTranslocation/ABC/d/DevDock.app"
        let tStatus = MCPHelperManager.checkAppLocation(bundlePath: translocated)
        #expect(!tStatus.isStable)
        #expect(tStatus.unstableMessage == MCPHelperManager.unstableLocationMessage)

        let dmg = "/Volumes/DevDock/DevDock.app"
        let dStatus = MCPHelperManager.checkAppLocation(bundlePath: dmg)
        #expect(!dStatus.isStable)
        #expect(dStatus.unstableMessage == MCPHelperManager.unstableLocationMessage)
    }

    @Test("Creates 0700 bin directory, atomic symlink, skips unchanged, updates on move, and refuses unstable locations")
    func testStableSymlinkLifecycle() throws {
        let root = FileManager.default.temporaryDirectory
            .appendingPathComponent("devdock-helper-mgr-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }

        let fakeApp1 = root.appendingPathComponent("DevDock1.app", isDirectory: true)
        let helper1 = fakeApp1.appendingPathComponent("Contents/Helpers/devdock-mcp")
        try FileManager.default.createDirectory(at: helper1.deletingLastPathComponent(), withIntermediateDirectories: true)
        try "#!/bin/sh\necho 'OK: test'\n".write(to: helper1, atomically: true, encoding: .utf8)
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: helper1.path)

        let stableDir = root.appendingPathComponent("bin", isDirectory: true)
        let stableLink = stableDir.appendingPathComponent("devdock-mcp")

        // First call creates bin (0700) and symlink
        let first = MCPHelperManager.refreshStableSymlink(bundleURL: fakeApp1, stableHelperURL: stableLink)
        #expect(first.locationStatus.isStable)
        #expect(first.helperExists)
        #expect(first.helperExecutable)
        #expect(first.updatedSymlink)
        #expect(try FileManager.default.destinationOfSymbolicLink(atPath: stableLink.path) == helper1.path)
        let dirAttrs = try FileManager.default.attributesOfItem(atPath: stableDir.path)
        #expect((dirAttrs[.posixPermissions] as? NSNumber)?.intValue == 0o700)

        // Second call with same target does not rewrite
        let second = MCPHelperManager.refreshStableSymlink(bundleURL: fakeApp1, stableHelperURL: stableLink)
        #expect(!second.updatedSymlink)
        #expect(second.errorMessage == nil)

        // Moving app updates symlink atomically
        let fakeApp2 = root.appendingPathComponent("DevDock2.app", isDirectory: true)
        let helper2 = fakeApp2.appendingPathComponent("Contents/Helpers/devdock-mcp")
        try FileManager.default.createDirectory(at: helper2.deletingLastPathComponent(), withIntermediateDirectories: true)
        try "#!/bin/sh\necho 'OK: moved'\n".write(to: helper2, atomically: true, encoding: .utf8)
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: helper2.path)

        let third = MCPHelperManager.refreshStableSymlink(bundleURL: fakeApp2, stableHelperURL: stableLink)
        #expect(third.updatedSymlink)
        #expect(try FileManager.default.destinationOfSymbolicLink(atPath: stableLink.path) == helper2.path)

        // Unstable location refuses to update symlink
        let dmgApp = URL(fileURLWithPath: "/Volumes/DevDock/DevDock.app")
        let unstable = MCPHelperManager.refreshStableSymlink(bundleURL: dmgApp, stableHelperURL: stableLink)
        #expect(!unstable.locationStatus.isStable)
        #expect(!unstable.updatedSymlink)
        #expect(try FileManager.default.destinationOfSymbolicLink(atPath: stableLink.path) == helper2.path)

        // Self-check runs the helper through the stable symlink
        let check = MCPHelperManager.runSelfCheckSync(helperPath: stableLink.path, timeout: 5)
        #expect(check.succeeded)
        #expect(check.output.contains("OK: moved"))
    }
}
