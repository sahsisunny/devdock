import AppKit
import DevDockCore
import SwiftUI

// MARK: - Project Notes View

struct ProjectNotesView: View {
    let store: DevDockStore
    let project: Project

    @State private var selectedFilter: NoteFilter = .all
    @State private var searchText: String = ""

    @State private var isComposerPresented = false
    @State private var newTitle = ""
    @State private var newContent = ""
    @State private var newColorHex = NoteAccentColor.purple.rawValue
    @State private var newIsPinned = false
    @State private var newTagsText = ""

    private var notes: [ProjectNote] {
        store.notes(for: project.id)
    }

    private var pinnedCount: Int {
        notes.filter(\.isPinned).count
    }

    private var availableTags: [String] {
        var seen = Set<String>()
        var result: [String] = []
        for note in notes {
            for tag in note.tags {
                let normalized = tag.trimmingCharacters(in: .whitespacesAndNewlines)
                let key = normalized.lowercased()
                if !normalized.isEmpty, !seen.contains(key) {
                    seen.insert(key)
                    result.append(normalized)
                }
            }
        }
        return result.sorted { $0.localizedCaseInsensitiveCompare($1) == .orderedAscending }
    }

    private var activeFilter: NoteFilter {
        if case .tag(let tag) = selectedFilter,
           !availableTags.contains(where: { $0.caseInsensitiveCompare(tag) == .orderedSame }) {
            return .all
        }
        return selectedFilter
    }

    private var filteredNotes: [ProjectNote] {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        return notes.filter { note in
            let matchesFilter: Bool
            switch activeFilter {
            case .all:
                matchesFilter = true
            case .pinned:
                matchesFilter = note.isPinned
            case .tag(let tag):
                matchesFilter = note.tags.contains { $0.caseInsensitiveCompare(tag) == .orderedSame }
            }

            guard matchesFilter else { return false }
            guard !query.isEmpty else { return true }

            return note.title.localizedCaseInsensitiveContains(query)
                || note.content.localizedCaseInsensitiveContains(query)
                || note.tags.contains { $0.localizedCaseInsensitiveContains(query) }
        }
    }

    private var canSaveNewNote: Bool {
        !newTitle.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            || !newContent.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            headerBar

            if !notes.isEmpty {
                filterAndSearchBar
            }

            if isComposerPresented {
                inlineComposerCard
                    .transition(.opacity.combined(with: .move(edge: .top)))
            }

            if notes.isEmpty && !isComposerPresented {
                emptyStateCard
            } else if !notes.isEmpty && filteredNotes.isEmpty {
                noMatchesCard
            } else if !filteredNotes.isEmpty {
                LazyVGrid(
                    columns: [GridItem(.adaptive(minimum: 340), spacing: 14, alignment: .top)],
                    spacing: 14
                ) {
                    ForEach(filteredNotes) { note in
                        ProjectNoteCardView(
                            store: store,
                            project: project,
                            note: note,
                            onSelectTag: { tag in
                                withAnimation(.easeInOut(duration: 0.16)) {
                                    selectedFilter = .tag(tag)
                                }
                            }
                        )
                    }
                }
            }
        }
        .onChange(of: project.id) { _, _ in
            selectedFilter = .all
            searchText = ""
            resetComposer()
            isComposerPresented = false
        }
    }

    // MARK: - Header & Filters

    private var headerBar: some View {
        HStack(alignment: .center, spacing: 12) {
            SectionHeader(title: "Project Notes", systemImage: "note.text", color: .purple, count: notes.count)
            Spacer()
            if isComposerPresented {
                Button("Close Composer") {
                    withAnimation(.easeInOut(duration: 0.18)) {
                        isComposerPresented = false
                    }
                }
                .buttonStyle(DevDockSecondaryButtonStyle(compact: true))
            } else {
                Button {
                    openComposer(template: nil)
                } label: {
                    Label("New Note", systemImage: "plus")
                }
                .buttonStyle(DevDockPrimaryButtonStyle(compact: true))
            }
        }
    }

    private var filterAndSearchBar: some View {
        HStack(alignment: .center, spacing: 10) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    FilterChip(
                        title: "All",
                        color: .purple,
                        isSelected: activeFilter == .all
                    ) {
                        selectedFilter = .all
                    }

                    FilterChip(
                        title: pinnedCount > 0 ? "Pinned (\(pinnedCount))" : "Pinned",
                        systemImage: "pin.fill",
                        color: .purple,
                        isSelected: activeFilter == .pinned
                    ) {
                        selectedFilter = (activeFilter == .pinned) ? .all : .pinned
                    }

                    ForEach(availableTags, id: \.self) { tag in
                        FilterChip(
                            title: "#\(tag)",
                            color: .purple,
                            isSelected: activeFilter == .tag(tag)
                        ) {
                            selectedFilter = (activeFilter == .tag(tag)) ? .all : .tag(tag)
                        }
                    }
                }
                .padding(.vertical, 1)
            }

            if notes.count >= 2 {
                HStack(spacing: 6) {
                    Image(systemName: "magnifyingglass")
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundStyle(.secondary)
                    TextField("Search notes...", text: $searchText)
                        .textFieldStyle(.plain)
                        .font(.system(size: 12.5))
                        .frame(width: 155)
                    if !searchText.isEmpty {
                        Button {
                            searchText = ""
                        } label: {
                            Image(systemName: "xmark.circle.fill")
                                .font(.system(size: 11.5))
                                .foregroundStyle(.secondary)
                        }
                        .buttonStyle(.plain)
                        .help("Clear note search")
                    }
                }
                .padding(.horizontal, 10)
                .frame(height: 30)
                .devDockGlass(
                    in: Capsule(style: .continuous),
                    interactive: false,
                    fallbackFill: Color(nsColor: .textBackgroundColor),
                    fallbackBorder: Color.primary.opacity(0.12)
                )
            }
        }
    }

    // MARK: - Inline Composer

    private var inlineComposerCard: some View {
        SurfaceCard(
            padding: 16,
            cornerRadius: DevDockMetrics.cardCornerRadius,
            isHighlighted: true,
            topAccentColor: Color(hex: newColorHex)
        ) {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 10) {
                    Image(systemName: "square.and.pencil")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(Color(hex: newColorHex))
                    Text("New Note")
                        .font(.system(size: 14, weight: .semibold))

                    Spacer()

                    Button {
                        newIsPinned.toggle()
                    } label: {
                        HStack(spacing: 5) {
                            Image(systemName: newIsPinned ? "pin.fill" : "pin")
                                .font(.system(size: 11, weight: .semibold))
                            Text("Pin Note")
                                .font(.system(size: 11.5, weight: .medium))
                        }
                        .foregroundStyle(newIsPinned ? Color(hex: newColorHex) : .secondary)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .devDockGlass(
                            in: Capsule(style: .continuous),
                            interactive: true,
                            tint: newIsPinned ? Color(hex: newColorHex).opacity(0.22) : nil,
                            fallbackFill: newIsPinned ? Color(hex: newColorHex).opacity(0.14) : Color.primary.opacity(0.05),
                            fallbackBorder: newIsPinned ? Color(hex: newColorHex).opacity(0.35) : Color.primary.opacity(0.08)
                        )
                    }
                    .buttonStyle(.plain)
                }

                HStack(spacing: 10) {
                    TextField("Note title...", text: $newTitle)
                        .textFieldStyle(DevDockTextFieldStyle())

                    NoteColorPicker(selectedHex: $newColorHex)
                }

                // Quick templates
                HStack(spacing: 8) {
                    Text("Templates:")
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundStyle(.secondary)

                    ForEach(NoteTemplate.allCases) { template in
                        Button {
                            applyTemplateToComposer(template)
                        } label: {
                            Label(template.rawValue, systemImage: "plus")
                                .font(.system(size: 11.5, weight: .medium))
                        }
                        .buttonStyle(DevDockSecondaryButtonStyle(compact: true))
                    }
                    Spacer()
                }

                NoteEditorBox(
                    text: $newContent,
                    placeholder: "Supports interactive checklists: - [ ] Task item",
                    minHeight: 110
                )

                HStack(spacing: 10) {
                    TextField("Tags (e.g. todo, architecture, env)", text: $newTagsText)
                        .textFieldStyle(DevDockTextFieldStyle())

                    Button("Cancel") {
                        withAnimation(.easeInOut(duration: 0.16)) {
                            resetComposer()
                            isComposerPresented = false
                        }
                    }
                    .buttonStyle(DevDockSecondaryButtonStyle(compact: true))

                    Button("Save Note") {
                        saveNewNote()
                    }
                    .buttonStyle(DevDockPrimaryButtonStyle(compact: true))
                    .disabled(!canSaveNewNote)
                }
            }
        }
    }

    // MARK: - Empty & No-Match States

    private var emptyStateCard: some View {
        SurfaceCard(padding: 20, cornerRadius: DevDockMetrics.cardCornerRadius) {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 12) {
                    IconBadge(systemImage: "note.text.badge.plus", color: .purple, size: 38)
                    VStack(alignment: .leading, spacing: 3) {
                        Text("Capture Multiple Notes for \(project.name)")
                            .font(.system(size: 14, weight: .semibold))
                        Text("Keep pinned checklists, architecture decisions, and environment setup side by side.")
                            .font(.system(size: 12.5))
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                }

                HStack(spacing: 8) {
                    Button {
                        openComposer(template: nil)
                    } label: {
                        Label("Blank Note", systemImage: "doc.text")
                    }
                    .buttonStyle(DevDockSecondaryButtonStyle(compact: true))

                    Button {
                        openComposer(template: .checklist)
                    } label: {
                        Label("Todo Checklist", systemImage: NoteTemplate.checklist.systemImage)
                    }
                    .buttonStyle(DevDockSecondaryButtonStyle(compact: true))

                    Button {
                        openComposer(template: .decision)
                    } label: {
                        Label("Architecture Decision", systemImage: NoteTemplate.decision.systemImage)
                    }
                    .buttonStyle(DevDockSecondaryButtonStyle(compact: true))
                }
            }
        }
    }

    private var noMatchesCard: some View {
        SurfaceCard(padding: 22, cornerRadius: DevDockMetrics.cardCornerRadius) {
            HStack(spacing: 12) {
                Image(systemName: "line.3.horizontal.decrease.circle")
                    .font(.system(size: 20))
                    .foregroundStyle(.secondary)
                VStack(alignment: .leading, spacing: 2) {
                    Text("No notes match the current filter")
                        .font(.system(size: 13.5, weight: .semibold))
                    Text("Try clearing the search query or switching back to all notes.")
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Button("Clear Filters") {
                    selectedFilter = .all
                    searchText = ""
                }
                .buttonStyle(DevDockSecondaryButtonStyle(compact: true))
            }
        }
    }

    // MARK: - Composer Actions

    private func openComposer(template: NoteTemplate?) {
        resetComposer()
        if let template {
            newTitle = template.defaultTitle
            newContent = template.bodySnippet
            newColorHex = template.defaultColorHex
            newTagsText = template.defaultTags
        }
        withAnimation(.easeInOut(duration: 0.18)) {
            isComposerPresented = true
        }
    }

    private func applyTemplateToComposer(_ template: NoteTemplate) {
        if newTitle.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            newTitle = template.defaultTitle
        }
        if newTagsText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            newTagsText = template.defaultTags
        }
        let trimmedContent = newContent.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmedContent.isEmpty {
            newContent = template.bodySnippet
        } else {
            newContent = trimmedContent + "\n\n" + template.bodySnippet
        }
    }

    private func saveNewNote() {
        let parsedTags = NoteParser.parseTags(from: newTagsText)
        let titleToSave = newTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        do {
            let created = try store.createNote(
                projectId: project.id,
                title: titleToSave,
                content: newContent,
                colorHex: newColorHex,
                isPinned: newIsPinned,
                tags: parsedTags
            )
            store.lastBannerMessage = DevDockStore.BannerMessage(
                title: "Note Saved",
                detail: "Added \"\(created.title)\" to \(project.name).",
                isError: false
            )
            withAnimation(.easeInOut(duration: 0.16)) {
                resetComposer()
                isComposerPresented = false
            }
        } catch {
            store.lastBannerMessage = DevDockStore.BannerMessage(
                title: "Could Not Save Note",
                detail: error.localizedDescription,
                isError: true
            )
        }
    }

    private func resetComposer() {
        newTitle = ""
        newContent = ""
        newColorHex = NoteAccentColor.purple.rawValue
        newIsPinned = false
        newTagsText = ""
    }
}

// MARK: - Interactive Note Card

private struct ProjectNoteCardView: View {
    let store: DevDockStore
    let project: Project
    let note: ProjectNote
    let onSelectTag: (String) -> Void

    @State private var isEditing = false
    @State private var editTitle = ""
    @State private var editContent = ""
    @State private var editColorHex = NoteAccentColor.purple.rawValue
    @State private var editTagsText = ""

    @State private var isConfirmingDelete = false
    @State private var didJustCopy = false

    @State private var isAddingChecklistItem = false
    @State private var newChecklistItemText = ""

    private var accentColor: Color {
        Color(hex: isEditing ? editColorHex : note.colorHex)
    }

    private var parsedBlocks: [NoteContentBlock] {
        NoteParser.parseBlocks(from: note.content)
    }

    private var checklistStats: (completed: Int, total: Int)? {
        NoteParser.checklistProgress(in: note.content)
    }

    var body: some View {
        SurfaceCard(
            padding: 14,
            cornerRadius: DevDockMetrics.cardCornerRadius,
            isHighlighted: isEditing,
            topAccentColor: accentColor
        ) {
            VStack(alignment: .leading, spacing: 10) {
                if isEditing {
                    editHeader
                    editBody
                } else {
                    readHeader
                    if isConfirmingDelete {
                        deleteConfirmationBar
                    }
                    readBody
                    if checklistStats != nil {
                        inlineChecklistAdder
                    }
                    if !note.tags.isEmpty {
                        tagsFooter
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    // MARK: - Read Mode

    private var readHeader: some View {
        HStack(alignment: .top, spacing: 8) {
            Button {
                do {
                    try store.toggleNotePin(note)
                } catch {
                    store.lastBannerMessage = DevDockStore.BannerMessage(
                        title: "Could Not Update Pin",
                        detail: error.localizedDescription,
                        isError: true
                    )
                }
            } label: {
                Image(systemName: note.isPinned ? "pin.fill" : "pin")
                    .font(.system(size: 12.5, weight: .semibold))
                    .foregroundStyle(note.isPinned ? accentColor : .secondary)
                    .frame(width: 24, height: 24)
                    .devDockGlass(
                        in: Capsule(style: .continuous),
                        interactive: true,
                        tint: note.isPinned ? accentColor.opacity(0.22) : nil,
                        fallbackFill: note.isPinned ? accentColor.opacity(0.14) : Color.primary.opacity(0.05),
                        fallbackBorder: note.isPinned ? accentColor.opacity(0.30) : Color.primary.opacity(0.08)
                    )
            }
            .buttonStyle(.plain)
            .help(note.isPinned ? "Unpin note" : "Pin note")

            VStack(alignment: .leading, spacing: 2) {
                Text(note.title)
                    .font(.system(size: 14, weight: .semibold))
                    .lineLimit(2)
                    .textSelection(.enabled)

                HStack(spacing: 8) {
                    Text(note.updatedAt.relativeFormatted)
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)

                    if let stats = checklistStats {
                        HStack(spacing: 4) {
                            Image(systemName: stats.completed == stats.total ? "checkmark.circle.fill" : "checklist")
                                .font(.system(size: 10, weight: .semibold))
                            Text("\(stats.completed)/\(stats.total)")
                                .font(.system(size: 10.5, weight: .semibold))
                        }
                        .foregroundStyle(stats.completed == stats.total ? .green : accentColor)
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            HStack(spacing: 6) {
                Button {
                    copyNoteToPasteboard()
                } label: {
                    Image(systemName: didJustCopy ? "checkmark" : "doc.on.doc")
                        .foregroundStyle(didJustCopy ? Color.green : Color.primary)
                }
                .buttonStyle(DevDockIconButtonStyle(size: 28))
                .help("Copy note to clipboard")

                Button {
                    beginEditing()
                } label: {
                    Image(systemName: "pencil")
                }
                .buttonStyle(DevDockIconButtonStyle(size: 28))
                .help("Edit note")

                Button {
                    withAnimation(.easeInOut(duration: 0.14)) {
                        isConfirmingDelete.toggle()
                    }
                } label: {
                    Image(systemName: "trash")
                }
                .buttonStyle(DevDockIconButtonStyle(size: 28, isDestructive: true))
                .help("Delete note")
            }
        }
    }

    @ViewBuilder
    private var readBody: some View {
        if parsedBlocks.isEmpty {
            Text("Empty note — click Edit to add details or checklists.")
                .font(.system(size: 12))
                .foregroundStyle(.tertiary)
                .italic()
        } else {
            VStack(alignment: .leading, spacing: 7) {
                ForEach(parsedBlocks) { block in
                    switch block {
                    case .plainText(_, let text):
                        Text(text)
                            .font(.system(size: 12.5))
                            .foregroundStyle(.primary.opacity(0.9))
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .textSelection(.enabled)

                    case .checklist(let lineIndex, let isChecked, let label):
                        Button {
                            toggleChecklistLine(at: lineIndex)
                        } label: {
                            HStack(alignment: .top, spacing: 8) {
                                Image(systemName: isChecked ? "checkmark.square.fill" : "square")
                                    .font(.system(size: 13.5, weight: .medium))
                                    .foregroundStyle(isChecked ? accentColor : .secondary)
                                    .padding(.top, 1)

                                Text(label.isEmpty ? "Untitled task" : label)
                                    .font(.system(size: 12.5))
                                    .strikethrough(isChecked, color: .secondary)
                                    .foregroundStyle(isChecked ? .secondary : .primary)
                                    .multilineTextAlignment(.leading)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                            }
                            .padding(.vertical, 2)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }

    private var inlineChecklistAdder: some View {
        Group {
            if isAddingChecklistItem {
                HStack(spacing: 6) {
                    TextField("Add checklist item...", text: $newChecklistItemText)
                        .textFieldStyle(DevDockTextFieldStyle())
                        .onSubmit {
                            appendChecklistItem()
                        }

                    Button("Add") {
                        appendChecklistItem()
                    }
                    .buttonStyle(DevDockPrimaryButtonStyle(compact: true))
                    .disabled(newChecklistItemText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)

                    Button {
                        newChecklistItemText = ""
                        isAddingChecklistItem = false
                    } label: {
                        Image(systemName: "xmark")
                    }
                    .buttonStyle(DevDockIconButtonStyle(size: 28))
                }
            } else {
                Button {
                    isAddingChecklistItem = true
                } label: {
                    Label("Add Checklist Item", systemImage: "plus.circle")
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundStyle(accentColor)
                }
                .buttonStyle(.plain)
            }
        }
    }

    private var deleteConfirmationBar: some View {
        HStack(spacing: 8) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.system(size: 11.5))
                .foregroundStyle(.red)
            Text("Delete this note?")
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(.primary)
            Spacer()
            Button("Cancel") {
                withAnimation(.easeInOut(duration: 0.14)) {
                    isConfirmingDelete = false
                }
            }
            .buttonStyle(DevDockSecondaryButtonStyle(compact: true))

            Button("Delete") {
                deleteCurrentNote()
            }
            .buttonStyle(DevDockSecondaryButtonStyle(compact: true, isDestructive: true))
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .background(
            RoundedRectangle(cornerRadius: DevDockMetrics.controlCornerRadius, style: .continuous)
                .fill(Color.red.opacity(0.08))
        )
        .overlay(
            RoundedRectangle(cornerRadius: DevDockMetrics.controlCornerRadius, style: .continuous)
                .strokeBorder(Color.red.opacity(0.22), lineWidth: 1)
        )
    }

    private var tagsFooter: some View {
        NoteTagFlowLayout(spacing: 6) {
            ForEach(note.tags, id: \.self) { tag in
                Button {
                    onSelectTag(tag)
                } label: {
                    Text("#\(tag)")
                        .font(.system(size: 10.5, weight: .semibold))
                        .foregroundStyle(accentColor)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .devDockGlass(
                            in: Capsule(style: .continuous),
                            interactive: true,
                            tint: accentColor.opacity(0.16),
                            fallbackFill: accentColor.opacity(0.12),
                            fallbackBorder: accentColor.opacity(0.22),
                            borderWidth: 0.75
                        )
                }
                .buttonStyle(.plain)
                .help("Filter notes by #\(tag)")
            }
        }
    }

    // MARK: - Edit Mode

    private var editHeader: some View {
        HStack {
            Text("Edit Note")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(accentColor)
            Spacer()
            NoteColorPicker(selectedHex: $editColorHex)
        }
    }

    private var editBody: some View {
        VStack(alignment: .leading, spacing: 10) {
            TextField("Note title...", text: $editTitle)
                .textFieldStyle(DevDockTextFieldStyle())

            NoteEditorBox(
                text: $editContent,
                placeholder: "Supports interactive checklists: - [ ] Task item",
                minHeight: 110
            )

            TextField("Tags (comma-separated)", text: $editTagsText)
                .textFieldStyle(DevDockTextFieldStyle())

            HStack(spacing: 8) {
                Spacer()
                Button("Cancel") {
                    withAnimation(.easeInOut(duration: 0.14)) {
                        isEditing = false
                    }
                }
                .buttonStyle(DevDockSecondaryButtonStyle(compact: true))

                Button("Save") {
                    saveEdits()
                }
                .buttonStyle(DevDockPrimaryButtonStyle(compact: true))
                .disabled(
                    editTitle.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                        && editContent.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                )
            }
        }
    }

    // MARK: - Card Actions

    private func beginEditing() {
        isConfirmingDelete = false
        editTitle = note.title
        editContent = note.content
        editColorHex = note.colorHex
        editTagsText = note.tags.joined(separator: ", ")
        withAnimation(.easeInOut(duration: 0.15)) {
            isEditing = true
        }
    }

    private func saveEdits() {
        let trimmedTitle = editTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        var updated = note
        updated.title = trimmedTitle.isEmpty ? "Untitled Note" : trimmedTitle
        updated.content = editContent
        updated.colorHex = editColorHex
        updated.tags = NoteParser.parseTags(from: editTagsText)

        do {
            try store.updateNote(updated)
            store.lastBannerMessage = DevDockStore.BannerMessage(
                title: "Note Updated",
                detail: "Saved changes to \"\(updated.title)\".",
                isError: false
            )
            withAnimation(.easeInOut(duration: 0.14)) {
                isEditing = false
            }
        } catch {
            store.lastBannerMessage = DevDockStore.BannerMessage(
                title: "Could Not Update Note",
                detail: error.localizedDescription,
                isError: true
            )
        }
    }

    private func deleteCurrentNote() {
        do {
            try store.deleteNote(note)
            store.lastBannerMessage = DevDockStore.BannerMessage(
                title: "Note Deleted",
                detail: "Removed \"\(note.title)\" from \(project.name).",
                isError: false
            )
        } catch {
            store.lastBannerMessage = DevDockStore.BannerMessage(
                title: "Could Not Delete Note",
                detail: error.localizedDescription,
                isError: true
            )
        }
    }

    private func copyNoteToPasteboard() {
        let trimmedBody = note.content.trimmingCharacters(in: .whitespacesAndNewlines)
        let payload = trimmedBody.isEmpty ? note.title : "\(note.title)\n\n\(note.content)"
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(payload, forType: .string)

        didJustCopy = true
        store.lastBannerMessage = DevDockStore.BannerMessage(
            title: "Copied Note",
            detail: "\"\(note.title)\" copied to clipboard.",
            isError: false
        )

        Task { @MainActor in
            try? await Task.sleep(for: .seconds(1.5))
            didJustCopy = false
        }
    }

    private func toggleChecklistLine(at lineIndex: Int) {
        guard let updatedContent = NoteParser.togglingChecklistLine(at: lineIndex, in: note.content) else {
            return
        }
        var updated = note
        updated.content = updatedContent
        try? store.updateNote(updated)
    }

    private func appendChecklistItem() {
        let trimmed = newChecklistItemText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }

        var updated = note
        let itemLine = "- [ ] \(trimmed)"
        if updated.content.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            updated.content = itemLine
        } else if updated.content.hasSuffix("\n") {
            updated.content += itemLine
        } else {
            updated.content += "\n" + itemLine
        }

        do {
            try store.updateNote(updated)
            newChecklistItemText = ""
            isAddingChecklistItem = false
        } catch {
            store.lastBannerMessage = DevDockStore.BannerMessage(
                title: "Could Not Add Checklist Item",
                detail: error.localizedDescription,
                isError: true
            )
        }
    }
}

// MARK: - Reusable Subviews

private struct NoteColorPicker: View {
    @Binding var selectedHex: String

    var body: some View {
        HStack(spacing: 7) {
            ForEach(NoteAccentColor.allCases) { swatch in
                let isSelected = selectedHex.caseInsensitiveCompare(swatch.rawValue) == .orderedSame
                Button {
                    selectedHex = swatch.rawValue
                } label: {
                    ZStack {
                        Circle()
                            .fill(swatch.color)
                            .frame(width: 20, height: 20)
                        if isSelected {
                            Image(systemName: "checkmark")
                                .font(.system(size: 9.5, weight: .bold))
                                .foregroundStyle(.white)
                        }
                    }
                    .padding(2)
                    .overlay(
                        Circle()
                            .strokeBorder(isSelected ? swatch.color : Color.clear, lineWidth: 1.5)
                    )
                }
                .buttonStyle(.plain)
                .help("\(swatch.label) accent")
                .accessibilityLabel("\(swatch.label) color")
            }
        }
    }
}

private struct NoteEditorBox: View {
    @Binding var text: String
    let placeholder: String
    var minHeight: CGFloat = 100

    var body: some View {
        ZStack(alignment: .topLeading) {
            TextEditor(text: $text)
                .font(.system(size: 12.5))
                .frame(minHeight: minHeight)
                .scrollContentBackground(.hidden)
                .padding(8)

            if text.isEmpty {
                Text(placeholder)
                    .font(.system(size: 12.5))
                    .foregroundStyle(.tertiary)
                    .padding(.horizontal, 13)
                    .padding(.vertical, 10)
                    .allowsHitTesting(false)
            }
        }
        .background(
            RoundedRectangle(cornerRadius: DevDockMetrics.controlCornerRadius, style: .continuous)
                .fill(Color(nsColor: .textBackgroundColor))
        )
        .overlay(
            RoundedRectangle(cornerRadius: DevDockMetrics.controlCornerRadius, style: .continuous)
                .strokeBorder(Color.primary.opacity(0.12), lineWidth: 1)
        )
    }
}

private struct NoteTagFlowLayout: Layout {
    var spacing: CGFloat = 6

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let maxWidth = proposal.width ?? .infinity
        var currentX: CGFloat = 0
        var currentY: CGFloat = 0
        var rowHeight: CGFloat = 0
        var maxUsedWidth: CGFloat = 0

        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if currentX > 0 && currentX + size.width > maxWidth {
                currentX = 0
                currentY += rowHeight + spacing
                rowHeight = 0
            }
            maxUsedWidth = max(maxUsedWidth, currentX + size.width)
            currentX += size.width + spacing
            rowHeight = max(rowHeight, size.height)
        }

        return CGSize(width: maxUsedWidth, height: currentY + rowHeight)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var currentX = bounds.minX
        var currentY = bounds.minY
        var rowHeight: CGFloat = 0

        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if currentX > bounds.minX && currentX + size.width > bounds.maxX {
                currentX = bounds.minX
                currentY += rowHeight + spacing
                rowHeight = 0
            }
            subview.place(
                at: CGPoint(x: currentX, y: currentY),
                proposal: ProposedViewSize(width: size.width, height: size.height)
            )
            currentX += size.width + spacing
            rowHeight = max(rowHeight, size.height)
        }
    }
}

// MARK: - Models & Parsing Helpers

private enum NoteFilter: Hashable, Sendable {
    case all
    case pinned
    case tag(String)
}

private enum NoteAccentColor: String, CaseIterable, Identifiable, Sendable {
    case purple = "#8B5CF6"
    case blue = "#3B82F6"
    case emerald = "#10B981"
    case amber = "#F59E0B"
    case pink = "#EC4899"

    var id: String { rawValue }

    var label: String {
        switch self {
        case .purple: return "Purple"
        case .blue: return "Blue"
        case .emerald: return "Emerald"
        case .amber: return "Amber"
        case .pink: return "Pink"
        }
    }

    var color: Color { Color(hex: rawValue) }
}

private enum NoteTemplate: String, CaseIterable, Identifiable, Sendable {
    case checklist = "Checklist"
    case decision = "Decision"
    case setupEnv = "Setup / Env"

    var id: String { rawValue }

    var systemImage: String {
        switch self {
        case .checklist: return "checklist"
        case .decision: return "signpost.right"
        case .setupEnv: return "terminal"
        }
    }

    var defaultTitle: String {
        switch self {
        case .checklist: return "Todo Checklist"
        case .decision: return "Architecture Decision"
        case .setupEnv: return "Setup & Environment"
        }
    }

    var defaultTags: String {
        switch self {
        case .checklist: return "todo"
        case .decision: return "architecture, decision"
        case .setupEnv: return "setup, env"
        }
    }

    var defaultColorHex: String {
        switch self {
        case .checklist: return NoteAccentColor.purple.rawValue
        case .decision: return NoteAccentColor.blue.rawValue
        case .setupEnv: return NoteAccentColor.emerald.rawValue
        }
    }

    var bodySnippet: String {
        switch self {
        case .checklist:
            return """
            - [ ] Define scope and acceptance criteria
            - [ ] Implement core changes
            - [ ] Verify build and tests
            """
        case .decision:
            return """
            Context:
            What problem or constraint prompted this decision?

            Decision:
            What approach did we choose and why?

            Trade-offs:
            - 
            """
        case .setupEnv:
            return """
            Required Environment:
            - API_BASE_URL=

            Setup Steps:
            - [ ] Install dependencies
            - [ ] Configure local env variables
            - [ ] Run local verification
            """
        }
    }
}

private enum NoteContentBlock: Identifiable, Sendable {
    case plainText(startLineIndex: Int, text: String)
    case checklist(lineIndex: Int, isChecked: Bool, label: String)

    var id: String {
        switch self {
        case .plainText(let startLineIndex, _):
            return "text-\(startLineIndex)"
        case .checklist(let lineIndex, _, _):
            return "check-\(lineIndex)"
        }
    }
}

private enum NoteParser {
    private struct ChecklistMatch {
        let leadingWhitespace: String
        let isChecked: Bool
        let label: String
    }

    static func parseTags(from input: String) -> [String] {
        var seen = Set<String>()
        var result: [String] = []
        for rawPart in input.split(separator: ",") {
            var cleaned = rawPart.trimmingCharacters(in: .whitespacesAndNewlines)
            while cleaned.hasPrefix("#") {
                cleaned.removeFirst()
            }
            cleaned = cleaned.trimmingCharacters(in: .whitespacesAndNewlines)
            let key = cleaned.lowercased()
            if !cleaned.isEmpty, !seen.contains(key) {
                seen.insert(key)
                result.append(cleaned)
            }
        }
        return result
    }

    static func checklistProgress(in content: String) -> (completed: Int, total: Int)? {
        let lines = content.components(separatedBy: "\n")
        var total = 0
        var completed = 0
        for line in lines {
            if let match = matchChecklistLine(line) {
                total += 1
                if match.isChecked {
                    completed += 1
                }
            }
        }
        return total > 0 ? (completed, total) : nil
    }

    static func parseBlocks(from content: String) -> [NoteContentBlock] {
        let lines = content.components(separatedBy: "\n")
        var blocks: [NoteContentBlock] = []
        var plainBuffer: [String] = []
        var plainStartIndex = 0

        func flushPlainBuffer() {
            guard !plainBuffer.isEmpty else { return }
            let joined = plainBuffer.joined(separator: "\n")
                .trimmingCharacters(in: .newlines)
            if !joined.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                blocks.append(.plainText(startLineIndex: plainStartIndex, text: joined))
            }
            plainBuffer.removeAll()
        }

        for (index, line) in lines.enumerated() {
            if let match = matchChecklistLine(line) {
                flushPlainBuffer()
                blocks.append(.checklist(lineIndex: index, isChecked: match.isChecked, label: match.label))
            } else {
                if plainBuffer.isEmpty {
                    plainStartIndex = index
                }
                plainBuffer.append(line)
            }
        }
        flushPlainBuffer()
        return blocks
    }

    static func togglingChecklistLine(at lineIndex: Int, in content: String) -> String? {
        var lines = content.components(separatedBy: "\n")
        guard lines.indices.contains(lineIndex),
              let match = matchChecklistLine(lines[lineIndex]) else {
            return nil
        }
        let marker = match.isChecked ? "- [ ]" : "- [x]"
        if match.label.isEmpty {
            lines[lineIndex] = "\(match.leadingWhitespace)\(marker)"
        } else {
            lines[lineIndex] = "\(match.leadingWhitespace)\(marker) \(match.label)"
        }
        return lines.joined(separator: "\n")
    }

    private static func matchChecklistLine(_ line: String) -> ChecklistMatch? {
        let leadingWhitespace = String(line.prefix { $0 == " " || $0 == "\t" })
        let trimmed = String(line.dropFirst(leadingWhitespace.count))

        if trimmed.hasPrefix("- [ ] ") {
            return ChecklistMatch(
                leadingWhitespace: leadingWhitespace,
                isChecked: false,
                label: String(trimmed.dropFirst(6))
            )
        }
        if trimmed.hasPrefix("- [x] ") || trimmed.hasPrefix("- [X] ") {
            return ChecklistMatch(
                leadingWhitespace: leadingWhitespace,
                isChecked: true,
                label: String(trimmed.dropFirst(6))
            )
        }
        if trimmed == "- [ ]" {
            return ChecklistMatch(leadingWhitespace: leadingWhitespace, isChecked: false, label: "")
        }
        if trimmed == "- [x]" || trimmed == "- [X]" {
            return ChecklistMatch(leadingWhitespace: leadingWhitespace, isChecked: true, label: "")
        }
        return nil
    }
}
