import React, { useMemo, useState } from "react";
import {
  Check,
  CheckSquare,
  Copy,
  FileText,
  Pencil,
  Pin,
  Plus,
  Search,
  Square,
  Trash2,
  X
} from "lucide-react";
import type { ProjectNote } from "../types";

const NOTE_ACCENT_COLORS = [
  { label: "Purple", hex: "#8B5CF6" },
  { label: "Blue", hex: "#3B82F6" },
  { label: "Green", hex: "#10B981" },
  { label: "Orange", hex: "#F59E0B" },
  { label: "Pink", hex: "#EC4899" },
  { label: "Gray", hex: "#64748B" }
];

const NOTE_TEMPLATES = [
  {
    name: "Checklist",
    title: "Release Checklist",
    colorHex: "#10B981",
    tags: ["checklist"],
    content: "- [ ] Verify build & tests pass\n- [ ] Check environment variables\n- [ ] Tag release and publish"
  },
  {
    name: "Setup",
    title: "Local Setup Steps",
    colorHex: "#3B82F6",
    tags: ["setup"],
    content: "- [ ] Install dependencies\n- [ ] Copy .env.example to .env\n- [ ] Run dev server"
  },
  {
    name: "Architecture",
    title: "Architecture Decisions",
    colorHex: "#8B5CF6",
    tags: ["architecture"],
    content: "## Context\n\n## Decision\n\n## Trade-offs\n"
  },
  {
    name: "Credentials / URLs",
    title: "Environments & Notes",
    colorHex: "#F59E0B",
    tags: ["env"],
    content: "Staging URL:\nAdmin Dashboard:\nTest Account:"
  }
];

function relativeTimeShort(iso: string): string {
  const diffSec = Math.max(0, Math.floor((Date.now() - new Date(iso).getTime()) / 1000));
  if (diffSec < 60) return "just now";
  const min = Math.floor(diffSec / 60);
  if (min < 60) return `${min}m ago`;
  const hr = Math.floor(min / 60);
  if (hr < 24) return `${hr}h ago`;
  return `${Math.floor(hr / 24)}d ago`;
}

function toggleChecklistLine(content: string, lineIndex: number): string {
  const lines = content.split("\n");
  const line = lines[lineIndex];
  if (line === undefined) return content;
  if (/^\s*[-*]\s+\[\s\]\s*/.test(line)) {
    lines[lineIndex] = line.replace(/^(\s*[-*]\s+)\[\s\](\s*)/, "$1[x]$2");
  } else if (/^\s*[-*]\s+\[[xX]\]\s*/.test(line)) {
    lines[lineIndex] = line.replace(/^(\s*[-*]\s+)\[[xX]\](\s*)/, "$1[ ]$2");
  }
  return lines.join("\n");
}

export function ProjectNotesTab({
  projectId,
  notes,
  onChangeNotes,
  notify
}: {
  projectId: string;
  notes: ProjectNote[];
  onChangeNotes: (next: ProjectNote[]) => Promise<void>;
  notify: (msg: string) => void;
}) {
  const [filter, setFilter] = useState<"all" | "pinned" | string>("all");
  const [search, setSearch] = useState("");
  const [composerOpen, setComposerOpen] = useState(false);

  const [newTitle, setNewTitle] = useState("");
  const [newContent, setNewContent] = useState("");
  const [newColorHex, setNewColorHex] = useState(NOTE_ACCENT_COLORS[0].hex);
  const [newPinned, setNewPinned] = useState(false);
  const [newTagsText, setNewTagsText] = useState("");

  const [editingNoteId, setEditingNoteId] = useState<string | null>(null);
  const [editTitle, setEditTitle] = useState("");
  const [editContent, setEditContent] = useState("");
  const [editColorHex, setEditColorHex] = useState(NOTE_ACCENT_COLORS[0].hex);
  const [editPinned, setEditPinned] = useState(false);
  const [editTagsText, setEditTagsText] = useState("");
  const [copiedId, setCopiedId] = useState<string | null>(null);

  const sortedNotes = useMemo(
    () =>
      [...notes].sort((a, b) => {
        if (a.isPinned !== b.isPinned) return a.isPinned ? -1 : 1;
        return b.updatedAt.localeCompare(a.updatedAt);
      }),
    [notes]
  );

  const availableTags = useMemo(() => {
    const map = new Map<string, string>();
    for (const n of sortedNotes) {
      for (const t of n.tags) {
        const clean = t.trim();
        if (clean && !map.has(clean.toLowerCase())) {
          map.set(clean.toLowerCase(), clean);
        }
      }
    }
    return Array.from(map.values()).sort((a, b) => a.localeCompare(b));
  }, [sortedNotes]);

  const filteredNotes = useMemo(() => {
    const q = search.trim().toLowerCase();
    return sortedNotes.filter((n) => {
      if (filter === "pinned" && !n.isPinned) return false;
      if (filter !== "all" && filter !== "pinned") {
        if (!n.tags.some((t) => t.toLowerCase() === filter.toLowerCase())) return false;
      }
      if (!q) return true;
      return (
        n.title.toLowerCase().includes(q) ||
        n.content.toLowerCase().includes(q) ||
        n.tags.some((t) => t.toLowerCase().includes(q))
      );
    });
  }, [sortedNotes, filter, search]);

  const parseTags = (raw: string) =>
    Array.from(
      new Set(
        raw
          .split(",")
          .map((t) => t.trim())
          .filter(Boolean)
      )
    );

  const handleCreateNote = async () => {
    if (!newTitle.trim() && !newContent.trim()) return;
    const now = new Date().toISOString();
    const created: ProjectNote = {
      id: `note-${Date.now()}-${Math.random().toString(36).slice(2, 6)}`,
      projectId,
      title: newTitle.trim() || "Untitled Note",
      content: newContent,
      colorHex: newColorHex,
      isPinned: newPinned,
      tags: parseTags(newTagsText),
      createdAt: now,
      updatedAt: now
    };
    await onChangeNotes([created, ...notes]);
    setNewTitle("");
    setNewContent("");
    setNewColorHex(NOTE_ACCENT_COLORS[0].hex);
    setNewPinned(false);
    setNewTagsText("");
    setComposerOpen(false);
    notify("Note created.");
  };

  const startEdit = (note: ProjectNote) => {
    setEditingNoteId(note.id);
    setEditTitle(note.title);
    setEditContent(note.content);
    setEditColorHex(note.colorHex);
    setEditPinned(note.isPinned);
    setEditTagsText(note.tags.join(", "));
  };

  const handleSaveEdit = async (note: ProjectNote) => {
    const now = new Date().toISOString();
    const updated: ProjectNote = {
      ...note,
      title: editTitle.trim() || "Untitled Note",
      content: editContent,
      colorHex: editColorHex,
      isPinned: editPinned,
      tags: parseTags(editTagsText),
      updatedAt: now
    };
    await onChangeNotes(notes.map((n) => (n.id === note.id ? updated : n)));
    setEditingNoteId(null);
    notify("Note updated.");
  };

  const handleCopy = async (note: ProjectNote) => {
    const text = note.content.trim() || note.title;
    try {
      await navigator.clipboard.writeText(text);
      setCopiedId(note.id);
      setTimeout(() => setCopiedId((prev) => (prev === note.id ? null : prev)), 1500);
      notify("Copied note to clipboard.");
    } catch {
      notify("Failed to copy to clipboard.");
    }
  };

  const pinnedCount = sortedNotes.filter((n) => n.isPinned).length;

  return (
    <div style={{ display: "flex", flexDirection: "column", gap: 14 }}>
      {/* Header */}
      <div className="row-between">
        <div>
          <div style={{ display: "flex", alignItems: "center", gap: 8 }}>
            <FileText size={16} color="#a855f7" />
            <h3 style={{ margin: 0, fontSize: 16 }}>Project Notes</h3>
            <span className="status-pill" style={{ background: "var(--bg-hover)", color: "var(--text-secondary)" }}>
              {notes.length} {notes.length === 1 ? "note" : "notes"}
            </span>
            {pinnedCount > 0 && (
              <span className="status-pill" style={{ background: "#f9731620", color: "#f97316" }}>
                <Pin size={10} /> {pinnedCount} pinned
              </span>
            )}
          </div>
          <div style={{ fontSize: 12, color: "var(--text-secondary)", marginTop: 3 }}>
            Pin important notes to surface them in the system tray quick launcher.
          </div>
        </div>
        <button className="btn btn-primary" onClick={() => setComposerOpen((v) => !v)}>
          {composerOpen ? <X size={13} /> : <Plus size={13} />}
          <span>{composerOpen ? "Close Composer" : "New Note"}</span>
        </button>
      </div>

      {/* Filter & Search Bar */}
      {notes.length > 0 && (
        <div className="row-between" style={{ flexWrap: "wrap", gap: 10 }}>
          <div className="filter-chips" style={{ marginTop: 0 }}>
            <button
              className={`filter-chip ${filter === "all" ? "selected" : ""}`}
              onClick={() => setFilter("all")}
            >
              All ({notes.length})
            </button>
            <button
              className={`filter-chip ${filter === "pinned" ? "selected" : ""}`}
              onClick={() => setFilter("pinned")}
            >
              <Pin size={11} /> Pinned ({pinnedCount})
            </button>
            {availableTags.map((tag) => (
              <button
                key={tag}
                className={`filter-chip ${filter.toLowerCase() === tag.toLowerCase() ? "selected" : ""}`}
                onClick={() => setFilter(tag)}
              >
                #{tag}
              </button>
            ))}
          </div>

          <div style={{ position: "relative", width: 240 }}>
            <Search
              size={13}
              style={{
                position: "absolute",
                left: 10,
                top: "50%",
                transform: "translateY(-50%)",
                color: "var(--text-secondary)"
              }}
            />
            <input
              className="input"
              style={{ paddingLeft: 30 }}
              placeholder="Search notes..."
              value={search}
              onChange={(e) => setSearch(e.target.value)}
            />
          </div>
        </div>
      )}

      {/* Composer */}
      {composerOpen && (
        <div className="card" style={{ borderLeft: `4px solid ${newColorHex}` }}>
          <div className="row-between" style={{ marginBottom: 10 }}>
            <strong style={{ fontSize: 13.5 }}>New Note</strong>
            <div style={{ display: "flex", gap: 6, flexWrap: "wrap" }}>
              {NOTE_TEMPLATES.map((tpl) => (
                <button
                  key={tpl.name}
                  className="btn btn-compact"
                  onClick={() => {
                    setNewTitle(tpl.title);
                    setNewContent(tpl.content);
                    setNewColorHex(tpl.colorHex);
                    setNewTagsText(tpl.tags.join(", "));
                  }}
                >
                  {tpl.name}
                </button>
              ))}
            </div>
          </div>

          <div style={{ display: "flex", flexDirection: "column", gap: 10 }}>
            <input
              className="input"
              placeholder="Note title..."
              value={newTitle}
              onChange={(e) => setNewTitle(e.target.value)}
            />
            <textarea
              className="input"
              rows={5}
              placeholder="Write notes or `- [ ]` interactive checklist items..."
              value={newContent}
              onChange={(e) => setNewContent(e.target.value)}
              style={{ resize: "vertical", fontFamily: "inherit" }}
            />
            <div className="row-between" style={{ flexWrap: "wrap", gap: 10 }}>
              <div style={{ display: "flex", alignItems: "center", gap: 8 }}>
                {NOTE_ACCENT_COLORS.map((c) => (
                  <button
                    key={c.hex}
                    type="button"
                    onClick={() => setNewColorHex(c.hex)}
                    title={c.label}
                    style={{
                      width: 18,
                      height: 18,
                      borderRadius: 999,
                      border: newColorHex === c.hex ? "2px solid var(--text-primary)" : "2px solid transparent",
                      background: c.hex,
                      cursor: "pointer"
                    }}
                  />
                ))}
                <label style={{ display: "inline-flex", alignItems: "center", gap: 6, fontSize: 12.5, marginLeft: 8, cursor: "pointer" }}>
                  <input type="checkbox" checked={newPinned} onChange={(e) => setNewPinned(e.target.checked)} />
                  <Pin size={12} /> Pin
                </label>
              </div>
              <input
                className="input"
                style={{ width: 220 }}
                placeholder="Tags (comma-separated)"
                value={newTagsText}
                onChange={(e) => setNewTagsText(e.target.value)}
              />
            </div>

            <div className="row-between" style={{ justifyContent: "flex-end" }}>
              <button className="btn" onClick={() => setComposerOpen(false)}>
                Cancel
              </button>
              <button
                className="btn btn-primary"
                disabled={!newTitle.trim() && !newContent.trim()}
                onClick={() => void handleCreateNote()}
              >
                Save Note
              </button>
            </div>
          </div>
        </div>
      )}

      {/* Notes Grid / Empty States */}
      {notes.length === 0 && !composerOpen ? (
        <div className="card" style={{ textAlign: "center", padding: 36 }}>
          <p style={{ margin: "0 0 12px", color: "var(--text-secondary)" }}>
            Add checklists, architecture decisions, or environment notes for this project.
          </p>
          <button className="btn btn-primary" onClick={() => setComposerOpen(true)}>
            <Plus size={13} /> Add First Note
          </button>
        </div>
      ) : filteredNotes.length === 0 && !composerOpen ? (
        <div className="card" style={{ textAlign: "center", padding: 28, color: "var(--text-secondary)" }}>
          No notes match your current filter or search.
        </div>
      ) : (
        <div style={{ display: "grid", gridTemplateColumns: "repeat(auto-fill, minmax(340px, 1fr))", gap: 14 }}>
          {filteredNotes.map((note) => {
            const isEditing = editingNoteId === note.id;
            const lines = note.content.split("\n");
            return (
              <div
                key={note.id}
                className="card"
                style={{
                  borderTop: `3px solid ${note.colorHex}`,
                  display: "flex",
                  flexDirection: "column",
                  gap: 10
                }}
              >
                {isEditing ? (
                  <>
                    <input
                      className="input"
                      value={editTitle}
                      onChange={(e) => setEditTitle(e.target.value)}
                      placeholder="Note title"
                    />
                    <textarea
                      className="input"
                      rows={5}
                      value={editContent}
                      onChange={(e) => setEditContent(e.target.value)}
                      style={{ resize: "vertical" }}
                    />
                    <div className="row-between" style={{ flexWrap: "wrap", gap: 8 }}>
                      <div style={{ display: "flex", alignItems: "center", gap: 6 }}>
                        {NOTE_ACCENT_COLORS.map((c) => (
                          <button
                            key={c.hex}
                            type="button"
                            onClick={() => setEditColorHex(c.hex)}
                            style={{
                              width: 16,
                              height: 16,
                              borderRadius: 999,
                              border: editColorHex === c.hex ? "2px solid var(--text-primary)" : "2px solid transparent",
                              background: c.hex,
                              cursor: "pointer"
                            }}
                          />
                        ))}
                        <label style={{ display: "inline-flex", alignItems: "center", gap: 5, fontSize: 12, marginLeft: 6, cursor: "pointer" }}>
                          <input type="checkbox" checked={editPinned} onChange={(e) => setEditPinned(e.target.checked)} />
                          Pin
                        </label>
                      </div>
                      <input
                        className="input"
                        style={{ width: 170 }}
                        placeholder="Tags"
                        value={editTagsText}
                        onChange={(e) => setEditTagsText(e.target.value)}
                      />
                    </div>
                    <div className="row-between" style={{ justifyContent: "flex-end" }}>
                      <button className="btn btn-compact" onClick={() => setEditingNoteId(null)}>
                        Cancel
                      </button>
                      <button className="btn btn-primary btn-compact" onClick={() => void handleSaveEdit(note)}>
                        Save
                      </button>
                    </div>
                  </>
                ) : (
                  <>
                    <div className="row-between">
                      <div style={{ display: "flex", alignItems: "center", gap: 6, minWidth: 0 }}>
                        {note.isPinned && <Pin size={12} color={note.colorHex} />}
                        <strong style={{ fontSize: 14, overflow: "hidden", textOverflow: "ellipsis", whiteSpace: "nowrap" }}>
                          {note.title}
                        </strong>
                      </div>
                      <div style={{ display: "flex", gap: 4 }}>
                        <button
                          className="btn btn-compact"
                          title={note.isPinned ? "Unpin" : "Pin"}
                          onClick={() =>
                            void onChangeNotes(
                              notes.map((n) =>
                                n.id === note.id
                                  ? { ...n, isPinned: !n.isPinned, updatedAt: new Date().toISOString() }
                                  : n
                              )
                            )
                          }
                        >
                          <Pin size={11} color={note.isPinned ? note.colorHex : "currentColor"} />
                        </button>
                        <button className="btn btn-compact" title="Copy note" onClick={() => void handleCopy(note)}>
                          {copiedId === note.id ? <Check size={11} color="#10b981" /> : <Copy size={11} />}
                        </button>
                        <button className="btn btn-compact" title="Edit note" onClick={() => startEdit(note)}>
                          <Pencil size={11} />
                        </button>
                        <button
                          className="btn btn-compact"
                          title="Delete note"
                          onClick={() => void onChangeNotes(notes.filter((n) => n.id !== note.id))}
                        >
                          <Trash2 size={11} />
                        </button>
                      </div>
                    </div>

                    <div style={{ fontSize: 12.5, lineHeight: 1.5, display: "flex", flexDirection: "column", gap: 4 }}>
                      {note.content.trim() === "" ? (
                        <span style={{ color: "var(--text-secondary)", fontStyle: "italic" }}>Empty note</span>
                      ) : (
                        lines.map((line, idx) => {
                          const uncheckedMatch = line.match(/^\s*[-*]\s+\[\s\]\s*(.*)$/);
                          const checkedMatch = line.match(/^\s*[-*]\s+\[[xX]\]\s*(.*)$/);
                          if (uncheckedMatch || checkedMatch) {
                            const isChecked = Boolean(checkedMatch);
                            const label = (checkedMatch?.[1] ?? uncheckedMatch?.[1] ?? "").trim();
                            return (
                              <button
                                key={idx}
                                type="button"
                                onClick={() => {
                                  const nextContent = toggleChecklistLine(note.content, idx);
                                  void onChangeNotes(
                                    notes.map((n) =>
                                      n.id === note.id
                                        ? { ...n, content: nextContent, updatedAt: new Date().toISOString() }
                                        : n
                                    )
                                  );
                                }}
                                style={{
                                  display: "flex",
                                  alignItems: "center",
                                  gap: 7,
                                  border: "none",
                                  background: "transparent",
                                  padding: "2px 0",
                                  cursor: "pointer",
                                  textAlign: "left",
                                  color: isChecked ? "var(--text-secondary)" : "var(--text-primary)",
                                  textDecoration: isChecked ? "line-through" : "none",
                                  fontSize: 12.5
                                }}
                              >
                                {isChecked ? (
                                  <CheckSquare size={14} color={note.colorHex} />
                                ) : (
                                  <Square size={14} color="var(--text-secondary)" />
                                )}
                                <span>{label || "Checklist item"}</span>
                              </button>
                            );
                          }
                          return (
                            <div key={idx} style={{ whiteSpace: "pre-wrap", minHeight: line ? undefined : 8 }}>
                              {line}
                            </div>
                          );
                        })
                      )}
                    </div>

                    <div className="row-between" style={{ marginTop: "auto", paddingTop: 4 }}>
                      <div style={{ display: "flex", gap: 5, flexWrap: "wrap" }}>
                        {note.tags.map((tag) => (
                          <span
                            key={tag}
                            style={{
                              fontSize: 10.5,
                              padding: "1px 7px",
                              borderRadius: 999,
                              background: "var(--bg-hover)",
                              color: "var(--text-secondary)"
                            }}
                          >
                            #{tag}
                          </span>
                        ))}
                      </div>
                      <span style={{ fontSize: 10.5, color: "var(--text-secondary)" }}>
                        {relativeTimeShort(note.updatedAt)}
                      </span>
                    </div>
                  </>
                )}
              </div>
            );
          })}
        </div>
      )}
    </div>
  );
}
