"use client";

import { useState } from "react";
import {
  Activity,
  CheckCircle2,
  CheckSquare,
  Cloud,
  FileText,
  Flame,
  GitBranch,
  Globe,
  LayoutGrid,
  Pin,
  Play,
  Sparkles,
  Square,
  Terminal,
} from "lucide-react";

type WorkbenchTab = "overview" | "notes" | "deployments" | "widgets";
type ProfileKey = "personal" | "office" | "freelance";

const PROFILES: Record<
  ProfileKey,
  {
    name: string;
    color: string;
    project: string;
    category: string;
    ide: string;
    account: string;
    branch: string;
    opens: number;
    repo: string;
    deployedUrl: string;
    workflowName: string;
    workflowStatus: string;
    suggestions: Array<{ title: string; reason: string }>;
  }
> = {
  personal: {
    name: "Personal",
    color: "#3b82f6",
    project: "DevDock Command Center",
    category: "Desktop App",
    ide: "Antigravity IDE",
    account: "@sahsisunny",
    branch: "main",
    opens: 17,
    repo: "sahsisunny/devdock",
    deployedUrl: "https://devdock.sunnysahsi.com",
    workflowName: "Release DevDock (macOS, Windows & Linux)",
    workflowStatus: "success",
    suggestions: [
      { title: "Netlify Production", reason: "Detected netlify.toml" },
      { title: "App Store", reason: "Detected Apple / macOS project" },
      { title: "GitHub Releases", reason: "Releases in sahsisunny/devdock" },
    ],
  },
  office: {
    name: "Office",
    color: "#8b5cf6",
    project: "Core Payments API",
    category: "Backend / API",
    ide: "Cursor",
    account: "@sunny-corp",
    branch: "release/2.4",
    opens: 24,
    repo: "acme-corp/payments-api",
    deployedUrl: "https://api-staging.acme.internal",
    workflowName: "CI & Integration Suite",
    workflowStatus: "success",
    suggestions: [
      { title: "Fly.io Production", reason: "Detected fly.toml" },
      { title: "GitHub Actions", reason: "Workflows in acme-corp/payments-api" },
    ],
  },
  freelance: {
    name: "Freelance",
    color: "#10b981",
    project: "Paisio Expense Manager",
    category: "Mobile Application",
    ide: "VS Code",
    account: "@sahsisunny",
    branch: "feat/play-release",
    opens: 12,
    repo: "sahsisunny/paisio",
    deployedUrl: "https://play.google.com/store/apps/details?id=com.paisio.app",
    workflowName: "Android & iOS Fastlane Build",
    workflowStatus: "success",
    suggestions: [
      { title: "Google Play Store", reason: "Detected applicationId com.paisio.app" },
      { title: "TestFlight Beta", reason: "Detected Apple / iOS project" },
    ],
  },
};

const INITIAL_CHECKLIST = [
  { id: "c1", label: "Run Swift unit tests & deep codesign verification", done: true },
  { id: "c2", label: "Sync Electron Windows & Linux builds", done: true },
  { id: "c3", label: "Pin Selected Projects in Menu Bar Quick Launcher", done: false },
];

export function InteractiveWorkbench() {
  const [profileKey, setProfileKey] = useState<ProfileKey>("personal");
  const [tab, setTab] = useState<WorkbenchTab>("overview");
  const [checklist, setChecklist] = useState(INITIAL_CHECKLIST);

  const active = PROFILES[profileKey];

  const toggleItem = (id: string) => {
    setChecklist((prev) =>
      prev.map((item) => (item.id === id ? { ...item, done: !item.done } : item))
    );
  };

  return (
    <div className="workbench-shell">
      {/* Top chrome */}
      <div className="workbench-topbar">
        <div style={{ display: "flex", alignItems: "center", gap: "0.85rem" }}>
          <div className="traffic-lights" aria-hidden="true">
            <span className="traffic-dot" style={{ background: "#ff5f57" }} />
            <span className="traffic-dot" style={{ background: "#febc2e" }} />
            <span className="traffic-dot" style={{ background: "#28c840" }} />
          </div>
          <span style={{ fontSize: "0.84rem", fontWeight: 700 }}>{active.project}</span>
          <span
            style={{
              fontFamily: "var(--font-mono), monospace",
              fontSize: "0.72rem",
              padding: "0.14rem 0.5rem",
              borderRadius: "999px",
              background: "var(--accent-soft)",
              color: "var(--accent)",
              fontWeight: 600,
            }}
          >
            {active.opens}× opened
          </span>
        </div>

        <div className="seg-group" role="tablist" aria-label="Preview Command Center tabs">
          {(
            [
              { id: "overview", label: "Overview", icon: LayoutGrid },
              { id: "notes", label: "Notes", icon: FileText },
              { id: "deployments", label: "Deployments", icon: Cloud },
              { id: "widgets", label: "Widgets", icon: Sparkles },
            ] as const
          ).map((t) => {
            const Icon = t.icon;
            const selected = tab === t.id;
            return (
              <button
                key={t.id}
                type="button"
                role="tab"
                aria-selected={selected}
                className={`seg-btn ${selected ? "active" : ""}`}
                onClick={() => setTab(t.id)}
              >
                <Icon size={13} aria-hidden="true" />
                <span>{t.label}</span>
              </button>
            );
          })}
        </div>
      </div>

      {/* Split Layout */}
      <div className="workbench-grid">
        <aside className="workbench-sidebar" aria-label="Preview profiles">
          <div
            style={{
              fontSize: "0.68rem",
              fontWeight: 700,
              textTransform: "uppercase",
              letterSpacing: "0.08em",
              color: "var(--text-muted)",
              padding: "0.25rem 0.7rem 0.4rem",
            }}
          >
            Profiles
          </div>
          {(Object.keys(PROFILES) as ProfileKey[]).map((key) => {
            const item = PROFILES[key];
            const isSel = profileKey === key;
            return (
              <button
                key={key}
                type="button"
                className={`wb-profile-btn ${isSel ? "active" : ""}`}
                onClick={() => setProfileKey(key)}
              >
                <span style={{ display: "inline-flex", alignItems: "center", gap: "0.5rem" }}>
                  <span
                    style={{
                      width: 8,
                      height: 8,
                      borderRadius: 999,
                      background: item.color,
                    }}
                  />
                  <span>{item.name}</span>
                </span>
                <span style={{ fontSize: "0.72rem", opacity: 0.75 }}>{item.opens}×</span>
              </button>
            );
          })}
        </aside>

        <div className="workbench-body">
          {/* Header strip */}
          <div
            style={{
              display: "flex",
              flexWrap: "wrap",
              alignItems: "center",
              justifyContent: "space-between",
              gap: "0.75rem",
              paddingBottom: "0.85rem",
              borderBottom: "1px solid var(--border)",
            }}
          >
            <div>
              <div style={{ fontSize: "1.05rem", fontWeight: 700 }}>{active.project}</div>
              <div style={{ fontSize: "0.78rem", color: "var(--text-muted)" }}>
                {active.name} · {active.category} · {active.ide} · {active.account}
              </div>
            </div>
            <div style={{ display: "inline-flex", flexWrap: "wrap", gap: "0.45rem" }}>
              <span className="btn btn-secondary btn-sm" style={{ cursor: "default" }}>
                <Globe size={13} aria-hidden="true" />
                Landing Page
              </span>
              <span className="btn btn-secondary btn-sm" style={{ cursor: "default" }}>
                <GitBranch size={13} aria-hidden="true" />
                Repository
              </span>
              <span className="btn btn-secondary btn-sm" style={{ cursor: "default" }}>
                <Terminal size={13} aria-hidden="true" />
                Terminal
              </span>
              <span className="btn btn-primary btn-sm" style={{ cursor: "default" }}>
                <Play size={12} aria-hidden="true" />
                Open in {active.ide}
              </span>
            </div>
          </div>

          {tab === "overview" && (
            <div className="grid-2">
              <div className="card" style={{ padding: "1rem" }}>
                <div
                  style={{
                    display: "flex",
                    alignItems: "center",
                    gap: "0.45rem",
                    fontSize: "0.82rem",
                    fontWeight: 700,
                    marginBottom: "0.65rem",
                  }}
                >
                  <GitBranch size={14} style={{ color: "var(--accent)" }} aria-hidden="true" />
                  <span>Local Git &amp; Account</span>
                </div>
                <div style={{ display: "grid", gap: "0.4rem", fontSize: "0.8rem" }}>
                  <div style={{ display: "flex", justifyContent: "space-between" }}>
                    <span style={{ color: "var(--text-muted)" }}>Branch</span>
                    <code style={{ fontFamily: "var(--font-mono), monospace" }}>{active.branch}</code>
                  </div>
                  <div style={{ display: "flex", justifyContent: "space-between" }}>
                    <span style={{ color: "var(--text-muted)" }}>GitHub Repo</span>
                    <span>{active.repo}</span>
                  </div>
                  <div style={{ display: "flex", justifyContent: "space-between" }}>
                    <span style={{ color: "var(--text-muted)" }}>Active Identity</span>
                    <span style={{ color: "var(--indigo)", fontWeight: 600 }}>{active.account}</span>
                  </div>
                </div>
              </div>

              <div className="card" style={{ padding: "1rem" }}>
                <div
                  style={{
                    display: "flex",
                    alignItems: "center",
                    gap: "0.45rem",
                    fontSize: "0.82rem",
                    fontWeight: 700,
                    marginBottom: "0.65rem",
                  }}
                >
                  <Cloud size={14} style={{ color: "var(--emerald)" }} aria-hidden="true" />
                  <span>Deployments &amp; Actions</span>
                </div>
                <div style={{ display: "grid", gap: "0.4rem", fontSize: "0.8rem" }}>
                  <div style={{ display: "flex", justifyContent: "space-between", alignItems: "center" }}>
                    <span style={{ color: "var(--text-muted)" }}>Latest CI</span>
                    <span
                      style={{
                        display: "inline-flex",
                        alignItems: "center",
                        gap: "0.3rem",
                        color: "var(--emerald)",
                        fontWeight: 600,
                      }}
                    >
                      <CheckCircle2 size={13} aria-hidden="true" />
                      {active.workflowStatus}
                    </span>
                  </div>
                  <div style={{ display: "flex", justifyContent: "space-between", gap: "0.5rem" }}>
                    <span style={{ color: "var(--text-muted)" }}>Primary URL</span>
                    <span style={{ fontSize: "0.75rem", color: "var(--accent)", overflow: "hidden", textOverflow: "ellipsis" }}>
                      {active.deployedUrl}
                    </span>
                  </div>
                </div>
              </div>
            </div>
          )}

          {tab === "notes" && (
            <div className="card" style={{ padding: "1.1rem", borderTop: "3px solid var(--indigo)" }}>
              <div
                style={{
                  display: "flex",
                  justifyContent: "space-between",
                  alignItems: "center",
                  marginBottom: "0.75rem",
                }}
              >
                <span style={{ display: "inline-flex", alignItems: "center", gap: "0.45rem", fontWeight: 700, fontSize: "0.88rem" }}>
                  <Pin size={13} style={{ color: "var(--indigo)" }} aria-hidden="true" />
                  Release Checklist (Interactive — try clicking)
                </span>
                <span className="version-pill">#release</span>
              </div>
              <div style={{ display: "grid", gap: "0.45rem" }}>
                {checklist.map((item) => (
                  <button
                    key={item.id}
                    type="button"
                    onClick={() => toggleItem(item.id)}
                    style={{
                      display: "flex",
                      alignItems: "center",
                      gap: "0.55rem",
                      border: "1px solid var(--border)",
                      background: "var(--surface-elevated)",
                      padding: "0.5rem 0.75rem",
                      borderRadius: "8px",
                      cursor: "pointer",
                      textAlign: "left",
                      color: item.done ? "var(--text-muted)" : "var(--text)",
                      textDecoration: item.done ? "line-through" : "none",
                      fontSize: "0.83rem",
                    }}
                  >
                    {item.done ? (
                      <CheckSquare size={15} style={{ color: "var(--indigo)", flexShrink: 0 }} aria-hidden="true" />
                    ) : (
                      <Square size={15} style={{ color: "var(--text-muted)", flexShrink: 0 }} aria-hidden="true" />
                    )}
                    <span>{item.label}</span>
                  </button>
                ))}
              </div>
            </div>
          )}

          {tab === "deployments" && (
            <div className="grid-2">
              <div className="card" style={{ padding: "1rem" }}>
                <div style={{ display: "flex", alignItems: "center", gap: "0.45rem", fontWeight: 700, fontSize: "0.84rem", marginBottom: "0.65rem" }}>
                  <Activity size={14} style={{ color: "var(--accent)" }} aria-hidden="true" />
                  GitHub Actions
                </div>
                <div
                  style={{
                    padding: "0.6rem 0.75rem",
                    borderRadius: "8px",
                    background: "var(--surface-elevated)",
                    display: "flex",
                    justifyContent: "space-between",
                    alignItems: "center",
                    fontSize: "0.8rem",
                  }}
                >
                  <div>
                    <div style={{ fontWeight: 600 }}>{active.workflowName}</div>
                    <div style={{ fontSize: "0.73rem", color: "var(--text-muted)" }}>
                      {active.repo} · {active.branch}
                    </div>
                  </div>
                  <span className="local-badge">{active.workflowStatus}</span>
                </div>
              </div>

              <div className="card" style={{ padding: "1rem" }}>
                <div style={{ display: "flex", alignItems: "center", gap: "0.45rem", fontWeight: 700, fontSize: "0.84rem", marginBottom: "0.65rem" }}>
                  <Sparkles size={14} style={{ color: "var(--indigo)" }} aria-hidden="true" />
                  Smart Project Suggestions
                </div>
                <div style={{ display: "grid", gap: "0.45rem" }}>
                  {active.suggestions.map((s) => (
                    <div
                      key={s.title}
                      style={{
                        padding: "0.48rem 0.7rem",
                        borderRadius: "8px",
                        border: "1px solid var(--border)",
                        fontSize: "0.78rem",
                      }}
                    >
                      <strong style={{ display: "block" }}>{s.title}</strong>
                      <span style={{ color: "var(--text-muted)", fontSize: "0.72rem" }}>{s.reason}</span>
                    </div>
                  ))}
                </div>
              </div>
            </div>
          )}

          {tab === "widgets" && (
            <div className="grid-2">
              <div className="card" style={{ padding: "1rem" }}>
                <div style={{ display: "flex", justifyContent: "space-between", alignItems: "center", marginBottom: "0.65rem" }}>
                  <span style={{ fontWeight: 700, fontSize: "0.84rem" }}>Menu Bar Status Widget</span>
                  <span className="version-pill">{active.name}</span>
                </div>
                <div style={{ display: "grid", gap: "0.45rem" }}>
                  <div
                    style={{
                      display: "flex",
                      justifyContent: "space-between",
                      alignItems: "center",
                      padding: "0.45rem 0.7rem",
                      borderRadius: "8px",
                      background: "var(--surface-elevated)",
                      fontSize: "0.8rem",
                      fontWeight: 600,
                    }}
                  >
                    <span>{active.project}</span>
                    <span style={{ display: "inline-flex", alignItems: "center", gap: "0.35rem", color: "var(--accent)" }}>
                      <Flame size={12} aria-hidden="true" />
                      {active.opens}×
                    </span>
                  </div>
                  <div
                    style={{
                      padding: "0.45rem 0.7rem",
                      borderRadius: "8px",
                      border: "1px solid light-dark(rgba(79,70,229,0.28), rgba(129,140,248,0.28))",
                      background: "var(--indigo-soft)",
                      fontSize: "0.76rem",
                    }}
                  >
                    <strong style={{ color: "var(--indigo)" }}>Pinned Note:</strong> Release Checklist · Ready
                  </div>
                </div>
              </div>

              <div className="card" style={{ padding: "1rem" }}>
                <div style={{ fontWeight: 700, fontSize: "0.84rem", marginBottom: "0.5rem" }}>
                  Menu Bar &amp; System Tray Launcher
                </div>
                <p style={{ fontSize: "0.78rem", marginBottom: "0.6rem" }}>
                  One-click Open in IDE, Open Repository, and Open Landing Page actions with − / + Menu Bar size scaling and Pinned Notes.
                </p>
                <div style={{ display: "flex", flexWrap: "wrap", gap: "0.4rem" }}>
                  {["Open in IDE", "Open Repository", "Open Landing Page", "Pinned Notes"].map((badge) => (
                    <span key={badge} className="version-pill">
                      {badge}
                    </span>
                  ))}
                </div>
              </div>
            </div>
          )}
        </div>
      </div>
    </div>
  );
}
