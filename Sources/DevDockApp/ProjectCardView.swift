import DevDockCore
import SwiftUI

enum ProjectCardStyle: String, CaseIterable, Identifiable {
    case standard = "Default"
    case compact = "Compact"
    case list = "List"

    var id: String { rawValue }

    var systemImage: String {
        switch self {
        case .standard: return "rectangle.grid.2x2"
        case .compact: return "square.grid.3x2"
        case .list: return "list.bullet"
        }
    }

    var helpText: String {
        switch self {
        case .standard: return "Default cards with description"
        case .compact: return "Compact cards without description"
        case .list: return "Compact list rows"
        }
    }
}

struct ProjectCardView: View {
    let store: DevDockStore
    let project: Project
    let showWorkspaceBadge: Bool
    var cardStyle: ProjectCardStyle = .standard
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
        let cornerRadius: CGFloat = cardStyle == .list ? DevDockMetrics.listRowCornerRadius : (cardStyle == .compact ? DevDockMetrics.compactCardCornerRadius : DevDockMetrics.cardCornerRadius)
        let gradientRadius: CGFloat = cardStyle == .list ? 140 : (cardStyle == .compact ? 160 : 210)

        Group {
            switch cardStyle {
            case .standard:
                standardLayout(resolvedStatus: resolvedStatus, statusColor: statusColor)
            case .compact:
                compactLayout(resolvedStatus: resolvedStatus, statusColor: statusColor)
            case .list:
                listLayout(resolvedStatus: resolvedStatus, statusColor: statusColor)
            }
        }
        .background(
            ZStack(alignment: .topLeading) {
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .fill(Color(nsColor: .controlBackgroundColor))

                RadialGradient(
                    colors: [
                        accentColor.opacity(isHovered ? (cardStyle == .list ? 0.22 : 0.36) : (cardStyle == .list ? 0.14 : 0.28)),
                        accentColor.opacity(cardStyle == .list ? 0.04 : 0.08),
                        .clear
                    ],
                    center: UnitPoint(x: cardStyle == .list ? 0.04 : 0.14, y: cardStyle == .list ? 0.5 : 0.16),
                    startRadius: 8,
                    endRadius: gradientRadius
                )
            }
        )
        .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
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
        .shadow(color: accentColor.opacity(isHovered ? 0.12 : 0.04), radius: cardStyle == .list ? 2 : 4, x: 0, y: 2)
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

    // MARK: - Layouts

    @ViewBuilder
    private func standardLayout(resolvedStatus: ProjectStatus, statusColor: Color) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            // Top Row: App Icon (left) + Dot Status Pill (top-right)
            HStack(alignment: .top) {
                IconBadge(systemImage: project.icon, color: accentColor, size: 52)
                Spacer()
                statusPill(resolvedStatus: resolvedStatus, statusColor: statusColor, compact: false)
            }

            // Title & Workspace • Category Subtitle (below icon)
            VStack(alignment: .leading, spacing: 4) {
                titleRow(fontSize: 17)
                subtitleRow(fontSize: 12.5)
            }

            // Description (2 lines)
            Text(project.description.isEmpty ? "No description added yet." : project.description)
                .font(.system(size: 12.5))
                .foregroundStyle(.secondary)
                .lineLimit(2)
                .frame(maxWidth: .infinity, minHeight: 34, alignment: .topLeading)

            // Borderless Metadata Row
            metadataRow(iconSize: 14, fontSize: 12)

            Divider()
                .opacity(0.35)

            // Bottom Footer: Timestamp + Borderless Star & More + Pill Open Button
            HStack(spacing: 10) {
                relativeTimeText(fontSize: 11.5)
                Spacer(minLength: 8)
                actionControls(compact: false)
            }
        }
        .padding(18)
    }

    @ViewBuilder
    private func compactLayout(resolvedStatus: ProjectStatus, statusColor: Color) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            // Header Row: Icon + Title/Subtitle + Status Dot Pill
            HStack(alignment: .top, spacing: 10) {
                IconBadge(systemImage: project.icon, color: accentColor, size: 40)

                VStack(alignment: .leading, spacing: 2) {
                    titleRow(fontSize: 14.5)
                    subtitleRow(fontSize: 11.5)
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                statusPill(resolvedStatus: resolvedStatus, statusColor: statusColor, compact: true)
            }

            // Compact Metadata Row
            metadataRow(iconSize: 13, fontSize: 11.5)

            Divider()
                .opacity(0.35)

            // Compact Footer
            HStack(spacing: 8) {
                relativeTimeText(fontSize: 11)
                Spacer(minLength: 6)
                actionControls(compact: true)
            }
        }
        .padding(13)
    }

    @ViewBuilder
    private func listLayout(resolvedStatus: ProjectStatus, statusColor: Color) -> some View {
        HStack(spacing: 12) {
            IconBadge(systemImage: project.icon, color: accentColor, size: 34)

            VStack(alignment: .leading, spacing: 2) {
                titleRow(fontSize: 14)
                HStack(spacing: 8) {
                    subtitleRow(fontSize: 11.5)
                    if let ide {
                        HStack(spacing: 4) {
                            IDEIconView(ide: ide, size: 12)
                            Text(ide.name)
                                .font(.system(size: 11, weight: .medium))
                                .foregroundStyle(.tertiary)
                                .lineLimit(1)
                        }
                    }
                    if repoCount > 0 {
                        HStack(spacing: 3) {
                            Image(systemName: "arrow.branch")
                                .font(.system(size: 10))
                                .foregroundStyle(.tertiary)
                            Text("\(repoCount)")
                                .font(.system(size: 11, weight: .medium))
                                .foregroundStyle(.tertiary)
                        }
                    }
                }
            }
            .frame(minWidth: 160, maxWidth: .infinity, alignment: .leading)

            statusPill(resolvedStatus: resolvedStatus, statusColor: statusColor, compact: true)

            relativeTimeText(fontSize: 11)
                .frame(minWidth: 88, alignment: .trailing)

            actionControls(compact: true)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
    }

    // MARK: - Shared Components

    @ViewBuilder
    private func statusPill(resolvedStatus: ProjectStatus, statusColor: Color, compact: Bool) -> some View {
        HStack(spacing: compact ? 5 : 6) {
            Circle()
                .fill(statusColor)
                .frame(width: compact ? 5.5 : 6, height: compact ? 5.5 : 6)
            Text(resolvedStatus.displayName)
                .font(.system(size: compact ? 10.5 : 11.5, weight: .medium))
                .foregroundStyle(statusColor)
                .lineLimit(1)
        }
        .padding(.horizontal, compact ? 8 : 10)
        .padding(.vertical, compact ? 3.5 : 5)
        .background(statusColor.opacity(0.10), in: Capsule(style: .continuous))
        .overlay(
            Capsule(style: .continuous)
                .strokeBorder(statusColor.opacity(0.28), lineWidth: 0.75)
        )
        .fixedSize(horizontal: true, vertical: false)
    }

    @ViewBuilder
    private func titleRow(fontSize: CGFloat) -> some View {
        HStack(alignment: .center, spacing: 5) {
            Text(project.name)
                .font(.system(size: fontSize, weight: .bold, design: .rounded))
                .lineLimit(1)
            if project.hasConfiguredDirectory && !project.isDirectoryValid {
                Image(systemName: "exclamationmark.triangle.fill")
                    .font(.system(size: max(10.5, fontSize - 5)))
                    .foregroundStyle(.orange)
                    .help("Configured local directory is missing")
            }
        }
    }

    @ViewBuilder
    private func subtitleRow(fontSize: CGFloat) -> some View {
        HStack(spacing: 4) {
            if showWorkspaceBadge, let workspace {
                Text(workspace.name)
                    .font(.system(size: fontSize, weight: .medium))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            if let category {
                Text(showWorkspaceBadge && workspace != nil ? "•  \(category.name)" : category.name)
                    .font(.system(size: fontSize))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
        }
    }

    @ViewBuilder
    private func metadataRow(iconSize: CGFloat, fontSize: CGFloat) -> some View {
        HStack(spacing: 12) {
            if let ide {
                HStack(spacing: 5) {
                    IDEIconView(ide: ide, size: iconSize)
                    Text(ide.name)
                        .font(.system(size: fontSize, weight: .medium))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }

            if repoCount > 0 {
                HStack(spacing: 4) {
                    Image(systemName: "arrow.branch")
                        .font(.system(size: max(10, fontSize - 1), weight: .medium))
                        .foregroundStyle(.secondary)
                    Text("\(repoCount) repo\(repoCount == 1 ? "" : "s")")
                        .font(.system(size: fontSize, weight: .medium))
                        .foregroundStyle(.secondary)
                }
            }

            Spacer(minLength: 0)
        }
    }

    @ViewBuilder
    private func relativeTimeText(fontSize: CGFloat) -> some View {
        Group {
            if let lastOpened = project.lastOpenedAt {
                Text("Opened \(lastOpened.relativeFormatted)")
            } else {
                Text("Updated \(project.updatedAt.relativeFormatted)")
            }
        }
        .font(.system(size: fontSize))
        .foregroundStyle(.secondary)
        .lineLimit(1)
        .fixedSize(horizontal: true, vertical: false)
    }

    @ViewBuilder
    private func actionControls(compact: Bool) -> some View {
        HStack(spacing: compact ? 8 : 10) {
            let landingURL = store.resolvedLandingPageURL(for: project)

            Button {
                store.openProjectLandingPage(project)
            } label: {
                Image(systemName: "globe")
                    .font(.system(size: compact ? 12.5 : 13.5, weight: .medium))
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
                    .font(.system(size: compact ? 13 : 14))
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
                    .font(.system(size: compact ? 13 : 14, weight: .semibold))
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
                    .font(.system(size: compact ? 11.5 : 12.5, weight: .semibold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, compact ? 12 : 16)
                    .frame(height: compact ? 24 : 28)
                    .devDockGlass(
                        in: Capsule(style: .continuous),
                        interactive: true,
                        tint: Color.accentColor.opacity(0.74),
                        fallbackFill: Color.accentColor,
                        fallbackBorder: Color.white.opacity(0.18),
                        borderWidth: 0.75
                    )
            }
            .buttonStyle(.plain)
        }
    }
}
