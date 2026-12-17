// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "DevDock",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .library(name: "DevDockCore", targets: ["DevDockCore"]),
        .executable(name: "DevDock", targets: ["DevDockApp"])
    ],
    targets: [
        .target(
            name: "DevDockCore",
            dependencies: [],
            linkerSettings: [
                .linkedLibrary("sqlite3"),
                .linkedFramework("Security"),
                .linkedFramework("AppKit"),
                .linkedFramework("WidgetKit")
            ]
        ),
        .executableTarget(
            name: "DevDockApp",
            dependencies: ["DevDockCore"],
            linkerSettings: [
                .linkedFramework("AppKit")
            ]
        ),
        .testTarget(
            name: "DevDockTests",
            dependencies: ["DevDockCore"]
        )
    ]
)
