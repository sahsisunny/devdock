import Foundation
import Testing
@testable import DevDockReadKit

#if DEBUG
@Suite("DevDockPaths Tests (DEBUG override)")
struct DevDockPathsTests {
    @Test("Honors absolute DEVDOCK_DATA_DIR override")
    func testAbsoluteOverride() {
        let custom = "/tmp/devdock mcp override/DevDock"
        let resolved = DevDockPaths.resolveDataDirectoryURL(environment: ["DEVDOCK_DATA_DIR": custom])
        #expect(resolved.path == custom)
    }

    @Test("Rejects relative DEVDOCK_DATA_DIR paths")
    func testRelativePathRejected() {
        let defaultPath = DevDockPaths.resolveDataDirectoryURL(environment: [:]).path
        let rel1 = DevDockPaths.resolveDataDirectoryURL(environment: ["DEVDOCK_DATA_DIR": "relative/path"]).path
        let rel2 = DevDockPaths.resolveDataDirectoryURL(environment: ["DEVDOCK_DATA_DIR": "./local"]).path
        #expect(rel1 == defaultPath)
        #expect(rel2 == defaultPath)
    }

    @Test("Ignores empty or whitespace-only DEVDOCK_DATA_DIR")
    func testEmptyIgnored() {
        let defaultPath = DevDockPaths.resolveDataDirectoryURL(environment: [:]).path
        #expect(DevDockPaths.resolveDataDirectoryURL(environment: ["DEVDOCK_DATA_DIR": ""]).path == defaultPath)
        #expect(DevDockPaths.resolveDataDirectoryURL(environment: ["DEVDOCK_DATA_DIR": "   \t  "]).path == defaultPath)
    }

    @Test("Default bin directory uses space-free ~/.devdock/bin and honors debug override")
    func testBinDirectoryResolution() {
        let defaultBin = DevDockPaths.resolveBinDirectoryURL(environment: [:]).path
        #expect(defaultBin.hasSuffix("/.devdock/bin"))
        #expect(!defaultBin.contains("Application Support"))

        let custom = "/tmp/devdock-override/DevDock"
        #expect(DevDockPaths.resolveBinDirectoryURL(environment: ["DEVDOCK_DATA_DIR": custom]).path == "\(custom)/bin")
    }
}
#endif
