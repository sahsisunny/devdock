import DevDockCore
import SwiftUI

struct ProjectCardView: View {
    let store: DevDockStore
    let project: Project
    let showWorkspaceBadge: Bool
    let onSelect: () -> Void

    @State private var isHovered = false

    private var workspace: Workspace? {
        store.workspaces.first(where: { $0.id == project.workspaceId })
    }

    private var category: ProjectCategory? {
        store.categories.first(where: { $0.id == project.categoryId })
    }

    private var ide: IDEConfiguration? {
        store.ideConfigurations.first(where: { $0.id == project.ideId })
    }

    private var repoCount: Int {
        store.repositories(for: project.id).count
    }

    @MainActor
    private var accentColor: Color {
        if let dominant = DevDockImageCache.shared.dominantAccentColor(for: project.icon) {
            return dominant
        }
        if let hex = workspace?.colorHex {
            return Color(hex: hex)
        }
        return Color(hex: project.status.colorHex)
    }

    var body: some View {
        let resolvedStatus = store.resolvedStatus(for: project)
        let statusColor = Color(hex: resolvedStatus.colorHex)

        VStack(alignment: .leading, spacing: 14) {
            // Top Row: App Icon (left) + Dot Status Pill (top-right)
            HStack(alignment: .top) {
                IconBadge(systemImage: project.icon, color: accentColor, size: 52)

                Spacer()

                HStack(spacing: 6) {
                    Circle()
                        .fill(statusColor)
                        .frame(width: 6, height: 6)
                    Text(resolvedStatus.displayName)
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundStyle(statusColor)
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(statusColor.opacity(0.10), in: Capsule(style: .continuous))
                .overlay(
                    Capsule(style: .continuous)
                        .strokeBorder(statusColor.opacity(0.28), lineWidth: 0.75)
                )
            }

            // Title & Workspace • Category Subtitle (below icon)
            VStack(alignment: .leading, spacing: 4) {
                HStack(alignment: .center, spacing: 6) {
                    Text(project.name)
                        .font(.system(size: 17, weight: .bold, design: .rounded))
                        .lineLimit(1)
                    if project.hasConfiguredDirectory && !project.isDirectoryValid {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .font(.system(size: 11.5))
                            .foregroundStyle(.orange)
                            .help("Configured local directory is missing")
                    }
                }

                HStack(spacing: 5) {
                    if showWorkspaceBadge, let workspace {
                        Text(workspace.name)
                            .font(.system(size: 12.5, weight: .medium))
                            .foregroundStyle(.secondary)
                    }
                    if let category {
                        Text(showWorkspaceBadge && workspace != nil ? "•  \(category.name)" : category.name)
                            .font(.system(size: 12.5))
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                }
            }

            // Description (2 lines)
            Text(project.description.isEmpty ? "No description added yet." : project.description)
                .font(.system(size: 12.5))
                .foregroundStyle(.secondary)
                .lineLimit(2)
                .frame(maxWidth: .infinity, minHeight: 34, alignment: .topLeading)

            // Borderless Metadata Row
            HStack(spacing: 14) {
                if let ide {
                    HStack(spacing: 6) {
                        IDEIconView(ide: ide, size: 14)
                        Text(ide.name)
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(.secondary)
                    }
                }

                if repoCount > 0 {
                    HStack(spacing: 5) {
                        Image(systemName: "arrow.branch")
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(.secondary)
                        Text("\(repoCount) repo\(repoCount == 1 ? "" : "s")")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(.secondary)
                    }
                }

                Spacer(minLength: 0)
            }

            Divider()
                .opacity(0.35)

            // Bottom Footer: Timestamp + Borderless Star & More + Pill Open Button
            HStack(spacing: 10) {
                Group {
                    if let lastOpened = project.lastOpenedAt {
                        Text("Opened \(lastOpened.relativeFormatted)")
                    } else {
                        Text("Updated \(project.updatedAt.relativeFormatted)")
                    }
                }
                .font(.system(size: 11.5))
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .fixedSize(horizontal: true, vertical: false)

                Spacer(minLength: 8)

                HStack(spacing: 10) {
                    let landingURL = store.resolvedLandingPageURL(for: project)

                    Button {
                        store.openProjectLandingPage(project)
                    } label: {
                        Image(systemName: "globe")
                            .font(.system(size: 13.5, weight: .medium))
                            .foregroundStyle(landingURL != nil ? Color.accentColor : Color.secondary)
                    }
                    .buttonStyle(.plain)
                    .disabled(landingURL == nil)
                    .opacity(landingURL == nil ? 0.4 : 1.0)
                    .help(landingURL != nil ? "Open Landing Page (\(landingURL!.absoluteString))" : "No Landing Page URL set — configure in Project Settings")

                    Button {
                        try? store.toggleFavorite(project)
                    } label: {
                        Image(systemName: project.isFavorite ? "star.fill" : "star")
                            .font(.system(size: 14))
                            .foregroundStyle(project.isFavorite ? .yellow : .secondary)
                    }
                    .buttonStyle(.plain)
                    .help(project.isFavorite ? "Remove from Favorites" : "Add to Favorites")

                    Menu {
                        Button {
                            store.openProjectInIDE(project)
                        } label: {
                            Label("Open in IDE", systemImage: "play.fill")
                        }
                        .disabled(!project.hasConfiguredDirectory || project.ideId == nil)

                        if project.hasConfiguredDirectory {
                            Button {
                                store.openProjectInFinder(project)
                            } label: {
                                Label("Reveal in Finder", systemImage: "folder")
                            }
                            Button {
                                store.openProjectInTerminal(project)
                            } label: {
                                Label("Open in Terminal", systemImage: "terminal")
                            }
                            if store.isProjectOutsideRoot(project) {
                                Button {
                                    _ = try? store.moveProjectDirectory(project)
                                } label: {
                                    Label("Move Folder to Root", systemImage: "folder.badge.gearshape")
                                }
                            }
                            if project.ideId != nil {
                                Button {
                                    promptAndCreateShortcut(store: store, project: project)
                                } label: {
                                    Label("Create Shortcut…", systemImage: "arrow.up.forward.app")
                                }
                            }
                        }

                        Divider()

                        Button {
                            onSelect()
                        } label: {
                            Label("Open Command Center", systemImage: "macwindow")
                        }

                        Button {
                            try? store.toggleFavorite(project)
                        } label: {
                            Label(project.isFavorite ? "Unfavorite" : "Favorite", systemImage: project.isFavorite ? "star.slash" : "star")
                        }

                        Divider()

                        Menu("Change Status") {
                            ForEach(store.statuses) { status in
                                Button {
                                    var updated = project
                                    updated.status = status
                                    try? store.updateProject(updated, previousStatus: project.status)
                                } label: {
                                    Label(status.displayName, systemImage: status.systemImage)
                                }
                            }
                        }

                        let otherWorkspaces = store.workspaces.filter { !$0.isArchived && $0.id != project.workspaceId }
                        if !otherWorkspaces.isEmpty {
                            Menu("Move to Profile") {
                                ForEach(otherWorkspaces) { ws in
                                    Button {
                                        try? store.moveProject(project, toWorkspaceId: ws.id)
                                    } label: {
                                        Label(ws.name, systemImage: ws.icon)
                                    }
                                }
                            }
                        }
                    } label: {
                        Image(systemName: "ellipsis")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(.secondary)
                            .contentShape(Rectangle())
                    }
                    .menuStyle(.borderlessButton)
                    .menuIndicator(.hidden)
                    .fixedSize()

                    Button {
                        if project.hasConfiguredDirectory && project.ideId != nil {
                            store.openProjectInIDE(project)
                        } else {
                            onSelect()
                        }
                    } label: {
                        Text(project.hasConfiguredDirectory && project.ideId != nil ? "Open" : "Inspect")
                            .font(.system(size: 12.5, weight: .semibold))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 16)
                            .frame(height: 28)
                            .background(Capsule(style: .continuous).fill(Color.accentColor))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .padding(18)
        .background(
            ZStack(alignment: .topLeading) {
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(Color(nsColor: .controlBackgroundColor))

                RadialGradient(
                    colors: [accentColor.opacity(isHovered ? 0.36 : 0.28), accentColor.opacity(0.08), .clear],
                    center: UnitPoint(x: 0.14, y: 0.16),
                    startRadius: 8,
                    endRadius: 210
                )
            }
        )
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .strokeBorder(
                    LinearGradient(
                        colors: [
                            accentColor.opacity(isHovered ? 0.70 : 0.30),
                            Color.primary.opacity(isHovered ? 0.22 : 0.10)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: isHovered ? 1.25 : 1
                )
        )
        .shadow(color: accentColor.opacity(isHovered ? 0.12 : 0.04), radius: 4, x: 0, y: 2)
        .contentShape(Rectangle())
        .draggable(project.id)
        .onTapGesture(count: 2) {
            onSelect()
        }
        .onTapGesture {
            onSelect()
        }
        .onHover { hovering in
            isHovered = hovering
        }
    }
}
