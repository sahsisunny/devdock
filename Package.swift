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
        .executable(name: "DevDock", targets: ["DevDockApp"])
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
