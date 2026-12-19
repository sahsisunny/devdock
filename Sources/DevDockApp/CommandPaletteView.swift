import DevDockCore
import SwiftUI

struct CommandPaletteView: View {
    let store: DevDockStore
    let onSelectProject: (Project) -> Void
    let onSelectWorkspace: (Workspace) -> Void
    @Binding var isPresented: Bool

    @State private var query = ""
    @State private var aiMatchedProjects: [Project]? = nil
    @State private var isSearchingWithAI = false
    @FocusState private var isFocused: Bool

    private var matchingProjects: [Project] {
        if let aiMatchedProjects, !query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return aiMatchedProjects
        }
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let active = store.projects.filter { $0.status != .archived }
        if q.isEmpty {
            return Array(active.prefix(8))
        }
        return active.filter {
            $0.name.lowercased().contains(q)
            || $0.description.lowercased().contains(q)
            || $0.tags.contains(where: { $0.lowercased().contains(q) })
        }
    }

    private var matchingWorkspaces: [Workspace] {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let active = store.workspaces.filter { !$0.isArchived }
        if q.isEmpty { return [] }
        return active.filter { $0.name.lowercased().contains(q) }
    }

    var body: some View {
        ZStack {
            Color.black.opacity(0.32)
                .ignoresSafeArea()
                .onTapGesture { isPresented = false }

            VStack(spacing: 0) {
                HStack(spacing: 10) {
                    Image(systemName: "magnifyingglass")
                        .font(.system(size: 16, weight: .medium))
                        .foregroundStyle(.secondary)
                    TextField("Jump to project, workspace, or ask Apple Intelligence…", text: $query)
                        .textFieldStyle(.plain)
                        .font(.system(size: 15))
                        .focused($isFocused)
                        .onChange(of: query) { _, _ in
                            aiMatchedProjects = nil
                        }
                    if !query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                        Button {
                            Task {
                                isSearchingWithAI = true
                                let active = store.projects.filter { $0.status != .archived }
                                aiMatchedProjects = await ProjectSuggestionService.rankProjectsForQuery(query, projects: active)
                                isSearchingWithAI = false
                            }
                        } label: {
                            if isSearchingWithAI {
                                ProgressView().controlSize(.small)
                            } else {
                                Label("AI Match", systemImage: "sparkles")
                                    .font(.system(size: 11, weight: .semibold))
                            }
                        }
                        .buttonStyle(DevDockSecondaryButtonStyle())
                        .controlSize(.small)
                    }
                    Text("ESC")
                        .font(.system(size: 10, weight: .bold, design: .monospaced))
                        .foregroundStyle(.secondary)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 3)
                        .background(Color.primary.opacity(0.08), in: RoundedRectangle(cornerRadius: DevDockMetrics.chipCornerRadius, style: .continuous))
                }
                .padding(16)

                Divider()

                ScrollView {
                    VStack(alignment: .leading, spacing: 4) {
                        if !matchingWorkspaces.isEmpty {
                            Text("PROFILES")
                                .font(.system(size: 10, weight: .bold))
                                .foregroundStyle(.secondary)
                                .padding(.horizontal, 12)
                                .padding(.top, 8)

                            ForEach(matchingWorkspaces) { ws in
                                Button {
                                    onSelectWorkspace(ws)
                                    isPresented = false
                                } label: {
                                    HStack(spacing: 10) {
                                        CompactIconView(icon: ws.icon, color: Color(hex: ws.colorHex), size: 18)
                                        Text(ws.name)
                                            .font(.system(size: 13.5, weight: .medium))
                                        Spacer()
                                        Text("Switch Profile")
                                            .font(.system(size: 11))
                                            .foregroundStyle(.secondary)
                                    }
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 8)
                                    .contentShape(Rectangle())
                                }
                                .buttonStyle(.plain)
                            }
                        }

                        Text("PROJECTS")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundStyle(.secondary)
                            .padding(.horizontal, 12)
                            .padding(.top, 8)

                        if matchingProjects.isEmpty {
                            Text("No matching projects")
                                .font(.system(size: 13))
                                .foregroundStyle(.secondary)
                                .padding(12)
                        } else {
                            ForEach(matchingProjects) { project in
                                HStack(spacing: 10) {
                                    Image(systemName: project.icon)
                                        .foregroundStyle(Color.accentColor)
                                        .frame(width: 20)
                                    VStack(alignment: .leading, spacing: 1) {
                                        Text(project.name)
                                            .font(.system(size: 13.5, weight: .semibold))
                                        if let ws = store.workspaces.first(where: { $0.id == project.workspaceId }) {
                                            Text(ws.name)
                                                .font(.system(size: 11))
                                                .foregroundStyle(.secondary)
                                        }
                                    }
                                    Spacer()
                                    if project.hasConfiguredDirectory && project.ideId != nil {
                                        Button("Open IDE") {
                                            store.openProjectInIDE(project)
                                            isPresented = false
                                        }
                                        .buttonStyle(DevDockPrimaryButtonStyle(compact: true))
                                    }
                                    Button("Inspect") {
                                        onSelectProject(project)
                                        isPresented = false
                                    }
                                    .buttonStyle(DevDockSecondaryButtonStyle(compact: true))
                                }
                                .padding(.horizontal, 12)
                                .padding(.vertical, 8)
                            }
                        }
                    }
                    .padding(.bottom, 10)
                }
                .frame(maxHeight: 340)
            }
            .frame(width: 560)
            .devDockGlass(
                in: RoundedRectangle(cornerRadius: DevDockMetrics.modalCornerRadius, style: .continuous),
                fallbackFill: Material.regular,
                fallbackBorder: Color.primary.opacity(0.12)
            )
            .shadow(color: .black.opacity(0.25), radius: 28, x: 0, y: 12)
        }
        .onAppear { isFocused = true }
        .onExitCommand { isPresented = false }
    }
}
