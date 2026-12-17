import AppKit
import DevDockCore
import SwiftUI

@main
struct DevDockApp: App {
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
            if let savedMode = try? loadedStore.database.getSetting(forKey: "appearance_mode"),
               let mode = AppearanceMode(rawValue: savedMode) {
                _appearanceMode = State(initialValue: mode)
            }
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
                        appearanceMode.applyToApplication()
                        ProjectSuggestionService.prewarm()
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
                        handleWidgetURL(url, store: store)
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
        .handlesExternalEvents(matching: ["*"])
        .commands {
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

    @MainActor
    private func handleWidgetURL(_ url: URL, store: DevDockStore) {
        guard url.scheme?.lowercased() == "devdock" else { return }
        let action = (url.host ?? "").lowercased()
        let targetId = url.pathComponents.dropFirst().first ?? ""

        switch action {
        case "open":
            if let project = store.projects.first(where: { $0.id == targetId }) {
                store.openProjectInIDE(project)
            }
        case "inspect", "note":
            if store.projects.contains(where: { $0.id == targetId }) {
                requestedProjectId = targetId
                NSApp.activate(ignoringOtherApps: true)
            }
        case "configure-widgets":
            requestedDestination = .settings
            NSApp.activate(ignoringOtherApps: true)
        default:
            NSApp.activate(ignoringOtherApps: true)
        }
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
