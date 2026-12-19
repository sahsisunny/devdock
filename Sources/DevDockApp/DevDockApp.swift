import AppKit
import DevDockCore
import SwiftUI

@MainActor
private final class DevDockURLRouter {
    static let shared = DevDockURLRouter()

    var store: DevDockStore?
    var onInspectProject: ((String) -> Void)?
    var onOpenDestination: ((SidebarDestination) -> Void)?
    private var lastHandledKey: String?
    private var lastHandledAt: Date = .distantPast

    func handle(_ url: URL) {
        guard url.scheme?.lowercased() == "devdock" else { return }

        let now = Date()
        let key = url.absoluteString
        if lastHandledKey == key, now.timeIntervalSince(lastHandledAt) < 0.75 {
            return
        }
        lastHandledKey = key
        lastHandledAt = now

        guard let store else { return }

        let action = (url.host ?? "").lowercased()
        let targetId = url.pathComponents.dropFirst().first ?? ""

        switch action {
        case "open":
            if let project = store.projects.first(where: { $0.id == targetId }) {
                let ideBundleId = project.ideId.flatMap { ideId in
                    store.ideConfigurations.first(where: { $0.id == ideId })?.bundleIdentifier
                }
                store.openProjectInIDE(project)
                NSApp.hide(nil)
                if let ideBundleId {
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
                        NSRunningApplication
                            .runningApplications(withBundleIdentifier: ideBundleId)
                            .first?
                            .activate()
                    }
                }
            }
        case "inspect", "note":
            if store.projects.contains(where: { $0.id == targetId }) {
                onInspectProject?(targetId)
                NSApp.activate(ignoringOtherApps: true)
            }
        case "settings":
            onOpenDestination?(.settings)
            NSApp.activate(ignoringOtherApps: true)
        default:
            NSApp.activate(ignoringOtherApps: true)
        }
    }
}

@MainActor
final class MCPWriteServerController {
    static let shared = MCPWriteServerController()
    private var server: MCPWriteSocketServer?

    private init() {}

    var isRunning: Bool {
        server?.running == true
    }

    func sync(with store: DevDockStore) {
        let shouldRun = store.isMCPReadEnabled() && store.isMCPWriteEnabled()
        if shouldRun {
            start(with: store)
        } else {
            stop()
        }
    }

    func start(with store: DevDockStore) {
        if server?.running == true { return }
        let newServer = MCPWriteSocketServer { request in
            await MainActor.run {
                store.handleMCPWriteRequest(request)
            }
        }
        do {
            try newServer.start()
            server = newServer
        } catch {
            server = nil
        }
    }

    func stop() {
        server?.stop()
        server = nil
    }
}

@MainActor
private final class DevDockAppDelegate: NSObject, NSApplicationDelegate {
    func application(_ application: NSApplication, open urls: [URL]) {
        for url in urls {
            DevDockURLRouter.shared.handle(url)
        }
    }

    func applicationWillTerminate(_ notification: Notification) {
        MCPWriteServerController.shared.stop()
    }
}

@main
struct DevDockApp: App {
    @NSApplicationDelegateAdaptor(DevDockAppDelegate.self) private var appDelegate
    @State private var store: DevDockStore?
    @State private var initError: String?
    @State private var appearanceMode: AppearanceMode = .system
    @State private var showCommandPalette = false
    @State private var showNewProjectSheet = false
    @State private var requestedProjectId: String? = nil
    @State private var requestedDestination: SidebarDestination? = nil
    private let appearanceMonitor = SystemAppearanceMonitor.shared

    init() {
        do {
            let loadedStore = try DevDockStore()
            _store = State(initialValue: loadedStore)
            DevDockURLRouter.shared.store = loadedStore
            if let savedMode = try? loadedStore.database.getSetting(forKey: "appearance_mode"),
               let mode = AppearanceMode(rawValue: savedMode) {
                _appearanceMode = State(initialValue: mode)
            }
            // Refresh the stable MCP helper symlink on launch (no-op if app is in /Volumes or AppTranslocation).
            _ = MCPHelperManager.refreshStableSymlink()
            // Start the local 0600 Unix domain socket only when both read and write toggles are enabled.
            MCPWriteServerController.shared.sync(with: loadedStore)
        } catch {
            _initError = State(initialValue: error.localizedDescription)
        }
    }

    var body: some Scene {
        let _ = store?.widgetConfig.showStatusBarWidget
        let showStatusBarBinding = Binding<Bool>(
            get: { store?.widgetConfig.showStatusBarWidget ?? false },
            set: { newValue in
                guard let store else { return }
                var updated = store.widgetConfig
                updated.showStatusBarWidget = newValue
                try? store.saveWidgetConfig(updated)
            }
        )

        let resolvedColorScheme = appearanceMonitor.resolvedColorScheme(for: appearanceMode)

        WindowGroup("DevDock", id: "main") {
            Group {
                if let store {
                    MainContentView(
                        store: store,
                        appearanceMode: $appearanceMode,
                        showCommandPalette: $showCommandPalette,
                        showNewProjectSheet: $showNewProjectSheet,
                        requestedProjectId: $requestedProjectId,
                        requestedDestination: $requestedDestination
                    )
                    .task {
                        DevDockURLRouter.shared.store = store
                        DevDockURLRouter.shared.onInspectProject = { projectId in
                            requestedProjectId = projectId
                        }
                        DevDockURLRouter.shared.onOpenDestination = { destination in
                            requestedDestination = destination
                        }
                        appearanceMode.applyToApplication()
                        ProjectSuggestionService.prewarm()
                        await store.checkForUpdatesOnLaunchIfNeeded()
                    }
                    .onChange(of: appearanceMode) { _, newValue in
                        newValue.applyToApplication()
                    }
                    .onChange(of: appearanceMonitor.systemColorScheme) { _, _ in
                        if appearanceMode == .system {
                            appearanceMode.applyToApplication()
                        }
                    }
                    .onOpenURL { url in
                        DevDockURLRouter.shared.store = store
                        DevDockURLRouter.shared.onInspectProject = { projectId in
                            requestedProjectId = projectId
                        }
                        DevDockURLRouter.shared.onOpenDestination = { destination in
                            requestedDestination = destination
                        }
                        DevDockURLRouter.shared.handle(url)
                    }
                } else {
                    ContentUnavailableView(
                        "Failed to Initialize DevDock",
                        systemImage: "exclamationmark.triangle.fill",
                        description: Text(initError ?? "Unknown database initialization error.")
                    )
                    .frame(minWidth: 640, minHeight: 420)
                }
            }
            .frame(minWidth: 1080, minHeight: 680)
            .preferredColorScheme(resolvedColorScheme)
        }
        .handlesExternalEvents(matching: ["inspect", "note", "settings"])
        .commands {
            CommandGroup(after: .appInfo) {
                Button("Check for Updates…") {
                    guard let store else { return }
                    Task { await store.checkForUpdates(userInitiated: true) }
                }
            }
            CommandGroup(replacing: .newItem) {
                Button("New Project") {
                    showNewProjectSheet = true
                }
                .keyboardShortcut("n", modifiers: .command)
            }
            CommandGroup(after: .toolbar) {
                Button("Quick Command Palette") {
                    showCommandPalette.toggle()
                }
                .keyboardShortcut("k", modifiers: .command)
            }
        }

        MenuBarExtra(isInserted: showStatusBarBinding) {
            StatusBarSceneHost(
                store: store,
                appearanceMode: appearanceMode,
                requestedProjectId: $requestedProjectId
            )
        } label: {
            Image(nsImage: statusBarTemplateIcon())
        }
        .menuBarExtraStyle(.window)
    }

    private func statusBarTemplateIcon() -> NSImage {
        let config = NSImage.SymbolConfiguration(pointSize: 13, weight: .medium)
        let image = NSImage(systemSymbolName: "dock.rectangle", accessibilityDescription: "DevDock")?
            .withSymbolConfiguration(config)
            ?? NSImage()
        image.isTemplate = true
        return image
    }
}

private struct StatusBarSceneHost: View {
    let store: DevDockStore?
    let appearanceMode: AppearanceMode
    @Binding var requestedProjectId: String?
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        StatusBarWidgetView(
            store: store,
            onOpenProjectInApp: { project in
                requestedProjectId = project.id
                activateOrOpenMainWindow(openWindow: openWindow)
            },
            onOpenMainWindow: {
                activateOrOpenMainWindow(openWindow: openWindow)
            }
        )
        .preferredColorScheme(SystemAppearanceMonitor.shared.resolvedColorScheme(for: appearanceMode))
        .onAppear {
            appearanceMode.applyToApplication()
        }
    }
}
