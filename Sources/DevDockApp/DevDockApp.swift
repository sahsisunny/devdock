import DevDockCore
import SwiftUI

@main
struct DevDockApp: App {
    @State private var store: DevDockStore?
    @State private var initError: String?
    @State private var appearanceMode: AppearanceMode = .system
    @State private var showCommandPalette = false
    @State private var showNewProjectSheet = false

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
        WindowGroup("DevDock") {
            Group {
                if let store {
                    MainContentView(
                        store: store,
                        appearanceMode: $appearanceMode,
                        showCommandPalette: $showCommandPalette,
                        showNewProjectSheet: $showNewProjectSheet
                    )
                    .task {
                        appearanceMode.applyToApplication()
                        ProjectSuggestionService.prewarm()
                    }
                    .onChange(of: appearanceMode) { _, newValue in
                        newValue.applyToApplication()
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
        }
        .windowStyle(.titleBar)
        .windowToolbarStyle(.unified(showsTitle: true))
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
    }
}
