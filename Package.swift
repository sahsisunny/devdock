// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "DevDock",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .library(name: "DevDockReadKit", targets: ["DevDockReadKit"]),
        .library(name: "DevDockCore", targets: ["DevDockCore"]),
        .executable(name: "DevDock", targets: ["DevDockApp"]),
        .executable(name: "devdock-mcp", targets: ["DevDockMCP"])
    ],
    dependencies: [
        .package(url: "https://github.com/modelcontextprotocol/swift-sdk.git", exact: "0.12.1"),
        .package(url: "https://github.com/apple/swift-log.git", from: "1.5.0")
    ],
    targets: [
        .target(
            name: "DevDockReadKit",
            dependencies: [],
            linkerSettings: [
                .linkedLibrary("sqlite3")
            ]
        ),
        .target(
            name: "DevDockCore",
            dependencies: ["DevDockReadKit"],
            linkerSettings: [
                .linkedLibrary("sqlite3"),
                .linkedFramework("Security"),
                .linkedFramework("AppKit")
            ]
        ),
        .executableTarget(
            name: "DevDockApp",
            dependencies: ["DevDockCore", "DevDockReadKit"],
            linkerSettings: [
                .linkedFramework("AppKit")
            ]
        ),
        .executableTarget(
            name: "DevDockMCP",
            dependencies: [
                "DevDockReadKit",
                .product(name: "MCP", package: "swift-sdk"),
                .product(name: "Logging", package: "swift-log")
            ]
        ),
        .testTarget(
            name: "DevDockReadKitTests",
            dependencies: ["DevDockReadKit"]
        ),
        .testTarget(
            name: "DevDockTests",
            dependencies: ["DevDockCore"]
        )
    ]
)
