import AppKit
import DevDockCore
import SwiftUI
import UniformTypeIdentifiers

struct NewProjectSheet: View {
    let store: DevDockStore
    let defaultWorkspaceId: String?
    let onCreated: (Project) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var step: Int = 1
    @State private var name = ""
    @State private var description = ""
    @State private var workspaceId = ""
    @State private var categoryId: String? = nil
    @State private var status: ProjectStatus = .idea
    @State private var directory = ""
    @State private var ideId: String? = nil
    @State private var gitHubAccountId: String? = nil
    @State private var landingPageUrl = ""
    @State private var icon = "cube.box.fill"
    @State private var tagsText = ""
    @State private var ideaPrompt = ""
    @State private var isSuggesting = false
    @State private var suggestionNote: String? = nil
    @State private var autoDetectedIconNote: String? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            // Header + Step Indicator
            HStack {
                VStack(alignment: .leading, spacing: 3) {
                    Text("New Project")
                        .font(.system(size: 20, weight: .bold, design: .rounded))
                    Text(step == 1 ? "Step 1 of 2 — Pick a local folder or start from an idea" : "Step 2 of 2 — Review details & customize")
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                }
                Spacer()
                HStack(spacing: 6) {
                    StepPill(number: 1, title: "Source", isActive: step == 1, isDone: step > 1)
                    Image(systemName: "chevron.right")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(.tertiary)
                    StepPill(number: 2, title: "Details", isActive: step == 2, isDone: false)
                }
            }

            Divider()

            if step == 1 {
                stepOneView
            } else {
                stepTwoView
            }
        }
        .padding(22)
        .frame(width: 580, height: step == 1 ? 410 : 610)
        .dismissOnEscape()
        .animation(.easeInOut(duration: 0.2), value: step)
        .onAppear {
            workspaceId = defaultWorkspaceId ?? store.workspaces.first(where: { !$0.isArchived })?.id ?? ""
            ideId = store.installedIDEs.first?.id
        }
    }

    private var stepOneView: some View {
        VStack(alignment: .leading, spacing: 16) {
            // Option A: From Local Folder (triggers auto icon + Apple Intelligence)
            SurfaceCard(padding: 18, cornerRadius: DevDockMetrics.cardCornerRadius, topAccentColor: .accentColor) {
                HStack(spacing: 14) {
                    IconBadge(systemImage: "folder.badge.sparkles", color: .accentColor, size: 46)
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Import from Local Folder")
                            .font(.system(size: 15, weight: .semibold))
                        Text("Select a project directory — DevDock will automatically detect its app icon and use Apple Intelligence to suggest the title, description, category, and tags.")
                            .font(.system(size: 12))
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Button {
                        let panel = NSOpenPanel()
                        panel.canChooseFiles = false
                        panel.canChooseDirectories = true
                        panel.allowsMultipleSelection = false
                        panel.prompt = "Select Project Folder"
                        if panel.runModal() == .OK, let url = panel.url {
                            directory = url.path
                            if status == .idea { status = .inProgress }
                            Task {
                                await analyzeAndAdvance()
                            }
                        }
                    } label: {
                        if isSuggesting {
                            ProgressView().controlSize(.small)
                        } else {
                            Label("Choose Folder…", systemImage: "folder")
                        }
                    }
                    .buttonStyle(DevDockPrimaryButtonStyle())
                    .disabled(isSuggesting)
                }
            }

            if !directory.isEmpty {
                HStack(spacing: 8) {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(.green)
                    Text("Selected: \(directory)")
                        .font(.system(size: 11.5, design: .monospaced))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }

            // Option B: Start as an Idea (no directory needed)
            SurfaceCard(padding: 18, cornerRadius: DevDockMetrics.cardCornerRadius, topAccentColor: .purple) {
                VStack(alignment: .leading, spacing: 10) {
                    HStack(spacing: 10) {
                        IconBadge(systemImage: "lightbulb.fill", color: .purple, size: 36)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Start as an Idea (No Folder Yet)")
                                .font(.system(size: 14.5, weight: .semibold))
                            Text("Jot down a quick concept and let Apple Intelligence structure it.")
                                .font(.system(size: 12))
                                .foregroundStyle(.secondary)
                        }
                    }

                    HStack(spacing: 10) {
                        TextField("e.g. A macOS menu bar app to monitor Docker containers…", text: $ideaPrompt)
                            .textFieldStyle(DevDockTextFieldStyle())
                        Button {
                            if !ideaPrompt.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                                description = ideaPrompt
                            }
                            Task {
                                await analyzeAndAdvance()
                            }
                        } label: {
                            if isSuggesting {
                                ProgressView().controlSize(.small)
                            } else {
                                Label("Continue with AI", systemImage: "sparkles")
                            }
                        }
                        .buttonStyle(DevDockSecondaryButtonStyle())
                        .disabled(isSuggesting)
                    }
                }
            }

            Spacer()

            HStack {
                Text("You can also skip directly to manual entry.")
                    .font(.system(size: 11.5))
                    .foregroundStyle(.secondary)
                Spacer()
                Button("Cancel") { dismiss() }
                    .buttonStyle(DevDockSecondaryButtonStyle())
                Button("Skip to Details →") {
                    step = 2
                }
                .buttonStyle(DevDockSecondaryButtonStyle())
            }
        }
    }

    private var stepTwoView: some View {
        VStack(alignment: .leading, spacing: 14) {
            if let suggestionNote {
                HStack(spacing: 8) {
                    Image(systemName: "sparkles")
                        .font(.system(size: 11.5))
                        .foregroundStyle(.purple)
                    Text(suggestionNote)
                        .font(.system(size: 11.5))
                        .foregroundStyle(.secondary)
                    if let autoDetectedIconNote {
                        Text("• \(autoDetectedIconNote)")
                            .font(.system(size: 11.5, weight: .medium))
                            .foregroundStyle(.green)
                    }
                    Spacer()
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .devDockGlass(
                    in: RoundedRectangle(cornerRadius: DevDockMetrics.controlCornerRadius, style: .continuous),
                    interactive: false,
                    tint: Color.purple.opacity(0.14),
                    fallbackFill: Color.purple.opacity(0.08),
                    fallbackBorder: Color.purple.opacity(0.20)
                )
            }

            ScrollView {
                VStack(alignment: .leading, spacing: 11) {
                    DevDockFormRow("Name") {
                        TextField("Project Name", text: $name)
                            .textFieldStyle(DevDockTextFieldStyle())
                    }
                    DevDockFormRow("Description") {
                        TextField("Short Description", text: $description)
                            .textFieldStyle(DevDockTextFieldStyle())
                    }
                    DevDockFormRow("Icon") {
                        HStack(spacing: 10) {
                            IconBadge(systemImage: icon, color: .accentColor, size: 34)
                            DevDockSelectBox {
                                Picker("", selection: $icon) {
                                    if icon.hasPrefix("/") {
                                        Text("Auto-Detected / Custom Image").tag(icon)
                                    } else if !ProjectSuggestionService.projectIconOptions.contains(where: { $0.symbol == icon }) {
                                        Label(icon, systemImage: icon).tag(icon)
                                    }
                                    ForEach(ProjectSuggestionService.projectIconOptions, id: \.symbol) { option in
                                        Label(option.label, systemImage: option.symbol).tag(option.symbol)
                                    }
                                }
                            }
                            Button("Choose Image…") {
                                if let path = pickAndStoreCustomIconImage() {
                                    icon = path
                                }
                            }
                            .buttonStyle(DevDockSecondaryButtonStyle())
                        }
                    }
                    DevDockFormRow("Profile") {
                        DevDockSelectBox {
                            Picker("", selection: $workspaceId) {
                                ForEach(store.workspaces.filter { !$0.isArchived }) { ws in
                                    Text(ws.name).tag(ws.id)
                                }
                            }
                        }
                    }
                    DevDockFormRow("Status") {
                        DevDockSelectBox {
                            Picker("", selection: $status) {
                                ForEach(store.statuses.filter { !$0.isArchived }) { st in
                                    Text(st.displayName).tag(st)
                                }
                            }
                        }
                    }
                    DevDockFormRow("Category") {
                        DevDockSelectBox {
                            Picker("", selection: $categoryId) {
                                Text("None").tag(String?.none)
                                ForEach(store.categories) { cat in
                                    Text(cat.name).tag(String?.some(cat.id))
                                }
                            }
                        }
                    }
                    DevDockFormRow("Local Directory") {
                        HStack(spacing: 8) {
                            TextField("Optional folder path", text: $directory)
                                .textFieldStyle(DevDockTextFieldStyle())
                            Button("Browse…") {
                                let panel = NSOpenPanel()
                                panel.canChooseFiles = false
                                panel.canChooseDirectories = true
                                if panel.runModal() == .OK, let url = panel.url {
                                    directory = url.path
                                }
                            }
                            .buttonStyle(DevDockSecondaryButtonStyle())
                        }
                    }
                    DevDockFormRow("Preferred IDE") {
                        DevDockSelectBox {
                            Picker("", selection: $ideId) {
                                Text("None").tag(String?.none)
                                ForEach(store.installedIDEs) { ide in
                                    Text(ide.name).tag(String?.some(ide.id))
                                }
                            }
                        }
                    }
                    DevDockFormRow("GitHub Account") {
                        DevDockSelectBox {
                            Picker("", selection: $gitHubAccountId) {
                                Text("Inherit from Profile").tag(String?.none)
                                ForEach(store.connectedAccounts) { acc in
                                    Text("@\(acc.accountName)").tag(String?.some(acc.id))
                                }
                            }
                        }
                    }
                    DevDockFormRow("Landing Page URL") {
                        TextField("https://yourproject.com (optional)", text: $landingPageUrl)
                            .textFieldStyle(DevDockTextFieldStyle())
                    }
                    DevDockFormRow("Tags") {
                        TextField("Tags (comma-separated)", text: $tagsText)
                            .textFieldStyle(DevDockTextFieldStyle())
                    }
                }
            }

            Divider()

            HStack {
                Button("← Back") {
                    step = 1
                }
                .buttonStyle(DevDockSecondaryButtonStyle())

                Button {
                    Task { await runSuggestion() }
                } label: {
                    if isSuggesting {
                        ProgressView().controlSize(.small)
                    } else {
                        Label("Re-run AI", systemImage: "sparkles")
                    }
                }
                .buttonStyle(DevDockSecondaryButtonStyle())
                .disabled(isSuggesting)

                Spacer()
                Button("Cancel") { dismiss() }
                    .buttonStyle(DevDockSecondaryButtonStyle())
                Button("Create Project") {
                    createProjectFromDraft()
                }
                .buttonStyle(DevDockPrimaryButtonStyle())
                .disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
    }

    private func createProjectFromDraft() {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        let targetWs = workspaceId.isEmpty ? (store.workspaces.first?.id ?? "") : workspaceId
        let tags = tagsText.split(separator: ",").map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }
        let cleanLanding = landingPageUrl.trimmingCharacters(in: .whitespacesAndNewlines)
        if let created = try? store.createProject(
            workspaceId: targetWs,
            name: trimmed,
            description: description,
            icon: icon,
            categoryId: categoryId,
            status: status,
            directory: directory.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? nil : directory,
            ideId: ideId,
            gitHubAccountId: gitHubAccountId,
            tags: tags,
            landingPageUrl: cleanLanding.isEmpty ? nil : cleanLanding
        ) {
            onCreated(created)
            dismiss()
        }
    }

    private func analyzeAndAdvance() async {
        await runSuggestion()
        step = 2
    }

    private func runSuggestion() async {
        isSuggesting = true
        autoDetectedIconNote = nil

        if !directory.isEmpty, let detectedIconPath = ProjectResourceService.detectProjectIcon(in: directory) {
            // Copy into Application Support/DevDock/icons so it persists even if source moves
            let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
            let iconsDir = appSupport.appendingPathComponent("DevDock/icons", isDirectory: true)
            try? FileManager.default.createDirectory(at: iconsDir, withIntermediateDirectories: true)
            let ext = URL(fileURLWithPath: detectedIconPath).pathExtension
            let destURL = iconsDir.appendingPathComponent("\(UUID().uuidString).\(ext.isEmpty ? "png" : ext)")
            if (try? FileManager.default.copyItem(at: URL(fileURLWithPath: detectedIconPath), to: destURL)) != nil {
                icon = destURL.path
            } else {
                icon = detectedIconPath
            }
            autoDetectedIconNote = "Auto-detected icon"
        }

        let categoryNames = store.categories.map(\.name)
        let workspaceNames = store.workspaces.filter { !$0.isArchived }.map(\.name)
        let suggestion = await ProjectSuggestionService.suggest(
            directory: directory.isEmpty ? nil : directory,
            existingTitle: name,
            existingNotes: description.isEmpty ? ideaPrompt : description,
            availableCategories: categoryNames,
            availableWorkspaces: workspaceNames
        )
        if name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty, !suggestion.title.isEmpty {
            name = suggestion.title
        }
        if !suggestion.description.isEmpty { description = suggestion.description }
        if autoDetectedIconNote == nil {
            icon = suggestion.suggestedIcon
        }
        if let catName = suggestion.categoryName,
           let matched = store.categories.first(where: { $0.name == catName }) {
            categoryId = matched.id
        }
        if defaultWorkspaceId == nil,
           let wsName = suggestion.workspaceName,
           let matchedWs = store.workspaces.first(where: { $0.name == wsName }) {
            workspaceId = matchedWs.id
        }
        if !suggestion.tags.isEmpty {
            tagsText = suggestion.tags.joined(separator: ", ")
        }
        suggestionNote = suggestion.statusNote
        isSuggesting = false
    }
}

struct StepPill: View {
    let number: Int
    let title: String
    let isActive: Bool
    let isDone: Bool

    var body: some View {
        HStack(spacing: 5) {
            Image(systemName: isDone ? "checkmark.circle.fill" : "\(number).circle.fill")
                .font(.system(size: 12))
            Text(title)
                .font(.system(size: 11.5, weight: .semibold))
        }
        .foregroundStyle(isActive ? Color.accentColor : (isDone ? .green : .secondary))
        .padding(.horizontal, 9)
        .padding(.vertical, 4)
        .devDockGlass(
            in: Capsule(style: .continuous),
            interactive: false,
            tint: isActive ? Color.accentColor.opacity(0.22) : (isDone ? Color.green.opacity(0.16) : nil),
            fallbackFill: isActive ? Color.accentColor.opacity(0.14) : Color.primary.opacity(0.05),
            fallbackBorder: isActive ? Color.accentColor.opacity(0.28) : (isDone ? Color.green.opacity(0.24) : Color.primary.opacity(0.10))
        )
    }
}

struct WorkspaceEditorSheet: View {
    let store: DevDockStore
    let existing: Workspace?

    @Environment(\.dismiss) private var dismiss
    @State private var name: String
    @State private var description: String
    @State private var icon: String
    @State private var colorHex: String
    @State private var defaultGitHubAccountId: String?
    @State private var defaultDirectory: String
    @State private var showOnGlobalDashboard: Bool

    init(store: DevDockStore, existing: Workspace?) {
        self.store = store
        self.existing = existing
        _name = State(initialValue: existing?.name ?? "")
        _description = State(initialValue: existing?.description ?? "")
        _icon = State(initialValue: existing?.icon ?? "folder.fill")
        _colorHex = State(initialValue: existing?.colorHex ?? "#3B82F6")
        _defaultGitHubAccountId = State(initialValue: existing?.defaultGitHubAccountId)
        _defaultDirectory = State(initialValue: existing?.defaultDirectory ?? "")
        _showOnGlobalDashboard = State(initialValue: existing?.showOnGlobalDashboard ?? true)
    }

    private let icons: [(symbol: String, label: String)] = [
        ("person.fill", "Personal"),
        ("building.2.fill", "Organization"),
        ("briefcase.fill", "Office / Work"),
        ("graduationcap.fill", "Learning"),
        ("folder.fill", "Projects Folder"),
        ("sparkles", "AI / Experiments"),
        ("terminal.fill", "Engineering / CLI")
    ]
    private let colors = ["#3B82F6", "#8B5CF6", "#10B981", "#F59E0B", "#EF4444", "#EC4899", "#06B6D4"]

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack(spacing: 12) {
                IconBadge(systemImage: icon, color: Color(hex: colorHex), size: 42)
                VStack(alignment: .leading, spacing: 2) {
                    Text(existing == nil ? "New Profile" : "Edit Profile")
                        .font(.system(size: 20, weight: .bold, design: .rounded))
                    Text("Configure profile identity, default GitHub account, and root folder.")
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                }
            }

            VStack(alignment: .leading, spacing: 12) {
                DevDockFormRow("Name") {
                    TextField("Profile Name (e.g. Personal, Office)", text: $name)
                        .textFieldStyle(DevDockTextFieldStyle())
                }
                DevDockFormRow("Description") {
                    TextField("Description", text: $description)
                        .textFieldStyle(DevDockTextFieldStyle())
                }
                DevDockFormRow("Icon") {
                    HStack(spacing: 10) {
                        IconBadge(systemImage: icon, color: Color(hex: colorHex), size: 34)
                        DevDockSelectBox {
                            Picker("", selection: $icon) {
                                if icon.hasPrefix("/") {
                                    Text("Custom Image").tag(icon)
                                } else if !icons.contains(where: { $0.symbol == icon }) {
                                    Label(icon, systemImage: icon).tag(icon)
                                }
                                ForEach(icons, id: \.symbol) { option in
                                    Label(option.label, systemImage: option.symbol).tag(option.symbol)
                                }
                            }
                        }
                        Button("Choose Image…") {
                            if let path = pickAndStoreCustomIconImage() {
                                icon = path
                            }
                        }
                        .buttonStyle(DevDockSecondaryButtonStyle())
                    }
                }
                DevDockFormRow("Color") {
                    HStack(spacing: 10) {
                        ForEach(colors, id: \.self) { hex in
                            Circle()
                                .fill(Color(hex: hex))
                                .frame(width: 22, height: 22)
                                .overlay(
                                    Circle().strokeBorder(.white, lineWidth: colorHex == hex ? 2.5 : 0)
                                )
                                .onTapGesture { colorHex = hex }
                        }
                    }
                }
                DevDockFormRow("GitHub Account") {
                    DevDockSelectBox {
                        Picker("", selection: $defaultGitHubAccountId) {
                            Text("None").tag(String?.none)
                            ForEach(store.connectedAccounts) { acc in
                                Text("@\(acc.accountName)").tag(String?.some(acc.id))
                            }
                        }
                    }
                }
                DevDockFormRow("Profile Folder") {
                    HStack(spacing: 8) {
                        TextField("Optional root folder (e.g. ~/Developer/Personal)", text: $defaultDirectory)
                            .textFieldStyle(DevDockTextFieldStyle())
                        Button("Browse…") {
                            let panel = NSOpenPanel()
                            panel.canChooseFiles = false
                            panel.canChooseDirectories = true
                            panel.canCreateDirectories = true
                            if panel.runModal() == .OK, let url = panel.url {
                                defaultDirectory = url.path
                            }
                        }
                        .buttonStyle(DevDockSecondaryButtonStyle())
                        if !defaultDirectory.isEmpty {
                            Button("Clear") {
                                defaultDirectory = ""
                            }
                            .buttonStyle(DevDockSecondaryButtonStyle())
                        }
                    }
                }
            }
            .padding(16)
            .background(Color.primary.opacity(0.03), in: RoundedRectangle(cornerRadius: DevDockMetrics.cardCornerRadius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: DevDockMetrics.cardCornerRadius, style: .continuous)
                    .strokeBorder(Color.primary.opacity(0.08), lineWidth: 1)
            )

            HStack {
                Spacer()
                Button("Cancel") { dismiss() }
                    .buttonStyle(DevDockSecondaryButtonStyle())
                Button(existing == nil ? "Create" : "Save") {
                    let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
                    guard !trimmed.isEmpty else { return }
                    let trimmedDir = defaultDirectory.trimmingCharacters(in: .whitespacesAndNewlines)
                    if var existing {
                        existing.name = trimmed
                        existing.description = description
                        existing.icon = icon
                        existing.colorHex = colorHex
                        existing.defaultGitHubAccountId = defaultGitHubAccountId
                        existing.defaultDirectory = trimmedDir.isEmpty ? nil : trimmedDir
                        existing.showOnGlobalDashboard = showOnGlobalDashboard
                        try? store.updateWorkspace(existing)
                    } else {
                        if var created = try? store.createWorkspace(name: trimmed, description: description, icon: icon, colorHex: colorHex) {
                            created.defaultGitHubAccountId = defaultGitHubAccountId
                            created.defaultDirectory = trimmedDir.isEmpty ? nil : trimmedDir
                            try? store.updateWorkspace(created)
                        }
                    }
                    dismiss()
                }
                .buttonStyle(DevDockPrimaryButtonStyle())
                .disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
        .padding(22)
        .frame(width: 560, height: 470)
        .dismissOnEscape()
        .onAppear {
            if let existing {
                name = existing.name
                description = existing.description
                icon = existing.icon
                colorHex = existing.colorHex
                defaultGitHubAccountId = existing.defaultGitHubAccountId
                defaultDirectory = existing.defaultDirectory ?? ""
                showOnGlobalDashboard = existing.showOnGlobalDashboard
            }
        }
    }
}

struct ConnectGitHubSheet: View {
    let store: DevDockStore

    @Environment(\.dismiss) private var dismiss
    @State private var token = ""
    @State private var isConnecting = false
    @State private var errorMessage: String? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Connect GitHub Account")
                .font(.system(size: 20, weight: .bold, design: .rounded))

            SurfaceCard(padding: 12) {
                HStack(spacing: 12) {
                    Image(systemName: "terminal.fill")
                        .foregroundStyle(.teal)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Use Local Mac Account")
                            .font(.system(size: 13.5, weight: .semibold))
                        Text("Uses your existing `gh` CLI or Git Keychain session.")
                            .font(.system(size: 11.5))
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Button("Connect Local") {
                        Task {
                            isConnecting = true
                            errorMessage = nil
                            do {
                                _ = try await store.connectUsingLocalGitHubAccount()
                                dismiss()
                            } catch {
                                errorMessage = "No active `gh` or Git credential found. Run `gh auth login` or paste a token below."
                            }
                            isConnecting = false
                        }
                    }
                    .buttonStyle(DevDockPrimaryButtonStyle())
                    .disabled(isConnecting)
                }
            }

            Text("Or enter a GitHub Personal Access Token (stored in macOS Keychain):")
                .font(.system(size: 12.5))
                .foregroundStyle(.secondary)

            SecureField("ghp_... or github_pat_...", text: $token)
                .textFieldStyle(.roundedBorder)

            if let errorMessage {
                Text(errorMessage)
                    .font(.system(size: 12))
                    .foregroundStyle(.red)
            }

            HStack {
                Button("Create Token on GitHub") {
                    if let url = URL(string: "https://github.com/settings/tokens/new?scopes=repo,read:user&description=DevDock%20macOS") {
                        NSWorkspace.shared.open(url)
                    }
                }
                .buttonStyle(.link)

                Spacer()
                Button("Cancel") { dismiss() }
                    .buttonStyle(DevDockSecondaryButtonStyle())
                Button {
                    Task {
                        isConnecting = true
                        errorMessage = nil
                        do {
                            _ = try await store.connectGitHubAccount(token: token)
                            dismiss()
                        } catch {
                            errorMessage = error.localizedDescription
                        }
                        isConnecting = false
                    }
                } label: {
                    if isConnecting {
                        ProgressView().controlSize(.small)
                    } else {
                        Text("Connect")
                    }
                }
                .buttonStyle(DevDockPrimaryButtonStyle())
                .disabled(token.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || isConnecting)
            }
        }
        .padding(20)
        .frame(width: 460)
        .dismissOnEscape()
    }
}

struct ConnectRepoSheet: View {
    let store: DevDockStore
    let project: Project

    @Environment(\.dismiss) private var dismiss
    @State private var selectedAccountId: String? = nil
    @State private var repos: [GitHubRepoDTO] = []
    @State private var searchText = ""
    @State private var manualOwnerRepo = ""
    @State private var isLoading = false
    @State private var errorMessage: String? = nil

    private var filteredRepos: [GitHubRepoDTO] {
        guard !searchText.isEmpty else { return repos }
        let q = searchText.lowercased()
        return repos.filter { $0.fullName.lowercased().contains(q) }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Connect Repository to \(project.name)")
                .font(.system(size: 18, weight: .bold, design: .rounded))

            if !store.connectedAccounts.isEmpty {
                HStack {
                    Picker("Account", selection: $selectedAccountId) {
                        ForEach(store.connectedAccounts) { acc in
                            Text(acc.accountName).tag(String?.some(acc.id))
                        }
                    }
                    .frame(width: 220)

                    TextField("Search accessible repositories...", text: $searchText)
                        .textFieldStyle(.roundedBorder)
                }

                if isLoading {
                    ProgressView("Loading repositories…")
                        .frame(maxWidth: .infinity, minHeight: 160)
                } else if !filteredRepos.isEmpty {
                    List(filteredRepos) { repo in
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(repo.fullName)
                                    .font(.system(size: 13.5, weight: .semibold))
                                if let desc = repo.description {
                                    Text(desc)
                                        .font(.system(size: 11.5))
                                        .foregroundStyle(.secondary)
                                        .lineLimit(1)
                                }
                            }
                            Spacer()
                            Button("Connect") {
                                Task {
                                    _ = try? await store.connectRepository(
                                        projectId: project.id,
                                        accountId: selectedAccountId,
                                        owner: repo.owner.login,
                                        name: repo.name,
                                        url: repo.htmlUrl,
                                        externalId: String(repo.id),
                                        defaultBranch: repo.defaultBranch
                                    )
                                    dismiss()
                                }
                            }
                            .buttonStyle(DevDockPrimaryButtonStyle(compact: true))
                        }
                        .padding(.vertical, 4)
                    }
                    .frame(height: 220)
                }
            }

            Divider()

            VStack(alignment: .leading, spacing: 6) {
                Text("Or connect by owner/repo (public or accessible):")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(.secondary)
                HStack {
                    TextField("e.g. apple/swift", text: $manualOwnerRepo)
                        .textFieldStyle(.roundedBorder)
                    Button("Connect") {
                        let parts = manualOwnerRepo.trimmingCharacters(in: .whitespacesAndNewlines).split(separator: "/").map(String.init)
                        guard parts.count == 2 else {
                            errorMessage = "Enter repository as owner/repository"
                            return
                        }
                        Task {
                            _ = try? await store.connectRepository(
                                projectId: project.id,
                                accountId: selectedAccountId,
                                owner: parts[0],
                                name: parts[1],
                                url: "https://github.com/\(parts[0])/\(parts[1])"
                            )
                            dismiss()
                        }
                    }
                    .buttonStyle(DevDockSecondaryButtonStyle())
                }
            }

            if let errorMessage {
                Text(errorMessage)
                    .font(.system(size: 12))
                    .foregroundStyle(.red)
            }

            HStack {
                Spacer()
                Button("Close") { dismiss() }
                    .buttonStyle(DevDockSecondaryButtonStyle())
            }
        }
        .padding(20)
        .frame(width: 520)
        .dismissOnEscape()
        .task {
            selectedAccountId = store.effectiveGitHubAccount(for: project)?.id ?? store.connectedAccounts.first?.id
            await loadRepos()
        }
        .onChange(of: selectedAccountId) { _, _ in
            Task { await loadRepos() }
        }
    }

    private func loadRepos() async {
        guard let accountId = selectedAccountId,
              let account = store.connectedAccounts.first(where: { $0.id == accountId }) else { return }
        isLoading = true
        errorMessage = nil
        do {
            repos = try await store.fetchAccessibleRepos(for: account)
        } catch {
            errorMessage = error.localizedDescription
        }
        isLoading = false
    }
}

struct DeploymentEditorSheet: View {
    let store: DevDockStore
    let projectId: String
    let existing: DeploymentEnvironment?
    let prefill: DeploymentEnvironment?

    @Environment(\.dismiss) private var dismiss
    @State private var name: String
    @State private var environmentType: String
    @State private var provider: String
    @State private var url: String
    @State private var branch: String
    @State private var status: DeploymentStatus
    @State private var notes: String

    init(
        store: DevDockStore,
        projectId: String,
        existing: DeploymentEnvironment?,
        prefill: DeploymentEnvironment? = nil
    ) {
        self.store = store
        self.projectId = projectId
        self.existing = existing
        self.prefill = prefill
        let seed = existing ?? prefill
        _name = State(initialValue: seed?.name ?? "")
        _environmentType = State(initialValue: seed?.environmentType ?? "Production")
        _provider = State(initialValue: seed?.provider ?? "Deployed URL")
        _url = State(initialValue: seed?.url ?? "")
        _branch = State(initialValue: seed?.branch ?? "")
        _status = State(initialValue: seed?.status ?? .configured)
        _notes = State(initialValue: seed?.notes ?? "")
    }

    private let envTypes = [
        "Production", "Staging", "Preview", "Development",
        "Play Store", "App Store", "CI/CD", "Distribution", "Custom"
    ]
    private let providers = [
        "Deployed URL", "Google Play Store", "App Store", "Mac App Store", "TestFlight",
        "GitHub Actions", "GitHub Releases",
        "Vercel", "Netlify", "Render", "Railway", "Cloudflare Pages", "Firebase Hosting", "Custom URL"
    ]

    private var urlPlaceholder: String {
        switch provider {
        case "Google Play Store":
            return "https://play.google.com/store/apps/details?id=..."
        case "App Store", "Mac App Store":
            return "https://apps.apple.com/app/..."
        case "TestFlight":
            return "https://testflight.apple.com/join/..."
        case "GitHub Actions":
            return "https://github.com/owner/repo/actions"
        default:
            return "https://..."
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(existing == nil ? "Add Deployment / Store Link" : "Edit Deployment")
                .font(.system(size: 18, weight: .bold, design: .rounded))

            if existing == nil {
                HStack(spacing: 6) {
                    Text("Quick Preset:")
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundStyle(.secondary)
                    presetChip("Deployed URL", env: "Production", provider: "Deployed URL", placeholder: "https://")
                    presetChip("Play Store", env: "Play Store", provider: "Google Play Store", placeholder: "https://play.google.com/store/apps/details?id=")
                    presetChip("App Store", env: "App Store", provider: "App Store", placeholder: "https://apps.apple.com/app/")
                    presetChip("GitHub Actions", env: "CI/CD", provider: "GitHub Actions", placeholder: "https://github.com/")
                }
            }

            VStack(alignment: .leading, spacing: 12) {
                DevDockFormRow("Name") {
                    TextField("Name (e.g. Live Website, Google Play, App Store)", text: $name)
                        .textFieldStyle(DevDockTextFieldStyle())
                }
                DevDockFormRow("Category") {
                    DevDockSelectBox {
                        Picker("", selection: $environmentType) {
                            ForEach(envTypes, id: \.self) { Text($0).tag($0) }
                        }
                    }
                }
                DevDockFormRow("Provider") {
                    DevDockSelectBox {
                        Picker("", selection: $provider) {
                            ForEach(providers, id: \.self) { Text($0).tag($0) }
                        }
                    }
                }
                DevDockFormRow("URL") {
                    TextField(urlPlaceholder, text: $url)
                        .textFieldStyle(DevDockTextFieldStyle())
                }
                DevDockFormRow("Branch / Tag") {
                    TextField("Branch or version tag (optional)", text: $branch)
                        .textFieldStyle(DevDockTextFieldStyle())
                }
                DevDockFormRow("Status") {
                    DevDockSelectBox {
                        Picker("", selection: $status) {
                            ForEach(DeploymentStatus.allCases) { st in
                                Text(st.displayName).tag(st)
                            }
                        }
                    }
                }
                DevDockFormRow("Notes") {
                    TextField("Notes", text: $notes)
                        .textFieldStyle(DevDockTextFieldStyle())
                }
            }
            .padding(16)
            .background(Color.primary.opacity(0.03), in: RoundedRectangle(cornerRadius: DevDockMetrics.cardCornerRadius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: DevDockMetrics.cardCornerRadius, style: .continuous)
                    .strokeBorder(Color.primary.opacity(0.08), lineWidth: 1)
            )

            HStack {
                Spacer()
                Button("Cancel") { dismiss() }
                    .buttonStyle(DevDockSecondaryButtonStyle())
                Button("Save") {
                    let dep = DeploymentEnvironment(
                        id: existing?.id ?? UUID().uuidString,
                        projectId: projectId,
                        name: name.isEmpty ? environmentType : name,
                        environmentType: environmentType,
                        provider: provider,
                        url: url.trimmingCharacters(in: .whitespacesAndNewlines),
                        branch: branch.isEmpty ? nil : branch,
                        status: status,
                        lastDeployedAt: existing?.lastDeployedAt,
                        notes: notes,
                        createdAt: existing?.createdAt ?? Date()
                    )
                    try? store.saveDeployment(dep)
                    dismiss()
                }
                .buttonStyle(DevDockPrimaryButtonStyle())
                .disabled(url.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
        .padding(22)
        .frame(width: 540, height: existing == nil ? 490 : 450)
        .dismissOnEscape()
        .onAppear {
            if let seed = existing ?? prefill {
                name = seed.name
                environmentType = seed.environmentType
                provider = seed.provider
                url = seed.url
                branch = seed.branch ?? ""
                status = seed.status
                notes = seed.notes
            }
        }
    }

    private func presetChip(_ title: String, env: String, provider targetProvider: String, placeholder: String) -> some View {
        Button {
            if name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || providers.contains(name) || name == "Deployed URL" || name == "Play Store" || name == "App Store" || name == "GitHub Actions" {
                name = title
            }
            environmentType = env
            provider = targetProvider
            if url.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || url == "https://" || url.hasPrefix("https://play.google.com/store/apps/details?id=") && url.hasSuffix("=") || url.hasSuffix("/app/") || url == "https://github.com/" {
                url = placeholder
            }
        } label: {
            let isSelected = provider == targetProvider
            Text(title)
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(isSelected ? .white : .primary)
                .padding(.horizontal, 9)
                .padding(.vertical, 4)
                .devDockGlass(
                    in: Capsule(style: .continuous),
                    interactive: true,
                    tint: isSelected ? Color.accentColor.opacity(0.85) : nil,
                    fallbackFill: isSelected ? Color.accentColor : Color.primary.opacity(0.06),
                    fallbackBorder: isSelected ? Color.accentColor : Color.primary.opacity(0.10)
                )
        }
        .buttonStyle(.plain)
    }
}

struct ProjectLinkEditorSheet: View {
    let store: DevDockStore
    let projectId: String
    let existing: ProjectLink?

    @Environment(\.dismiss) private var dismiss
    @State private var title: String
    @State private var url: String
    @State private var type: ProjectLinkType
    @State private var description: String
    @State private var isPinned: Bool

    init(store: DevDockStore, projectId: String, existing: ProjectLink?) {
        self.store = store
        self.projectId = projectId
        self.existing = existing
        _title = State(initialValue: existing?.title ?? "")
        _url = State(initialValue: existing?.url ?? "")
        _type = State(initialValue: existing?.type ?? .documentation)
        _description = State(initialValue: existing?.description ?? "")
        _isPinned = State(initialValue: existing?.isPinned ?? false)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(existing == nil ? "Add Project Link" : "Edit Project Link")
                .font(.system(size: 18, weight: .bold, design: .rounded))

            VStack(alignment: .leading, spacing: 12) {
                DevDockFormRow("Title") {
                    TextField("Title (e.g. API Docs, Figma)", text: $title)
                        .textFieldStyle(DevDockTextFieldStyle())
                }
                DevDockFormRow("URL") {
                    TextField("URL (https://...)", text: $url)
                        .textFieldStyle(DevDockTextFieldStyle())
                        .onChange(of: url) { _, newValue in
                            if existing == nil && !newValue.isEmpty {
                                type = ProjectResourceService.inferLinkType(from: newValue)
                            }
                        }
                }
                DevDockFormRow("Type") {
                    DevDockSelectBox {
                        Picker("", selection: $type) {
                            ForEach(ProjectLinkType.allCases) { t in
                                Label(t.rawValue, systemImage: t.defaultIcon).tag(t)
                            }
                        }
                    }
                }
                DevDockFormRow("Description") {
                    TextField("Description (optional)", text: $description)
                        .textFieldStyle(DevDockTextFieldStyle())
                }
                Toggle("Pin to Project Overview", isOn: $isPinned)
                    .toggleStyle(DevDockCheckboxStyle())
                    .font(.system(size: 13))
            }
            .padding(16)
            .background(Color.primary.opacity(0.03), in: RoundedRectangle(cornerRadius: DevDockMetrics.cardCornerRadius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: DevDockMetrics.cardCornerRadius, style: .continuous)
                    .strokeBorder(Color.primary.opacity(0.08), lineWidth: 1)
            )

            HStack {
                Spacer()
                Button("Cancel") { dismiss() }
                    .buttonStyle(DevDockSecondaryButtonStyle())
                Button("Save") {
                    let link = ProjectLink(
                        id: existing?.id ?? UUID().uuidString,
                        projectId: projectId,
                        title: title.isEmpty ? type.rawValue : title,
                        url: url,
                        type: type,
                        description: description,
                        icon: type.defaultIcon,
                        isPinned: isPinned,
                        createdAt: existing?.createdAt ?? Date()
                    )
                    try? store.saveProjectLink(link)
                    dismiss()
                }
                .buttonStyle(DevDockPrimaryButtonStyle())
                .disabled(url.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
        .padding(22)
        .frame(width: 480, height: 360)
        .dismissOnEscape()
        .onAppear {
            if let existing {
                title = existing.title
                url = existing.url
                type = existing.type
                description = existing.description
                isPinned = existing.isPinned
            }
        }
    }
}

struct ImportCodeWorkspaceSheet: View {
    let store: DevDockStore
    let defaultProfileId: String?
    let onImported: () -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var parsed: ParsedCodeWorkspace? = nil
    @State private var workspaceName = ""
    @State private var selectedProfileId = ""
    @State private var selectedIdeId: String? = nil
    @State private var selectedCategoryId: String? = nil
    @State private var icon = "square.stack.3d.up.fill"
    @State private var alsoImportFoldersAsProjects = true
    @State private var errorMessage: String? = nil

    private var supportedWorkspaceIDEs: [IDEConfiguration] {
        store.installedIDEs.filter { ide in
            let n = ide.name.lowercased()
            return n.contains("antigravity") || n.contains("cursor") || n.contains("visual studio code") || n.contains("vscode")
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack(spacing: 12) {
                IconBadge(systemImage: "square.stack.3d.up.fill", color: .accentColor, size: 42)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Add .code-workspace to Profile")
                        .font(.system(size: 20, weight: .bold, design: .rounded))
                    Text("Link an Antigravity, Cursor, or VS Code .code-workspace inside a Profile.")
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                }
            }

            SurfaceCard(padding: 14, cornerRadius: DevDockMetrics.cardCornerRadius) {
                HStack(spacing: 12) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(parsed?.filePath ?? "No .code-workspace file selected")
                            .font(.system(size: 12, design: parsed == nil ? .default : .monospaced))
                            .foregroundStyle(parsed == nil ? .secondary : .primary)
                            .lineLimit(1)
                        if let parsed {
                            Text("\(parsed.folders.count) folder\(parsed.folders.count == 1 ? "" : "s") detected")
                                .font(.system(size: 11.5, weight: .semibold))
                                .foregroundStyle(.green)
                        }
                    }
                    Spacer()
                    Button("Choose .code-workspace…") {
                        pickWorkspaceFile()
                    }
                    .buttonStyle(DevDockSecondaryButtonStyle())
                }
            }

            if let errorMessage {
                Text(errorMessage)
                    .font(.system(size: 12))
                    .foregroundStyle(.red)
            }

            if let parsed {
                VStack(alignment: .leading, spacing: 12) {
                    DevDockFormRow("Profile") {
                        DevDockSelectBox {
                            Picker("", selection: $selectedProfileId) {
                                ForEach(store.workspaces.filter { !$0.isArchived }) { profile in
                                    Text(profile.name).tag(profile.id)
                                }
                            }
                        }
                    }
                    DevDockFormRow("Workspace Name") {
                        TextField("Name for this .code-workspace", text: $workspaceName)
                            .textFieldStyle(DevDockTextFieldStyle())
                    }
                    DevDockFormRow("Type / Category") {
                        DevDockSelectBox {
                            Picker("", selection: $selectedCategoryId) {
                                Text("None").tag(String?.none)
                                ForEach(store.categories) { cat in
                                    Label(cat.name, systemImage: cat.icon).tag(String?.some(cat.id))
                                }
                            }
                        }
                    }
                    DevDockFormRow("Icon") {
                        HStack(spacing: 10) {
                            IconBadge(systemImage: icon, color: .indigo, size: 32)
                            DevDockSelectBox {
                                Picker("", selection: $icon) {
                                    if icon.hasPrefix("/") {
                                        Text("Custom Image").tag(icon)
                                    }
                                    Label("Workspace Stack", systemImage: "square.stack.3d.up.fill").tag("square.stack.3d.up.fill")
                                    ForEach(ProjectSuggestionService.projectIconOptions, id: \.symbol) { option in
                                        Label(option.label, systemImage: option.symbol).tag(option.symbol)
                                    }
                                }
                            }
                            Button("Choose Image…") {
                                if let path = pickAndStoreCustomIconImage() {
                                    icon = path
                                }
                            }
                            .buttonStyle(DevDockSecondaryButtonStyle())
                        }
                    }
                    DevDockFormRow("Open With IDE") {
                        DevDockSelectBox {
                            Picker("", selection: $selectedIdeId) {
                                ForEach(supportedWorkspaceIDEs.isEmpty ? store.installedIDEs : supportedWorkspaceIDEs) { ide in
                                    Text(ide.name).tag(String?.some(ide.id))
                                }
                            }
                        }
                    }
                    Toggle("Also add each folder as an individual project in this Profile", isOn: $alsoImportFoldersAsProjects)
                        .toggleStyle(DevDockCheckboxStyle())
                        .font(.system(size: 12.5))
                }

                VStack(alignment: .leading, spacing: 6) {
                    Text("Folders in Workspace (\(parsed.folders.count))")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(.secondary)
                    ScrollView {
                        VStack(spacing: 6) {
                            ForEach(parsed.folders) { folder in
                                HStack(spacing: 8) {
                                    Image(systemName: folder.exists ? "folder.fill" : "exclamationmark.triangle.fill")
                                        .foregroundStyle(folder.exists ? Color.accentColor : .orange)
                                        .font(.system(size: 12))
                                    VStack(alignment: .leading, spacing: 1) {
                                        Text(folder.name)
                                            .font(.system(size: 12.5, weight: .medium))
                                        Text(folder.path)
                                            .font(.system(size: 10.5, design: .monospaced))
                                            .foregroundStyle(.secondary)
                                            .lineLimit(1)
                                    }
                                    Spacer()
                                }
                                .padding(8)
                                .background(Color.primary.opacity(0.04), in: RoundedRectangle(cornerRadius: DevDockMetrics.controlCornerRadius, style: .continuous))
                            }
                        }
                    }
                    .frame(maxHeight: 150)
                }
            }

            Spacer(minLength: 0)

            HStack {
                Spacer()
                Button("Cancel") { dismiss() }
                    .buttonStyle(DevDockSecondaryButtonStyle())
                Button("Add to Profile") {
                    guard let parsed else { return }
                    let targetProfile = selectedProfileId.isEmpty ? (store.workspaces.first?.id ?? "") : selectedProfileId
                    if (try? store.addCodeWorkspaceToProfile(
                        parsed: parsed,
                        profileId: targetProfile,
                        name: workspaceName,
                        ideId: selectedIdeId,
                        icon: icon,
                        categoryId: selectedCategoryId,
                        alsoImportFoldersAsProjects: alsoImportFoldersAsProjects
                    )) != nil {
                        onImported()
                        dismiss()
                    }
                }
                .buttonStyle(DevDockPrimaryButtonStyle())
                .disabled(parsed == nil)
            }
        }
        .padding(22)
        .frame(width: 560, height: parsed == nil ? 260 : 650)
        .dismissOnEscape()
        .onAppear {
            selectedProfileId = defaultProfileId ?? store.workspaces.first(where: { !$0.isArchived })?.id ?? ""
            selectedIdeId = supportedWorkspaceIDEs.first?.id ?? store.installedIDEs.first?.id
        }
    }

    private func pickWorkspaceFile() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = false
        panel.allowedContentTypes = [UTType(filenameExtension: "code-workspace") ?? .json]
        panel.prompt = "Select Workspace File"
        if panel.runModal() == .OK, let url = panel.url {
            do {
                let result = try IDEWorkspaceService.parseCodeWorkspace(at: url)
                parsed = result
                workspaceName = result.name
                if selectedCategoryId == nil {
                    selectedCategoryId = store.categories.first(where: { $0.name.localizedCaseInsensitiveContains("full stack") })?.id
                }
                errorMessage = nil
            } catch {
                errorMessage = error.localizedDescription
            }
        }
    }
}

struct EditIDEWorkspaceSheet: View {
    let store: DevDockStore
    let record: IDEWorkspaceRecord

    @Environment(\.dismiss) private var dismiss
    @State private var name: String
    @State private var profileId: String
    @State private var categoryId: String?
    @State private var ideId: String?
    @State private var icon: String

    init(store: DevDockStore, record: IDEWorkspaceRecord) {
        self.store = store
        self.record = record
        _name = State(initialValue: record.name)
        _profileId = State(initialValue: record.profileId)
        _categoryId = State(initialValue: record.categoryId)
        _ideId = State(initialValue: record.ideId)
        _icon = State(initialValue: record.icon)
    }

    private var supportedWorkspaceIDEs: [IDEConfiguration] {
        store.installedIDEs.filter { ide in
            let n = ide.name.lowercased()
            return n.contains("antigravity") || n.contains("cursor") || n.contains("visual studio code") || n.contains("vscode")
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack(spacing: 12) {
                IconBadge(systemImage: icon, color: .indigo, size: 42)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Edit IDE Workspace")
                        .font(.system(size: 20, weight: .bold, design: .rounded))
                    Text(record.filePath.replacingOccurrences(of: NSHomeDirectory(), with: "~"))
                        .font(.system(size: 11.5, design: .monospaced))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .truncationMode(.middle)
                }
            }

            VStack(alignment: .leading, spacing: 12) {
                DevDockFormRow("Workspace Name") {
                    TextField("Workspace name", text: $name)
                        .textFieldStyle(DevDockTextFieldStyle())
                }
                DevDockFormRow("Profile") {
                    DevDockSelectBox {
                        Picker("", selection: $profileId) {
                            ForEach(store.workspaces.filter { !$0.isArchived }) { ws in
                                Text(ws.name).tag(ws.id)
                            }
                        }
                    }
                }
                DevDockFormRow("Type / Category") {
                    DevDockSelectBox {
                        Picker("", selection: $categoryId) {
                            Text("None").tag(String?.none)
                            ForEach(store.categories) { cat in
                                Label(cat.name, systemImage: cat.icon).tag(String?.some(cat.id))
                            }
                        }
                    }
                }
                DevDockFormRow("Icon") {
                    HStack(spacing: 10) {
                        IconBadge(systemImage: icon, color: .indigo, size: 32)
                        DevDockSelectBox {
                            Picker("", selection: $icon) {
                                if icon.hasPrefix("/") {
                                    Text("Custom Image").tag(icon)
                                }
                                Label("Workspace Stack", systemImage: "square.stack.3d.up.fill").tag("square.stack.3d.up.fill")
                                ForEach(ProjectSuggestionService.projectIconOptions, id: \.symbol) { option in
                                    Label(option.label, systemImage: option.symbol).tag(option.symbol)
                                }
                            }
                        }
                        Button("Choose Image…") {
                            if let path = pickAndStoreCustomIconImage() {
                                icon = path
                            }
                        }
                        .buttonStyle(DevDockSecondaryButtonStyle())
                    }
                }
                DevDockFormRow("Open With IDE") {
                    DevDockSelectBox {
                        Picker("", selection: $ideId) {
                            ForEach(supportedWorkspaceIDEs.isEmpty ? store.installedIDEs : supportedWorkspaceIDEs) { ide in
                                Text(ide.name).tag(String?.some(ide.id))
                            }
                        }
                    }
                }
            }

            Spacer(minLength: 0)

            HStack {
                Spacer()
                Button("Cancel") { dismiss() }
                    .buttonStyle(DevDockSecondaryButtonStyle())
                Button("Save") {
                    var updated = record
                    let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
                    updated.name = trimmed.isEmpty ? record.name : trimmed
                    updated.profileId = profileId
                    updated.categoryId = categoryId
                    updated.ideId = ideId
                    updated.icon = icon
                    try? store.updateIDEWorkspaceRecord(updated)
                    dismiss()
                }
                .buttonStyle(DevDockPrimaryButtonStyle())
            }
        }
        .padding(22)
        .frame(width: 540, height: 420)
        .dismissOnEscape()
    }
}
