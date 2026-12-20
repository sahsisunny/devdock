import React, { useEffect, useMemo, useRef, useState } from "react";
import {
  Activity,
  ArrowDownCircle,
  ArrowUpRight,
  Box,
  Briefcase,
  Building2,
  CheckCircle2,
  ChevronLeft,
  ChevronRight,
  Cloud,
  Code2,
  Copy,
  Cpu,
  Download,
  ExternalLink,
  Eye,
  FileDown,
  FileText,
  Flag,
  Folder,
  FolderOpen,
  GitBranch,
  Globe,
  GraduationCap,
  Grid2x2,
  Grid3x3,
  Hammer,
  HardDrive,
  Inbox,
  Info,
  KeyRound,
  Laptop,
  Layers,
  LayoutGrid,
  Lightbulb,
  Link2,
  List,
  Map as MapIcon,
  MoreHorizontal,
  Paintbrush,
  PauseCircle,
  Pencil,
  Pin,
  Play,
  Plus,
  RefreshCw,
  Search,
  Server,
  Settings,
  ShieldAlert,
  ShieldCheck,
  Smartphone,
  Sparkles,
  Star,
  Tag,
  Terminal,
  Trash2,
  Upload,
  User,
  X,
  Zap
} from "lucide-react";
import appCopy from "../../Resources/app-copy.json";
import { ProjectNotesTab } from "./components/ProjectNotesTab";
import { SoftwareUpdatesCard, UpdateModal } from "./components/UpdateModal";
import type {
  AppearanceMode,
  ConnectedAccount,
  DeploymentEnvironment,
  DevDockData,
  GitHubWorkflowRunItem,
  GitStatusSummary,
  LocalGitUser,
  ParsedCodeWorkspace,
  Project,
  ProjectCardStyle,
  ProjectCategory,
  ProjectLink,
  ProjectNote,
  ProjectRepository,
  ProjectStatusItem,
  SuggestedDeploymentItem,
  UpdateStatusState,
  WidgetConfiguration,
  WidgetSectionKind,
  Workspace
} from "./types";

type NavDestination =
  | { kind: "all" }
  | { kind: "workspace"; id: string }
  | { kind: "categories" }
  | { kind: "accounts" }
  | { kind: "settings" }
  | { kind: "about" };

function CategoryIcon({ icon, size = 16, color }: { icon: string; size?: number; color?: string }) {
  switch (icon) {
    case "laptop":
      return <Laptop size={size} color={color} />;
    case "globe":
      return <Globe size={size} color={color} />;
    case "server":
    case "server.rack":
      return <Server size={size} color={color} />;
    case "smartphone":
    case "iphone":
      return <Smartphone size={size} color={color} />;
    case "terminal":
      return <Terminal size={size} color={color} />;
    case "zap":
    case "gearshape.2.fill":
      return <Zap size={size} color={color} />;
    case "square.stack.3d.up.fill":
      return <Layers size={size} color={color} />;
    case "brain.head.profile":
      return <Cpu size={size} color={color} />;
    case "function":
      return <Code2 size={size} color={color} />;
    case "tag.fill":
      return <Tag size={size} color={color} />;
    case "cube.box.fill":
      return <Box size={size} color={color} />;
    default:
      return <Folder size={size} color={color} />;
  }
}

function ProfileIcon({ icon, size = 16, color }: { icon: string; size?: number; color?: string }) {
  switch (icon) {
    case "Briefcase":
    case "briefcase.fill":
      return <Briefcase size={size} color={color} />;
    case "building.2.fill":
      return <Building2 size={size} color={color} />;
    case "GraduationCap":
    case "graduationcap.fill":
      return <GraduationCap size={size} color={color} />;
    case "Layers":
    case "folder.fill":
      return <Layers size={size} color={color} />;
    default:
      return <User size={size} color={color} />;
  }
}

function normalizeExternalUrl(raw?: string): string | null {
  const trimmed = (raw || "").trim();
  if (!trimmed) return null;
  if (/^https?:\/\//i.test(trimmed)) return trimmed;
  if (trimmed.includes(".")) return `https://${trimmed}`;
  return null;
}

function resolveProjectLandingPageUrl(project: Project): string | null {
  const explicit = normalizeExternalUrl(project.landingPageUrl);
  if (explicit) return explicit;
  const webDeployments = (project.deployments || []).filter((d) => {
    const u = (d.url || "").toLowerCase();
    const prov = (d.provider || "").toLowerCase();
    const isStoreOrRelease =
      u.includes("play.google.com") ||
      u.includes("apps.apple.com") ||
      u.includes("testflight.apple.com") ||
      u.includes("/releases") ||
      prov.includes("play store") ||
      prov.includes("app store") ||
      prov.includes("testflight");
    return !isStoreOrRelease && Boolean(normalizeExternalUrl(d.url));
  });
  const preferred =
    webDeployments.find((d) => d.provider === "Deployed URL" || d.environmentType === "Production") ||
    webDeployments[0];
  if (preferred) return normalizeExternalUrl(preferred.url);
  const liveLink = (project.links || []).find((l) => /landing|website|live/i.test(l.title));
  return normalizeExternalUrl(liveLink?.url);
}

function relativeTime(iso?: string): string {
  if (!iso) return "Never opened";
  const diffSec = Math.max(0, Math.floor((Date.now() - new Date(iso).getTime()) / 1000));
  if (diffSec < 60) return "just now";
  const min = Math.floor(diffSec / 60);
  if (min < 60) return `${min} min ago`;
  const hr = Math.floor(min / 60);
  if (hr < 24) return `${hr} hr ago`;
  const days = Math.floor(hr / 24);
  return `${days}d ago`;
}

export default function App() {
  const [data, setData] = useState<DevDockData | null>(null);
  const [nav, setNav] = useState<NavDestination>({ kind: "all" });
  const [selectedProjectId, setSelectedProjectId] = useState<string | null>(null);
  const [search, setSearch] = useState("");
  const [selectedCategoryId, setSelectedCategoryId] = useState<string>("all");
  const [showNewProject, setShowNewProject] = useState(false);
  const [editingProject, setEditingProject] = useState<Project | null>(null);
  const [showNewProfile, setShowNewProfile] = useState(false);
  const [editingProfile, setEditingProfile] = useState<Workspace | null>(null);
  const [editingIDE, setEditingIDE] = useState<DevDockData["ides"][number] | null>(null);
  const [showCommandPalette, setShowCommandPalette] = useState(false);
  const [showUpdateModal, setShowUpdateModal] = useState(false);
  const [updateState, setUpdateState] = useState<UpdateStatusState>({
    phase: "idle",
    currentVersion: window.devdock.appVersion
  });
  const [toast, setToast] = useState<string | null>(null);
  const [toastHovered, setToastHovered] = useState(false);
  const toastTimerRef = useRef<ReturnType<typeof setTimeout> | null>(null);

  useEffect(() => {
    window.devdock.loadData().then(async (loaded) => {
      const detectedAccounts = await window.devdock.detectGitHubAccounts();
      const merged = detectedAccounts.length > 0 && loaded.accounts.length === 0
        ? { ...loaded, accounts: detectedAccounts }
        : loaded;
      setData(merged);
      document.documentElement.setAttribute("data-theme", merged.appearanceMode);
    });

    const unsubOpenProject = window.devdock.onTrayOpenProject((projectId) => {
      setSelectedProjectId(projectId);
    });
    const unsubOpenSettings = window.devdock.onTrayOpenSettings(() => {
      setSelectedProjectId(null);
      setNav({ kind: "settings" });
    });
    const unsubTrayData = window.devdock.onDataUpdatedFromTray((updated) => {
      setData(updated);
    });
    void window.devdock.getUpdateStatus().then((initialUpdate) => {
      setUpdateState(initialUpdate);
    });
    const unsubUpdateStatus = window.devdock.onUpdateStatus((nextState) => {
      setUpdateState(nextState);
    });
    return () => {
      unsubOpenProject();
      unsubOpenSettings();
      unsubTrayData();
      unsubUpdateStatus();
    };
  }, []);

  useEffect(() => {
    if (!toast || toastHovered) return;
    if (toastTimerRef.current) clearTimeout(toastTimerRef.current);
    toastTimerRef.current = setTimeout(() => {
      setToast(null);
    }, 3500);
    return () => {
      if (toastTimerRef.current) clearTimeout(toastTimerRef.current);
    };
  }, [toast, toastHovered]);

  useEffect(() => {
    const onKeyDown = (e: KeyboardEvent) => {
      if ((e.metaKey || e.ctrlKey) && e.key.toLowerCase() === "k") {
        e.preventDefault();
        setShowCommandPalette((v) => !v);
      } else if (e.key === "Escape") {
        setShowCommandPalette(false);
        setShowNewProject(false);
        setEditingProject(null);
        setShowNewProfile(false);
        setEditingProfile(null);
        setEditingIDE(null);
      }
    };
    window.addEventListener("keydown", onKeyDown);
    return () => window.removeEventListener("keydown", onKeyDown);
  }, []);

  const persist = async (next: DevDockData) => {
    setData(next);
    await window.devdock.saveData(next);
  };

  const notify = (msg: string) => {
    setToastHovered(false);
    setToast(msg);
  };

  const filteredProjects = useMemo(() => {
    if (!data) return [];
    const q = search.trim().toLowerCase();
    return data.projects.filter((p) => {
      if (nav.kind === "workspace" && p.workspaceId !== nav.id) return false;
      if (selectedCategoryId !== "all" && p.categoryId !== selectedCategoryId) return false;
      if (!q) return true;
      return (
        p.name.toLowerCase().includes(q) ||
        p.description.toLowerCase().includes(q) ||
        p.directory.toLowerCase().includes(q) ||
        p.tags.some((t) => t.toLowerCase().includes(q))
      );
    });
  }, [data, nav, search, selectedCategoryId]);

  const groupedByCategory = useMemo(() => {
    if (!data) return [];
    const groups: Array<{ category: ProjectCategory; projects: Project[] }> = [];
    for (const cat of data.categories) {
      const list = filteredProjects.filter((p) => p.categoryId === cat.id);
      if (list.length > 0) {
        groups.push({ category: cat, projects: list });
      }
    }
    const uncategorized = filteredProjects.filter(
      (p) => !data.categories.some((c) => c.id === p.categoryId)
    );
    if (uncategorized.length > 0) {
      groups.push({
        category: { id: "uncategorized", name: "Other", icon: "folder" },
        projects: uncategorized
      });
    }
    return groups;
  }, [data, filteredProjects]);

  if (!data) {
    return <div style={{ padding: 32 }}>Loading DevDock...</div>;
  }

  const activeWorkspace =
    nav.kind === "workspace" ? data.workspaces.find((w) => w.id === nav.id) : undefined;

  const selectedProject = selectedProjectId
    ? data.projects.find((p) => p.id === selectedProjectId) || null
    : null;

  const pageTitle = selectedProject
    ? selectedProject.name
    : nav.kind === "all"
    ? "All Projects"
    : nav.kind === "workspace"
    ? activeWorkspace?.name || "Profile"
    : nav.kind === "categories"
    ? "Profiles & Tags"
    : nav.kind === "accounts"
    ? "Connected Accounts"
    : nav.kind === "settings"
    ? "Settings"
    : "About DevDock";

  const handleLaunch = async (project: Project) => {
    const res = await window.devdock.launchProject(project.directory, project.ideId);
    if (!res.ok) {
      notify(res.error || "Failed to launch IDE");
      return;
    }
    const nextProjects = data.projects.map((p) =>
      p.id === project.id
        ? {
            ...p,
            openCount: (p.openCount ?? 0) + 1,
            lastOpenedAt: new Date().toISOString()
          }
        : p
    );
    await persist({ ...data, projects: nextProjects });
  };

  const handleToggleFavorite = async (project: Project) => {
    const nextProjects = data.projects.map((p) =>
      p.id === project.id ? { ...p, isFavorite: !p.isFavorite } : p
    );
    await persist({ ...data, projects: nextProjects });
  };

  const handleThemeChange = async (mode: AppearanceMode) => {
    document.documentElement.setAttribute("data-theme", mode);
    await window.devdock.setAppearance(mode);
    await persist({ ...data, appearanceMode: mode });
  };

  const handleCheckForUpdates = async (userInitiated = true) => {
    if (userInitiated) setShowUpdateModal(true);
    const next = await window.devdock.checkForUpdates(userInitiated);
    setUpdateState(next);
  };

  const handleDownloadAndInstallUpdate = async () => {
    const res = await window.devdock.downloadAndInstallUpdate();
    if (!res.ok && res.error) {
      notify(res.error);
    } else if (res.message) {
      notify(res.message);
    }
  };

  const handleSkipUpdateVersion = async (version: string) => {
    await persist({ ...data, skippedUpdateVersion: version });
    setShowUpdateModal(false);
    setUpdateState((prev) => ({
      ...prev,
      phase: "up-to-date",
      release: undefined,
      message: `v${version} was skipped.`
    }));
    notify(`Skipped DevDock v${version}.`);
  };

  const hasVisibleUpdate = Boolean(
    updateState.release &&
      updateState.phase !== "up-to-date" &&
      data.skippedUpdateVersion !== updateState.release.version
  );

  const groupByCategory = data.projectsGroupByCategory ?? false;
  const cardStyle: ProjectCardStyle = data.projectsCardStyle ?? "Default";
  const shouldGroupProjects = groupByCategory && selectedCategoryId === "all";
  const collectionClassName =
    cardStyle === "List"
      ? "projects-list"
      : cardStyle === "Compact"
      ? "projects-grid-compact"
      : "projects-grid";

  const renderProjectCard = (project: Project, category: ProjectCategory) => {
    const ws = data.workspaces.find((w) => w.id === project.workspaceId);
    const st = data.statuses.find((s) => s.id === project.statusId);
    const ide = data.ides.find((i) => i.id === project.ideId);
    const accent = ws?.colorHex || "#0a84ff";
    const statusColor = st?.colorHex || "#10B981";
    const landingUrl = resolveProjectLandingPageUrl(project);
    const openedLabel =
      (project.openCount ?? 0) > 0
        ? `${project.openCount}× • ${project.lastOpenedAt ? relativeTime(project.lastOpenedAt) : "opened"}`
        : project.lastOpenedAt
        ? `Opened ${relativeTime(project.lastOpenedAt)}`
        : "Never opened";

    const actionButtons = (
      <div style={{ display: "flex", alignItems: "center", gap: 6, flexShrink: 0 }} onClick={(e) => e.stopPropagation()}>
        <button
          className="btn btn-compact"
          disabled={!landingUrl}
          style={{ opacity: landingUrl ? 1 : 0.4 }}
          onClick={() => {
            if (landingUrl) void window.devdock.openExternal(landingUrl);
          }}
          title={landingUrl ? `Open Landing Page (${landingUrl})` : "No Landing Page URL set — configure in Project Settings"}
        >
          <Globe size={13} color={landingUrl ? "#0ea5e9" : "currentColor"} />
        </button>
        <button
          className="btn btn-compact"
          onClick={() => void handleToggleFavorite(project)}
          title="Favorite"
        >
          <Star
            size={13}
            fill={project.isFavorite ? "#eab308" : "none"}
            color={project.isFavorite ? "#eab308" : "currentColor"}
          />
        </button>
        <button
          className="btn btn-compact"
          onClick={() => setSelectedProjectId(project.id)}
          title="Project Details"
        >
          <MoreHorizontal size={13} />
        </button>
        <button
          className="btn btn-primary btn-pill"
          onClick={() => void handleLaunch(project)}
        >
          Open
        </button>
      </div>
    );

    if (cardStyle === "List") {
      return (
        <div
          key={project.id}
          className="project-card list"
          style={{
            backgroundImage: `radial-gradient(circle at 4% 50%, ${accent}1a, transparent 42%)`
          }}
          onClick={() => setSelectedProjectId(project.id)}
        >
          <div
            className="icon-badge"
            style={{
              width: 34,
              height: 34,
              borderRadius: 9,
              background: `${accent}22`,
              color: accent
            }}
          >
            <CategoryIcon icon={project.icon || category.icon} size={17} color={accent} />
          </div>
          <div style={{ flex: 1, minWidth: 160 }}>
            <div style={{ fontSize: 14, fontWeight: 700, whiteSpace: "nowrap", overflow: "hidden", textOverflow: "ellipsis" }}>
              {project.name}
            </div>
            <div style={{ fontSize: 11.5, color: "var(--text-secondary)", whiteSpace: "nowrap", overflow: "hidden", textOverflow: "ellipsis" }}>
              {ws?.name || "Profile"} • {category.name} • {ide?.name || "Default IDE"}
            </div>
          </div>
          <div
            className="status-pill"
            style={{
              background: `${statusColor}20`,
              color: statusColor,
              flexShrink: 0
            }}
          >
            <span style={{ width: 5.5, height: 5.5, borderRadius: 999, background: statusColor }} />
            <span>{st?.name || "Active"}</span>
          </div>
          <span style={{ fontSize: 11, color: "var(--text-secondary)", minWidth: 96, textAlign: "right", flexShrink: 0 }}>
            {openedLabel}
          </span>
          {actionButtons}
        </div>
      );
    }

    if (cardStyle === "Compact") {
      return (
        <div
          key={project.id}
          className="project-card compact"
          style={{
            backgroundImage: `radial-gradient(circle at 14% 16%, ${accent}22, transparent 58%)`
          }}
          onClick={() => setSelectedProjectId(project.id)}
        >
          <div style={{ display: "flex", alignItems: "flex-start", gap: 10, marginBottom: 10 }}>
            <div
              className="icon-badge"
              style={{
                width: 40,
                height: 40,
                borderRadius: 10,
                background: `${accent}22`,
                color: accent
              }}
            >
              <CategoryIcon icon={project.icon || category.icon} size={19} color={accent} />
            </div>
            <div style={{ flex: 1, minWidth: 0 }}>
              <div style={{ fontSize: 14.5, fontWeight: 700, whiteSpace: "nowrap", overflow: "hidden", textOverflow: "ellipsis" }}>
                {project.name}
              </div>
              <div style={{ fontSize: 11.5, color: "var(--text-secondary)", whiteSpace: "nowrap", overflow: "hidden", textOverflow: "ellipsis" }}>
                {ws?.name || "Profile"} • {category.name}
              </div>
            </div>
            <div
              className="status-pill"
              style={{
                background: `${statusColor}20`,
                color: statusColor,
                flexShrink: 0
              }}
            >
              <span style={{ width: 5.5, height: 5.5, borderRadius: 999, background: statusColor }} />
              <span>{st?.name || "Active"}</span>
            </div>
          </div>

          <div style={{ fontSize: 11.5, color: "var(--text-secondary)", marginBottom: 10 }}>
            {ide?.name || "Default IDE"}
          </div>

          <div
            className="row-between"
            style={{
              paddingTop: 9,
              borderTop: "1px solid var(--border-color)"
            }}
            onClick={(e) => e.stopPropagation()}
          >
            <span style={{ fontSize: 11, color: "var(--text-secondary)" }}>
              {openedLabel}
            </span>
            {actionButtons}
          </div>
        </div>
      );
    }

    return (
      <div
        key={project.id}
        className="project-card"
        style={{
          backgroundImage: `radial-gradient(circle at 14% 16%, ${accent}22, transparent 58%)`
        }}
        onClick={() => setSelectedProjectId(project.id)}
      >
        <div className="row-between" style={{ marginBottom: 14 }}>
          <div
            className="icon-badge"
            style={{
              width: 52,
              height: 52,
              background: `${accent}22`,
              color: accent
            }}
          >
            <CategoryIcon icon={project.icon || category.icon} size={24} color={accent} />
          </div>
          <div
            className="status-pill"
            style={{
              background: `${statusColor}20`,
              color: statusColor
            }}
          >
            <span
              style={{
                width: 6,
                height: 6,
                borderRadius: 999,
                background: statusColor
              }}
            />
            <span>{st?.name || "Active"}</span>
          </div>
        </div>

        <div style={{ fontSize: 16, fontWeight: 700, marginBottom: 3 }}>
          {project.name}
        </div>
        <div style={{ fontSize: 12, color: "var(--text-secondary)", marginBottom: 10 }}>
          {ws?.name || "Profile"} • {category.name}
        </div>
        <div
          style={{
            fontSize: 12.5,
            color: "var(--text-secondary)",
            marginBottom: 12,
            minHeight: 34,
            lineHeight: 1.4
          }}
        >
          {project.description || project.directory}
        </div>
        <div style={{ fontSize: 12, color: "var(--text-secondary)", marginBottom: 14 }}>
          {ide?.name || "Default IDE"}
        </div>

        <div
          className="row-between"
          style={{
            paddingTop: 10,
            borderTop: "1px solid var(--border-color)"
          }}
          onClick={(e) => e.stopPropagation()}
        >
          <span style={{ fontSize: 11.5, color: "var(--text-secondary)" }}>
            {openedLabel}
          </span>
          {actionButtons}
        </div>
      </div>
    );
  };

  return (
    <div className="app-shell">
      <aside className="sidebar">
        {window.devdock.platform === "darwin" && <div className="sidebar-mac-pad" />}

        <div className="sidebar-section-label">Projects</div>
        <button
          className={`sidebar-item ${!selectedProject && nav.kind === "all" ? "active" : ""}`}
          onClick={() => {
            setSelectedProjectId(null);
            setNav({ kind: "all" });
          }}
        >
          <Inbox size={16} />
          <span>All Projects</span>
          <span className="sidebar-count">{data.projects.length}</span>
        </button>

        <div className="sidebar-section-label">Profiles</div>
        {data.workspaces
          .filter((w) => !w.isArchived)
          .map((ws) => {
            const count = data.projects.filter((p) => p.workspaceId === ws.id).length;
            const isActive = !selectedProject && nav.kind === "workspace" && nav.id === ws.id;
            return (
              <button
                key={ws.id}
                className={`sidebar-item ${isActive ? "active" : ""}`}
                onClick={() => {
                  setSelectedProjectId(null);
                  setNav({ kind: "workspace", id: ws.id });
                }}
              >
                <ProfileIcon icon={ws.icon} size={16} color={isActive ? "#ffffff" : ws.colorHex} />
                <span>{ws.name}</span>
                {count > 0 && <span className="sidebar-count">{count}</span>}
              </button>
            );
          })}
        <button className="sidebar-item" onClick={() => setShowNewProfile(true)}>
          <Plus size={16} />
          <span>New Profile</span>
        </button>

        <div className="sidebar-section-label">Library & System</div>
        <button
          className={`sidebar-item ${!selectedProject && nav.kind === "categories" ? "active" : ""}`}
          onClick={() => {
            setSelectedProjectId(null);
            setNav({ kind: "categories" });
          }}
        >
          <Layers size={16} />
          <span>Profiles & Tags</span>
        </button>
        <button
          className={`sidebar-item ${!selectedProject && nav.kind === "accounts" ? "active" : ""}`}
          onClick={() => {
            setSelectedProjectId(null);
            setNav({ kind: "accounts" });
          }}
        >
          <KeyRound size={16} />
          <span>Connected Accounts</span>
        </button>
        <button
          className={`sidebar-item ${!selectedProject && nav.kind === "settings" ? "active" : ""}`}
          onClick={() => {
            setSelectedProjectId(null);
            setNav({ kind: "settings" });
          }}
        >
          <Settings size={16} />
          <span>Settings</span>
        </button>

        <div className="sidebar-section-label">About</div>
        {hasVisibleUpdate && updateState.release && (
          <button
            className="sidebar-item"
            style={{ color: "var(--accent)", fontWeight: 600 }}
            onClick={() => setShowUpdateModal(true)}
          >
            <ArrowDownCircle size={16} />
            <span>Update v{updateState.release.version}</span>
          </button>
        )}
        <button
          className={`sidebar-item ${!selectedProject && nav.kind === "about" ? "active" : ""}`}
          onClick={() => {
            setSelectedProjectId(null);
            setNav({ kind: "about" });
          }}
        >
          <Info size={16} />
          <span>About</span>
        </button>
      </aside>

      <main className="main-area">
        <header className="topbar">
          <div className="topbar-title">DevDock — {pageTitle}</div>
          <div className="topbar-actions">
            <button className="btn btn-compact" onClick={() => setShowCommandPalette(true)} title="⌘/Ctrl+K">
              <Search size={14} />
            </button>
            <button className="btn btn-compact" onClick={() => setShowNewProject(true)} title="New Project">
              <Plus size={14} />
            </button>
          </div>
        </header>

        <div className="content-scroll">
          {selectedProject ? (
            <ProjectCommandCenter
              project={selectedProject}
              data={data}
              onBack={() => setSelectedProjectId(null)}
              onLaunch={() => void handleLaunch(selectedProject)}
              onToggleFavorite={() => void handleToggleFavorite(selectedProject)}
              onPersist={persist}
              onDeleted={() => setSelectedProjectId(null)}
              notify={notify}
            />
          ) : nav.kind === "all" || nav.kind === "workspace" ? (
            <div>
              <div className="row-between" style={{ marginBottom: 16 }}>
                <div style={{ display: "flex", alignItems: "center", gap: 14 }}>
                  <div
                    className="icon-badge"
                    style={{
                      width: 48,
                      height: 48,
                      background: `${activeWorkspace?.colorHex || "#0a84ff"}20`,
                      color: activeWorkspace?.colorHex || "#0a84ff"
                    }}
                  >
                    <ProfileIcon
                      icon={activeWorkspace?.icon || "Layers"}
                      size={24}
                      color={activeWorkspace?.colorHex || "#0a84ff"}
                    />
                  </div>
                  <div>
                    <h1 style={{ margin: 0, fontSize: 24 }}>{pageTitle}</h1>
                    <p style={{ margin: "3px 0 0", color: "var(--text-secondary)", fontSize: 13 }}>
                      {activeWorkspace?.description || "Every project across all profiles."}
                    </p>
                  </div>
                </div>
                <div style={{ display: "flex", gap: 8 }}>
                  {activeWorkspace && (
                    <button className="btn" onClick={() => setEditingProfile(activeWorkspace)}>
                      <Pencil size={13} />
                      <span>Edit</span>
                    </button>
                  )}
                  <button className="btn btn-primary" onClick={() => setShowNewProject(true)}>
                    <Plus size={14} />
                    <span>New Project</span>
                  </button>
                </div>
              </div>

              <div className="projects-toolbar">
                <div style={{ flex: "1 1 260px", maxWidth: 460 }}>
                  <input
                    className="input"
                    placeholder="Search projects, descriptions, or tags..."
                    value={search}
                    onChange={(e) => setSearch(e.target.value)}
                  />
                </div>
                <div className="projects-toolbar-controls">
                  <button
                    type="button"
                    className={`btn btn-compact ${groupByCategory ? "btn-toggle-active" : ""}`}
                    aria-pressed={groupByCategory}
                    onClick={() => void persist({ ...data, projectsGroupByCategory: !groupByCategory })}
                    title="Group projects by category when viewing All Types"
                  >
                    <Layers size={13} />
                    <span>Group by Category</span>
                  </button>
                  <div className="segmented segmented-compact" role="group" aria-label="Card Style">
                    {(
                      [
                        { id: "Default" as ProjectCardStyle, label: "Default", icon: Grid2x2, title: "Default cards with description" },
                        { id: "Compact" as ProjectCardStyle, label: "Compact", icon: Grid3x3, title: "Compact cards without description" },
                        { id: "List" as ProjectCardStyle, label: "List", icon: List, title: "Compact list rows" }
                      ]
                    ).map(({ id, label, icon: Icon, title }) => (
                      <button
                        key={id}
                        type="button"
                        className={`segmented-item ${cardStyle === id ? "active" : ""}`}
                        aria-pressed={cardStyle === id}
                        title={title}
                        onClick={() => void persist({ ...data, projectsCardStyle: id })}
                      >
                        <Icon size={13} />
                        <span>{label}</span>
                      </button>
                    ))}
                  </div>
                </div>
              </div>

              <div className="filter-chips">
                <button
                  className={`filter-chip ${selectedCategoryId === "all" ? "selected" : ""}`}
                  onClick={() => setSelectedCategoryId("all")}
                >
                  All Types
                </button>
                {data.categories.map((cat) => (
                  <button
                    key={cat.id}
                    className={`filter-chip ${selectedCategoryId === cat.id ? "selected" : ""}`}
                    onClick={() => setSelectedCategoryId(cat.id)}
                  >
                    <CategoryIcon icon={cat.icon} size={13} />
                    <span>{cat.name}</span>
                  </button>
                ))}
              </div>

              {filteredProjects.length === 0 ? (
                <div className="card" style={{ textAlign: "center", padding: 48, marginTop: 20 }}>
                  <Folder size={36} style={{ opacity: 0.5, marginBottom: 10 }} />
                  <h3 style={{ margin: "0 0 6px" }}>No Projects Yet</h3>
                  <p style={{ margin: "0 0 16px", color: "var(--text-secondary)", fontSize: 13 }}>
                    Add a local project directory to launch it in Antigravity IDE, Cursor, VS Code, or any installed editor.
                  </p>
                  <button className="btn btn-primary" onClick={() => setShowNewProject(true)}>
                    <Plus size={14} /> Add Project
                  </button>
                </div>
              ) : shouldGroupProjects ? (
                <div style={{ display: "flex", flexDirection: "column", gap: 22, marginTop: 20 }}>
                  {groupedByCategory.map(({ category, projects }) => (
                    <div key={category.id}>
                      <div style={{ display: "flex", alignItems: "center", gap: 8 }}>
                        <CategoryIcon icon={category.icon} size={16} color="var(--accent)" />
                        <span style={{ fontSize: 15.5, fontWeight: 600 }}>{category.name}</span>
                        <span
                          style={{
                            fontSize: 11,
                            fontWeight: 600,
                            padding: "2px 8px",
                            borderRadius: 999,
                            background: "var(--bg-hover)",
                            color: "var(--text-secondary)"
                          }}
                        >
                          {projects.length}
                        </span>
                      </div>

                      <div className={collectionClassName}>
                        {projects.map((project) => renderProjectCard(project, category))}
                      </div>
                    </div>
                  ))}
                </div>
              ) : (
                <div className={collectionClassName} style={{ marginTop: 18 }}>
                  {filteredProjects.map((project) => {
                    const cat = data.categories.find((c) => c.id === project.categoryId) || {
                      id: "uncategorized",
                      name: "Other",
                      icon: "folder"
                    };
                    return renderProjectCard(project, cat);
                  })}
                </div>
              )}
            </div>
          ) : null}

          {!selectedProject && nav.kind === "categories" && (
            <ProfilesAndTagsView
              data={data}
              onPersist={persist}
              onNewProfile={() => setShowNewProfile(true)}
              onEditProfile={(ws) => setEditingProfile(ws)}
              notify={notify}
            />
          )}

          {!selectedProject && nav.kind === "accounts" && (
            <ConnectedAccountsView
              data={data}
              onPersist={persist}
              notify={notify}
            />
          )}

          {!selectedProject && nav.kind === "settings" && (
            <SettingsView
              data={data}
              onPersist={persist}
              onThemeChange={handleThemeChange}
              onEditIDE={setEditingIDE}
              notify={notify}
              updateState={updateState}
              onCheckForUpdates={() => void handleCheckForUpdates(true)}
              onOpenUpdateModal={() => setShowUpdateModal(true)}
            />
          )}

          {!selectedProject && nav.kind === "about" && (
            <div className="about-container">
              <img
                src="./app-icon.png"
                alt={appCopy.app.name}
                style={{
                  width: 84,
                  height: 84,
                  borderRadius: 18,
                  marginBottom: 14,
                  boxShadow: "0 10px 24px rgba(0,0,0,0.22)"
                }}
              />
              <h1 style={{ margin: "0 0 6px", fontSize: 26 }}>{appCopy.app.name}</h1>
              <div
                style={{
                  display: "inline-block",
                  fontSize: 12,
                  fontFamily: "monospace",
                  color: "var(--text-secondary)",
                  background: "var(--bg-hover)",
                  padding: "3px 10px",
                  borderRadius: 999,
                  marginBottom: 10
                }}
              >
                Version {window.devdock.appVersion}
              </div>
              <p style={{ margin: "0 0 22px", fontSize: 13.5, color: "var(--text-secondary)" }}>
                {appCopy.app.subtitle.replace(" for macOS", "")}
              </p>

              <div className="card" style={{ textAlign: "left" }}>
                <div className="row-between">
                  <span style={{ color: "var(--text-secondary)", fontSize: 13 }}>Developer</span>
                  <span style={{ fontSize: 13 }}>{appCopy.app.developer}</span>
                </div>
                <div className="divider" />
                <div className="row-between">
                  <span style={{ color: "var(--text-secondary)", fontSize: 13 }}>App ID</span>
                  <span style={{ fontSize: 13, fontFamily: "monospace" }}>{appCopy.app.bundleId}</span>
                </div>
              </div>

              <div style={{ display: "flex", justifyContent: "center", marginBottom: 16 }}>
                {hasVisibleUpdate && updateState.release ? (
                  <button className="btn btn-primary" onClick={() => setShowUpdateModal(true)}>
                    <ArrowDownCircle size={14} />
                    <span>Update to v{updateState.release.version}</span>
                  </button>
                ) : (
                  <button
                    className="btn"
                    onClick={() => void handleCheckForUpdates(true)}
                    disabled={updateState.phase === "checking"}
                  >
                    <RefreshCw size={14} />
                    <span>{updateState.phase === "checking" ? "Checking…" : "Check for Updates"}</span>
                  </button>
                )}
              </div>

              <div style={{ display: "flex", justifyContent: "center", gap: 14, marginTop: 20 }}>
                <button className="btn btn-compact" onClick={() => void window.devdock.openExternal(appCopy.app.links.website)}>
                  Website
                </button>
                <button className="btn btn-compact" onClick={() => void window.devdock.openExternal(appCopy.app.links.github)}>
                  GitHub
                </button>
                <button className="btn btn-compact" onClick={() => void window.devdock.openExternal(appCopy.app.links.releases)}>
                  Releases
                </button>
                <button className="btn btn-compact" onClick={() => void window.devdock.openExternal(appCopy.app.links.issues)}>
                  Report Issue
                </button>
              </div>
              <div className="about-legal-links">
                <button
                  type="button"
                  className="about-legal-link"
                  onClick={() => void window.devdock.openExternal("https://devdock.sunnysahsi.com/privacy")}
                >
                  <span>Privacy Policy</span>
                  <ArrowUpRight size={11} />
                </button>
                <span style={{ color: "var(--text-secondary)", opacity: 0.5, fontSize: 12 }}>•</span>
                <button
                  type="button"
                  className="about-legal-link"
                  onClick={() => void window.devdock.openExternal("https://devdock.sunnysahsi.com/terms")}
                >
                  <span>Terms & Licenses</span>
                  <ArrowUpRight size={11} />
                </button>
              </div>
              <p style={{ marginTop: 12, fontSize: 11.5, color: "var(--text-secondary)" }}>
                {appCopy.app.copyright}
              </p>
            </div>
          )}
        </div>
      </main>

      {(showNewProject || editingProject) && (
        <ProjectEditorModal
          existing={editingProject}
          workspaces={data.workspaces}
          categories={data.categories}
          statuses={data.statuses}
          ides={data.ides}
          accounts={data.accounts}
          defaultWorkspaceId={nav.kind === "workspace" ? nav.id : data.workspaces[0]?.id || "ws-personal"}
          onClose={() => {
            setShowNewProject(false);
            setEditingProject(null);
          }}
          onSave={async (project) => {
            const exists = data.projects.some((p) => p.id === project.id);
            const nextProjects = exists
              ? data.projects.map((p) => (p.id === project.id ? project : p))
              : [project, ...data.projects];
            await persist({ ...data, projects: nextProjects });
            setSelectedProjectId(project.id);
            setShowNewProject(false);
            setEditingProject(null);
          }}
        />
      )}

      {(showNewProfile || editingProfile) && (
        <ProfileEditorModal
          existing={editingProfile}
          accounts={data.accounts}
          onClose={() => {
            setShowNewProfile(false);
            setEditingProfile(null);
          }}
          onSave={async (ws) => {
            const exists = data.workspaces.some((w) => w.id === ws.id);
            const nextWorkspaces = exists
              ? data.workspaces.map((w) => (w.id === ws.id ? ws : w))
              : [...data.workspaces, ws];
            await persist({ ...data, workspaces: nextWorkspaces });
            setNav({ kind: "workspace", id: ws.id });
            setShowNewProfile(false);
            setEditingProfile(null);
          }}
        />
      )}

      {editingIDE && (
        <IDEEditorModal
          ide={editingIDE}
          onClose={() => setEditingIDE(null)}
          onSave={async (updated) => {
            const nextIDEs = data.ides.map((i) => (i.id === updated.id ? updated : i));
            await persist({ ...data, ides: nextIDEs });
            setEditingIDE(null);
          }}
        />
      )}

      {showUpdateModal && (
        <UpdateModal
          updateState={updateState}
          onClose={() => setShowUpdateModal(false)}
          onCheckAgain={() => void handleCheckForUpdates(true)}
          onInstall={() => void handleDownloadAndInstallUpdate()}
          onSkipVersion={(ver) => void handleSkipUpdateVersion(ver)}
        />
      )}

      {showCommandPalette && (
        <div className="modal-backdrop" onClick={() => setShowCommandPalette(false)}>
          <div className="modal-panel" onClick={(e) => e.stopPropagation()}>
            <input
              autoFocus
              className="input"
              placeholder="Jump to project..."
              value={search}
              onChange={(e) => setSearch(e.target.value)}
            />
            <div style={{ marginTop: 12, maxHeight: 280, overflowY: "auto" }}>
              {filteredProjects.slice(0, 8).map((p) => (
                <button
                  key={p.id}
                  className="sidebar-item"
                  onClick={() => {
                    setShowCommandPalette(false);
                    setSelectedProjectId(p.id);
                  }}
                >
                  <Code2 size={15} />
                  <span>{p.name}</span>
                  <span className="sidebar-count">{p.directory}</span>
                </button>
              ))}
              {filteredProjects.length === 0 && (
                <div style={{ padding: 12, fontSize: 12.5, color: "var(--text-secondary)" }}>
                  No matching projects.
                </div>
              )}
            </div>
          </div>
        </div>
      )}

      {toast && (
        <div
          onMouseEnter={() => setToastHovered(true)}
          onMouseLeave={() => setToastHovered(false)}
          style={{
            position: "fixed",
            top: 58,
            right: 20,
            maxWidth: 360,
            display: "flex",
            alignItems: "center",
            gap: 10,
            background: "var(--bg-card)",
            border: "1px solid var(--border-color)",
            padding: "10px 14px",
            borderRadius: 12,
            fontSize: 13,
            boxShadow: "0 12px 32px rgba(0,0,0,0.22)",
            zIndex: 250
          }}
        >
          <CheckCircle2 size={15} color="#10b981" style={{ flexShrink: 0 }} />
          <span style={{ flex: 1, lineHeight: 1.35 }}>{toast}</span>
          <button
            type="button"
            onClick={() => setToast(null)}
            style={{
              border: "none",
              background: "transparent",
              color: "var(--text-secondary)",
              cursor: "pointer",
              padding: 2,
              display: "inline-flex"
            }}
            title="Dismiss"
          >
            <X size={13} />
          </button>
        </div>
      )}
    </div>
  );
}

const COMMAND_CENTER_TABS = [
  { id: "Overview", label: "Overview", icon: LayoutGrid },
  { id: "Notes", label: "Notes", icon: FileText },
  { id: "Deployments", label: "Deployments", icon: Cloud },
  { id: "Links & Resources", label: "Links & Resources", icon: Link2 },
  { id: "Settings", label: "Settings", icon: Settings }
] as const;

type CommandCenterTabId = (typeof COMMAND_CENTER_TABS)[number]["id"];

const PROJECT_ICON_OPTIONS = [
  { symbol: "cube.box.fill", label: "App / Package" },
  { symbol: "globe", label: "Web / Frontend" },
  { symbol: "iphone", label: "Mobile App" },
  { symbol: "server.rack", label: "Backend / Server" },
  { symbol: "terminal", label: "CLI / Script" },
  { symbol: "laptop", label: "Desktop App" },
  { symbol: "gearshape.2.fill", label: "Automation" },
  { symbol: "folder.fill", label: "Project Folder" }
];

function ProjectCommandCenter({
  project,
  data,
  onBack,
  onLaunch,
  onToggleFavorite,
  onPersist,
  onDeleted,
  notify
}: {
  project: Project;
  data: DevDockData;
  onBack: () => void;
  onLaunch: () => void;
  onToggleFavorite: () => void;
  onPersist: (next: DevDockData) => Promise<void>;
  onDeleted: () => void;
  notify: (msg: string) => void;
}) {
  const [selectedTab, setSelectedTab] = useState<CommandCenterTabId>("Overview");
  const [git, setGit] = useState<GitStatusSummary | null>(null);
  const [workflowRuns, setWorkflowRuns] = useState<GitHubWorkflowRunItem[]>([]);
  const [isSyncing, setIsSyncing] = useState(false);
  const [syncError, setSyncError] = useState<string | null>(null);
  const [suggestedDeployments, setSuggestedDeployments] = useState<SuggestedDeploymentItem[]>([]);

  const [showConnectRepo, setShowConnectRepo] = useState(false);
  const [editingDeployment, setEditingDeployment] = useState<
    DeploymentEnvironment | { prefill: SuggestedDeploymentItem } | "new" | null
  >(null);
  const [editingLink, setEditingLink] = useState<ProjectLink | "new" | null>(null);
  const [showDeleteConfirm, setShowDeleteConfirm] = useState(false);

  const [deployFilter, setDeployFilter] = useState("All");
  const [quickLinkTitle, setQuickLinkTitle] = useState("");
  const [quickLinkURL, setQuickLinkURL] = useState("");

  // Settings tab edit mode & drafts
  const [isEditingSettings, setIsEditingSettings] = useState(false);
  const [draftName, setDraftName] = useState(project.name);
  const [draftDescription, setDraftDescription] = useState(project.description);
  const [draftIcon, setDraftIcon] = useState(project.icon || "cube.box.fill");
  const [draftWorkspaceId, setDraftWorkspaceId] = useState(project.workspaceId);
  const [draftCategoryId, setDraftCategoryId] = useState(project.categoryId);
  const [draftStatusId, setDraftStatusId] = useState(project.statusId);
  const [draftDirectory, setDraftDirectory] = useState(project.directory);
  const [draftIdeId, setDraftIdeId] = useState(project.ideId || "");
  const [draftGitHubAccountId, setDraftGitHubAccountId] = useState(project.gitHubAccountId || "");
  const [draftTagsText, setDraftTagsText] = useState(project.tags.join(", "));
  const [draftLandingPageUrl, setDraftLandingPageUrl] = useState(project.landingPageUrl || "");

  const workspace = data.workspaces.find((w) => w.id === project.workspaceId);
  const category = data.categories.find((c) => c.id === project.categoryId);
  const status = data.statuses.find((s) => s.id === project.statusId);
  const ide = data.ides.find((i) => i.id === project.ideId);
  const effectiveAccount =
    data.accounts.find((a) => a.id === project.gitHubAccountId) ||
    data.accounts.find((a) => a.id === workspace?.defaultGitHubAccountId);
  const primaryRepo = project.repositories.find((r) => r.isPrimary) || project.repositories[0];

  const updateCurrentProject = async (updater: (p: Project) => Project) => {
    const updated = updater({ ...project, updatedAt: new Date().toISOString() });
    await onPersist({
      ...data,
      projects: data.projects.map((p) => (p.id === project.id ? updated : p))
    });
  };

  useEffect(() => {
    setDraftName(project.name);
    setDraftDescription(project.description);
    setDraftIcon(project.icon || "cube.box.fill");
    setDraftWorkspaceId(project.workspaceId);
    setDraftCategoryId(project.categoryId);
    setDraftStatusId(project.statusId);
    setDraftDirectory(project.directory);
    setDraftIdeId(project.ideId || "");
    setDraftGitHubAccountId(project.gitHubAccountId || "");
    setDraftTagsText(project.tags.join(", "));
    setDraftLandingPageUrl(project.landingPageUrl || "");
    if (project.directory) {
      void window.devdock.inspectGit(project.directory).then(setGit);
    } else {
      setGit(null);
    }
  }, [project.id, project.directory]);

  useEffect(() => {
    void window.devdock
      .suggestDeployments(
        project.directory || "",
        project.name,
        category?.name || "",
        project.repositories.map((r) => r.repositoryUrl),
        project.deployments.map((d) => d.url)
      )
      .then(setSuggestedDeployments);
  }, [project.id, project.directory, project.name, category?.name, project.repositories, project.deployments]);

  useEffect(() => {
    const onKey = (e: KeyboardEvent) => {
      if (e.key === "Escape") {
        setShowConnectRepo(false);
        setEditingDeployment(null);
        setEditingLink(null);
        setShowDeleteConfirm(false);
      }
    };
    window.addEventListener("keydown", onKey);
    return () => window.removeEventListener("keydown", onKey);
  }, []);

  const syncPrimaryRepo = async (repoFullName?: string) => {
    const target = repoFullName || primaryRepo?.fullName;
    if (!target) return;
    setIsSyncing(true);
    setSyncError(null);
    const res = await window.devdock.fetchGitHubWorkflowRuns(target);
    if (res.error) {
      setSyncError(res.error);
    } else {
      setWorkflowRuns(res.runs);
    }
    setIsSyncing(false);
  };

  useEffect(() => {
    if (primaryRepo?.fullName) {
      void syncPrimaryRepo(primaryRepo.fullName);
    } else {
      setWorkflowRuns([]);
    }
  }, [primaryRepo?.fullName]);

  const accentColor = workspace?.colorHex || "#0a84ff";
  const statusColor = status?.colorHex || "#10B981";
  const projectNotesList: ProjectNote[] = project.projectNotes || [];

  const tabBadge = (tabId: CommandCenterTabId): number | null => {
    if (tabId === "Notes" && projectNotesList.length > 0) return projectNotesList.length;
    if (tabId === "Deployments" && project.deployments.length > 0) return project.deployments.length;
    if (tabId === "Links & Resources" && project.links.length > 0) return project.links.length;
    return null;
  };

  return (
    <div style={{ margin: "-24px", display: "flex", flexDirection: "column", minHeight: "100%" }}>
      {/* Header Section */}
      <div
        style={{
          padding: "14px 24px",
          backgroundImage: `radial-gradient(circle at 8% 65%, ${accentColor}24, ${accentColor}08 35%, transparent 65%)`
        }}
      >
        {/* Breadcrumb */}
        <div style={{ display: "flex", alignItems: "center", gap: 6, marginBottom: 12 }}>
          <button
            className="btn btn-compact"
            style={{ borderRadius: 999, height: 24, fontSize: 11.5 }}
            onClick={onBack}
          >
            <ChevronLeft size={12} />
            <span>All Projects</span>
          </button>
          {workspace && (
            <>
              <span style={{ color: "var(--text-secondary)", fontSize: 11 }}>/</span>
              <span style={{ fontSize: 11.5, fontWeight: 500, color: workspace.colorHex }}>{workspace.name}</span>
            </>
          )}
          <span style={{ color: "var(--text-secondary)", fontSize: 11 }}>/</span>
          <span style={{ fontSize: 11.5, fontWeight: 500, color: "var(--text-secondary)" }}>{project.name}</span>
        </div>

        <div className="row-between">
          <div style={{ display: "flex", alignItems: "center", gap: 14 }}>
            <div
              className="icon-badge"
              style={{ width: 48, height: 48, background: `${accentColor}22`, color: accentColor }}
            >
              <CategoryIcon icon={project.icon || category?.icon || "cube.box.fill"} size={22} color={accentColor} />
            </div>
            <div>
              <div style={{ display: "flex", alignItems: "center", gap: 8 }}>
                <h1 style={{ margin: 0, fontSize: 21 }}>{project.name}</h1>
                <button
                  style={{ border: "none", background: "transparent", cursor: "pointer", padding: 2 }}
                  onClick={onToggleFavorite}
                  title={project.isFavorite ? "Remove from Favorites" : "Add to Favorites"}
                >
                  <Star
                    size={16}
                    fill={project.isFavorite ? "#eab308" : "none"}
                    color={project.isFavorite ? "#eab308" : "var(--text-secondary)"}
                  />
                </button>
                <span className="status-pill" style={{ background: `${statusColor}20`, color: statusColor }}>
                  <StatusIcon icon={status?.icon || "hammer.fill"} size={11} color={statusColor} />
                  <span>{status?.name || "Active"}</span>
                </span>
              </div>
              <div style={{ display: "flex", alignItems: "center", gap: 8, marginTop: 4, fontSize: 12, color: "var(--text-secondary)" }}>
                {workspace && (
                  <select
                    value={project.workspaceId}
                    onChange={(e) => void updateCurrentProject((p) => ({ ...p, workspaceId: e.target.value }))}
                    style={{
                      border: "none",
                      background: "transparent",
                      color: workspace.colorHex,
                      fontWeight: 600,
                      fontSize: 12,
                      cursor: "pointer"
                    }}
                    title="Move project to another workspace"
                  >
                    {data.workspaces
                      .filter((w) => !w.isArchived)
                      .map((w) => (
                        <option key={w.id} value={w.id}>
                          {w.name}
                        </option>
                      ))}
                  </select>
                )}
                {category && <span>• {category.name}</span>}
                {ide && <span>• {ide.name}</span>}
                {effectiveAccount && (
                  <span style={{ color: "#6366f1", fontWeight: 500 }}>• @{effectiveAccount.accountName}</span>
                )}
              </div>
            </div>
          </div>

          <div style={{ display: "flex", alignItems: "center", gap: 8 }}>
            {project.directory && (
              <>
                <button
                  className="btn"
                  style={{ width: 34, padding: 0, justifyContent: "center" }}
                  onClick={() => void window.devdock.openFolder(project.directory)}
                  title="Open Folder"
                >
                  <Folder size={14} />
                </button>
                <button
                  className="btn"
                  style={{ width: 34, padding: 0, justifyContent: "center" }}
                  onClick={() => void window.devdock.openTerminal(project.directory)}
                  title="Open in Terminal"
                >
                  <Terminal size={14} />
                </button>
              </>
            )}
            {primaryRepo && (
              <button
                className="btn"
                style={{ width: 34, padding: 0, justifyContent: "center" }}
                onClick={() => void window.devdock.openExternal(primaryRepo.repositoryUrl)}
                title="Open Repository on GitHub"
              >
                <ExternalLink size={14} />
              </button>
            )}
            {(() => {
              const landingUrl = resolveProjectLandingPageUrl(project);
              return (
                <button
                  className="btn"
                  onClick={() => {
                    if (landingUrl) {
                      void window.devdock.openExternal(landingUrl);
                    } else {
                      setSelectedTab("Settings");
                      setIsEditingSettings(true);
                    }
                  }}
                  title={landingUrl ? `Open Landing Page (${landingUrl})` : "Set Landing Page URL in Project Settings"}
                >
                  <Globe size={14} />
                  <span>Landing Page</span>
                </button>
              );
            })()}
            <button className="btn btn-primary" onClick={onLaunch}>
              <Play size={13} fill="#fff" />
              <span>Open Project</span>
            </button>
          </div>
        </div>
      </div>

      {/* Tab Bar */}
      <div
        className="row-between"
        style={{
          padding: "8px 24px",
          borderTop: "1px solid var(--border-color)",
          borderBottom: "1px solid var(--border-color)",
          background: "var(--bg-card)"
        }}
      >
        <div style={{ display: "flex", gap: 6, overflowX: "auto" }}>
          {COMMAND_CENTER_TABS.map((tab) => {
            const Icon = tab.icon;
            const active = selectedTab === tab.id;
            const badge = tabBadge(tab.id);
            return (
              <button
                key={tab.id}
                onClick={() => setSelectedTab(tab.id)}
                style={{
                  display: "inline-flex",
                  alignItems: "center",
                  gap: 6,
                  padding: "0 12px",
                  height: 30,
                  borderRadius: 8,
                  border: active ? "1px solid rgba(10,132,255,0.35)" : "1px solid transparent",
                  background: active ? "rgba(10,132,255,0.16)" : "transparent",
                  color: active ? "var(--text-primary)" : "var(--text-secondary)",
                  fontSize: 12.5,
                  fontWeight: active ? 600 : 500,
                  cursor: "pointer",
                  whiteSpace: "nowrap"
                }}
              >
                <Icon size={12} />
                <span>{tab.label}</span>
                {badge !== null && (
                  <span
                    style={{
                      fontSize: 10.5,
                      fontWeight: 700,
                      padding: "1px 6px",
                      borderRadius: 999,
                      background: active ? "rgba(10,132,255,0.22)" : "var(--bg-hover)"
                    }}
                  >
                    {badge}
                  </span>
                )}
              </button>
            );
          })}
        </div>
      </div>

      {/* Tab Content */}
      <div style={{ padding: 24, display: "flex", flexDirection: "column", gap: 18 }}>
        {selectedTab === "Overview" && (
          <>
            {project.description && (
              <div className="card">
                <div style={{ fontSize: 12, fontWeight: 600, color: "var(--text-secondary)", marginBottom: 6 }}>
                  About
                </div>
                <div style={{ fontSize: 13.5 }}>{project.description}</div>
              </div>
            )}

            <div style={{ display: "grid", gridTemplateColumns: "1fr 1fr", gap: 14 }}>
              {/* Local Git Card */}
              <div className="card">
                <div className="row-between" style={{ marginBottom: 10 }}>
                  <div style={{ display: "flex", alignItems: "center", gap: 8 }}>
                    <GitBranch size={14} color="var(--accent)" />
                    <strong>Local Git</strong>
                  </div>
                  {project.directory && (
                    <button
                      className="btn btn-compact"
                      onClick={() => void window.devdock.inspectGit(project.directory).then(setGit)}
                    >
                      <RefreshCw size={11} />
                    </button>
                  )}
                </div>
                {!project.directory ? (
                  <div style={{ fontSize: 12.5, color: "var(--text-secondary)" }}>No local folder configured.</div>
                ) : !git?.isGitRepo ? (
                  <div style={{ fontSize: 12.5, color: "var(--text-secondary)" }}>Not a Git repository.</div>
                ) : (
                  <div style={{ display: "flex", flexDirection: "column", gap: 6, fontSize: 12.5 }}>
                    <div className="row-between">
                      <span style={{ color: "var(--text-secondary)" }}>Branch</span>
                      <span style={{ fontFamily: "monospace" }}>{git.branch || "HEAD"}</span>
                    </div>
                    <div className="row-between">
                      <span style={{ color: "var(--text-secondary)" }}>Uncommitted Changes</span>
                      <span>{git.dirtyCount}</span>
                    </div>
                    {git.remoteUrl && (
                      <div className="row-between">
                        <span style={{ color: "var(--text-secondary)" }}>Origin</span>
                        <span style={{ fontFamily: "monospace", fontSize: 11.5 }}>{git.remoteUrl}</span>
                      </div>
                    )}
                  </div>
                )}
              </div>

              {/* Primary Repository Card */}
              <div className="card">
                <div className="row-between" style={{ marginBottom: 10 }}>
                  <div style={{ display: "flex", alignItems: "center", gap: 8 }}>
                    <Code2 size={14} color="#6366f1" />
                    <strong>GitHub Repository</strong>
                  </div>
                  <div style={{ display: "flex", gap: 6 }}>
                    {primaryRepo && (
                      <button
                        className="btn btn-compact"
                        onClick={() =>
                          void updateCurrentProject((p) => ({
                            ...p,
                            repositories: p.repositories.filter((r) => r.id !== primaryRepo.id)
                          }))
                        }
                      >
                        Disconnect
                      </button>
                    )}
                    <button
                      style={{ border: "none", background: "transparent", color: "var(--accent)", fontSize: 12, fontWeight: 600, cursor: "pointer" }}
                      onClick={() => setShowConnectRepo(true)}
                    >
                      {primaryRepo ? "Add Repo" : "Connect"}
                    </button>
                  </div>
                </div>
                {primaryRepo ? (
                  <div style={{ display: "flex", flexDirection: "column", gap: 8 }}>
                    <div className="row-between">
                      <div style={{ fontSize: 13.5, fontWeight: 600 }}>{primaryRepo.fullName}</div>
                      <button
                        className="btn btn-compact"
                        onClick={() => void window.devdock.openExternal(primaryRepo.repositoryUrl)}
                      >
                        <ExternalLink size={12} />
                      </button>
                    </div>
                    <div style={{ fontSize: 12, color: "var(--text-secondary)" }}>
                      {workflowRuns.length > 0
                        ? `Latest CI: ${workflowRuns[0].name} (${workflowRuns[0].conclusion || workflowRuns[0].status})`
                        : "Connected for GitHub Actions & Releases"}
                    </div>
                  </div>
                ) : (
                  <div style={{ fontSize: 12.5, color: "var(--text-secondary)" }}>
                    No GitHub repository connected yet.
                  </div>
                )}
              </div>

              {/* Deployments Card */}
              <div className="card">
                <div className="row-between" style={{ marginBottom: 10 }}>
                  <div style={{ display: "flex", alignItems: "center", gap: 8 }}>
                    <Cloud size={14} color="#3b82f6" />
                    <strong>Deployments</strong>
                  </div>
                  <button
                    style={{ border: "none", background: "transparent", color: "var(--accent)", fontSize: 12, fontWeight: 600, cursor: "pointer" }}
                    onClick={() => setSelectedTab("Deployments")}
                  >
                    Manage
                  </button>
                </div>
                {project.deployments.length === 0 ? (
                  <div style={{ fontSize: 12.5, color: "var(--text-secondary)" }}>
                    No deployment environments configured yet.
                  </div>
                ) : (
                  project.deployments.slice(0, 4).map((dep) => (
                    <div key={dep.id} className="row-between" style={{ padding: "4px 0" }}>
                      <div>
                        <div style={{ fontSize: 13, fontWeight: 500 }}>{dep.name}</div>
                        <div style={{ fontSize: 11, color: "var(--text-secondary)" }}>
                          {dep.environmentType} • {dep.provider}
                        </div>
                      </div>
                      <button
                        className="btn btn-compact"
                        onClick={() => void window.devdock.openExternal(dep.url)}
                      >
                        <ExternalLink size={12} />
                      </button>
                    </div>
                  ))
                )}
              </div>

              {/* Pinned Resources Card */}
              <div className="card">
                <div className="row-between" style={{ marginBottom: 10 }}>
                  <div style={{ display: "flex", alignItems: "center", gap: 8 }}>
                    <Pin size={14} color="#f97316" />
                    <strong>Pinned Resources</strong>
                  </div>
                  <button
                    style={{ border: "none", background: "transparent", color: "var(--accent)", fontSize: 12, fontWeight: 600, cursor: "pointer" }}
                    onClick={() => setSelectedTab("Links & Resources")}
                  >
                    All Links
                  </button>
                </div>
                {project.links.length === 0 ? (
                  <div style={{ fontSize: 12.5, color: "var(--text-secondary)" }}>No project links saved yet.</div>
                ) : (
                  (project.links.filter((l) => l.isPinned).length
                    ? project.links.filter((l) => l.isPinned)
                    : project.links.slice(0, 4)
                  ).map((link) => (
                    <div key={link.id} className="row-between" style={{ padding: "4px 0" }}>
                      <div>
                        <div style={{ fontSize: 13, fontWeight: 500 }}>{link.title}</div>
                        <div style={{ fontSize: 11, color: "var(--text-secondary)" }}>{link.type}</div>
                      </div>
                      <button
                        className="btn btn-compact"
                        onClick={() => void window.devdock.openExternal(link.url)}
                      >
                        <ExternalLink size={12} />
                      </button>
                    </div>
                  ))
                )}
              </div>
            </div>
          </>
        )}

        {selectedTab === "Notes" && (
          <ProjectNotesTab
            projectId={project.id}
            notes={projectNotesList}
            onChangeNotes={async (nextNotes) => {
              await updateCurrentProject((p) => ({
                ...p,
                projectNotes: nextNotes,
                notes: nextNotes[0]?.content ?? ""
              }));
            }}
            notify={notify}
          />
        )}

        {selectedTab === "Deployments" && (
          <div style={{ display: "flex", flexDirection: "column", gap: 14 }}>
            <div className="row-between" style={{ flexWrap: "wrap", gap: 8 }}>
              <div style={{ display: "flex", gap: 8, flexWrap: "wrap" }}>
                {["All", "Production", "Staging", "Preview", "Distribution", "CI/CD", "Play Store", "App Store"].map((env) => (
                  <button
                    key={env}
                    className={`filter-chip ${deployFilter === env ? "selected" : ""}`}
                    onClick={() => setDeployFilter(env)}
                  >
                    {env}
                  </button>
                ))}
              </div>
              <button className="btn btn-primary" onClick={() => setEditingDeployment("new")}>
                <Plus size={13} /> Add Deployment / URL
              </button>
            </div>

            {/* Smart Project-Aware Suggestions */}
            {suggestedDeployments.length > 0 && (
              <div className="card">
                <div style={{ display: "flex", alignItems: "center", gap: 8, marginBottom: 10 }}>
                  <Sparkles size={14} color="#a855f7" />
                  <strong style={{ fontSize: 13.5, color: "#a855f7" }}>Suggested Deployments & Store Links</strong>
                </div>
                <div style={{ display: "flex", gap: 10, flexWrap: "wrap" }}>
                  {suggestedDeployments.map((sug) => (
                    <button
                      key={`${sug.name}-${sug.url}`}
                      className="btn"
                      style={{
                        height: "auto",
                        padding: "8px 12px",
                        alignItems: "center",
                        textAlign: "left"
                      }}
                      onClick={() => {
                        if (sug.needsUserURL) {
                          setEditingDeployment({ prefill: sug });
                        } else {
                          const dep: DeploymentEnvironment = {
                            id: `dep-${Date.now()}`,
                            name: sug.name,
                            environmentType: sug.environmentType,
                            provider: sug.provider,
                            url: sug.url,
                            status: "Healthy"
                          };
                          void updateCurrentProject((p) => ({
                            ...p,
                            deployments: [...p.deployments, dep]
                          }));
                          notify(`Added ${sug.name}.`);
                        }
                      }}
                    >
                      <Plus size={13} color="var(--accent)" />
                      <div>
                        <div style={{ fontWeight: 600, fontSize: 12.5 }}>{sug.name}</div>
                        <div style={{ fontSize: 11, color: "var(--text-secondary)" }}>{sug.reason}</div>
                      </div>
                    </button>
                  ))}
                </div>
              </div>
            )}

            {/* GitHub Actions Card */}
            <div className="card">
              <div className="row-between" style={{ marginBottom: 10 }}>
                <div style={{ display: "flex", alignItems: "center", gap: 8 }}>
                  <Activity size={14} color="#3b82f6" />
                  <strong>GitHub Actions</strong>
                  {primaryRepo && (
                    <span style={{ fontSize: 11.5, color: "var(--text-secondary)" }}>
                      ({primaryRepo.fullName})
                    </span>
                  )}
                </div>
                <div style={{ display: "flex", gap: 6 }}>
                  {primaryRepo ? (
                    <>
                      <button
                        className="btn btn-compact"
                        disabled={isSyncing}
                        onClick={() => void syncPrimaryRepo()}
                      >
                        <RefreshCw size={11} />
                        <span>{isSyncing ? "Refreshing…" : "Refresh"}</span>
                      </button>
                      <button
                        className="btn btn-compact"
                        onClick={() => void window.devdock.openExternal(`${primaryRepo.repositoryUrl}/actions`)}
                      >
                        <ExternalLink size={11} />
                        <span>Open Actions</span>
                      </button>
                    </>
                  ) : (
                    <button className="btn btn-compact" onClick={() => setShowConnectRepo(true)}>
                      Connect GitHub Repo
                    </button>
                  )}
                </div>
              </div>
              {syncError && <div style={{ color: "#f97316", fontSize: 12, marginBottom: 8 }}>{syncError}</div>}
              {!primaryRepo ? (
                <div style={{ fontSize: 12.5, color: "var(--text-secondary)" }}>
                  Connect a GitHub repository to view live workflow runs here.
                </div>
              ) : workflowRuns.length === 0 ? (
                <div style={{ fontSize: 12.5, color: "var(--text-secondary)" }}>
                  No recent workflow runs found.
                </div>
              ) : (
                <div style={{ display: "flex", flexDirection: "column", gap: 8 }}>
                  {workflowRuns.slice(0, 6).map((run) => {
                    const ok = run.conclusion === "success";
                    const fail = run.conclusion === "failure" || run.conclusion === "cancelled";
                    const color = ok ? "#10b981" : fail ? "#ef4444" : "#f59e0b";
                    return (
                      <div
                        key={run.id}
                        className="row-between"
                        style={{
                          padding: "8px 10px",
                          borderRadius: 8,
                          background: "var(--bg-hover)",
                          cursor: "pointer"
                        }}
                        onClick={() => void window.devdock.openExternal(run.html_url)}
                      >
                        <div>
                          <div style={{ fontSize: 13, fontWeight: 600 }}>
                            {run.display_title || run.name}
                          </div>
                          <div style={{ fontSize: 11.5, color: "var(--text-secondary)" }}>
                            {run.name} {run.head_branch ? `• ${run.head_branch}` : ""} • {relativeTime(run.updated_at)}
                          </div>
                        </div>
                        <span className="status-pill" style={{ background: `${color}20`, color }}>
                          {run.conclusion || run.status}
                        </span>
                      </div>
                    );
                  })}
                </div>
              )}
            </div>

            {project.deployments.length === 0 ? (
              <div className="card" style={{ textAlign: "center", padding: 30, color: "var(--text-secondary)" }}>
                No deployment environments or store links added yet. Use a suggestion above or click Add Deployment / URL.
              </div>
            ) : (
              project.deployments
                .filter((d) => deployFilter === "All" || d.environmentType === deployFilter)
                .map((dep) => (
                  <div key={dep.id} className="card">
                    <div className="row-between">
                      <div>
                        <div style={{ fontWeight: 600, fontSize: 14.5 }}>{dep.name}</div>
                        <div style={{ fontSize: 12, color: "var(--text-secondary)" }}>
                          {dep.environmentType} • {dep.provider} • {dep.url}
                        </div>
                      </div>
                      <div style={{ display: "flex", gap: 6 }}>
                        <button
                          className="btn btn-compact"
                          onClick={() => void window.devdock.openExternal(dep.url)}
                        >
                          Open
                        </button>
                        <button className="btn btn-compact" onClick={() => setEditingDeployment(dep)}>
                          Edit
                        </button>
                        <button
                          className="btn btn-compact"
                          onClick={() =>
                            void updateCurrentProject((p) => ({
                              ...p,
                              deployments: p.deployments.filter((x) => x.id !== dep.id)
                            }))
                          }
                        >
                          <Trash2 size={13} />
                        </button>
                      </div>
                    </div>
                  </div>
                ))
            )}
          </div>
        )}

        {selectedTab === "Links & Resources" && (
          <div style={{ display: "flex", flexDirection: "column", gap: 14 }}>
            <div className="card" style={{ padding: 14 }}>
              <div style={{ display: "grid", gridTemplateColumns: "1fr 1.5fr auto auto", gap: 8 }}>
                <input
                  className="input"
                  placeholder="Title (e.g. Figma, Docs)"
                  value={quickLinkTitle}
                  onChange={(e) => setQuickLinkTitle(e.target.value)}
                />
                <input
                  className="input"
                  placeholder="https://..."
                  value={quickLinkURL}
                  onChange={(e) => setQuickLinkURL(e.target.value)}
                />
                <button
                  className="btn btn-primary"
                  disabled={!quickLinkURL.trim()}
                  onClick={() => {
                    const url = quickLinkURL.trim();
                    const title = quickLinkTitle.trim() || url;
                    const newLink: ProjectLink = {
                      id: `link-${Date.now()}`,
                      title,
                      url,
                      type: "Other",
                      isPinned: true
                    };
                    void updateCurrentProject((p) => ({ ...p, links: [...p.links, newLink] }));
                    setQuickLinkTitle("");
                    setQuickLinkURL("");
                  }}
                >
                  Quick Add
                </button>
                <button className="btn" onClick={() => setEditingLink("new")}>
                  More Options…
                </button>
              </div>
            </div>

            {project.links.map((link) => (
              <div key={link.id} className="card" style={{ padding: 14 }}>
                <div className="row-between">
                  <div>
                    <div style={{ fontWeight: 600, fontSize: 13.5 }}>{link.title}</div>
                    <div style={{ fontSize: 12, color: "var(--text-secondary)" }}>
                      {link.type} • {link.url}
                    </div>
                  </div>
                  <div style={{ display: "flex", gap: 6 }}>
                    <button
                      className="btn btn-compact"
                      onClick={() =>
                        void updateCurrentProject((p) => ({
                          ...p,
                          links: p.links.map((l) => (l.id === link.id ? { ...l, isPinned: !l.isPinned } : l))
                        }))
                      }
                      title="Toggle Pin"
                    >
                      <Pin size={12} color={link.isPinned ? "#f97316" : "currentColor"} />
                    </button>
                    <button
                      className="btn btn-compact"
                      onClick={() => void window.devdock.openExternal(link.url)}
                    >
                      Open
                    </button>
                    <button className="btn btn-compact" onClick={() => setEditingLink(link)}>
                      Edit
                    </button>
                    <button
                      className="btn btn-compact"
                      onClick={() =>
                        void updateCurrentProject((p) => ({
                          ...p,
                          links: p.links.filter((l) => l.id !== link.id)
                        }))
                      }
                    >
                      <Trash2 size={12} />
                    </button>
                  </div>
                </div>
              </div>
            ))}
          </div>
        )}

        {selectedTab === "Settings" && (
          <div style={{ display: "flex", flexDirection: "column", gap: 18 }}>
            <div className="card">
              <div className="row-between" style={{ marginBottom: 14 }}>
                <div style={{ display: "flex", alignItems: "center", gap: 8 }}>
                  <Settings size={14} color="var(--accent)" />
                  <span style={{ fontSize: 16, fontWeight: 600 }}>Project Details</span>
                </div>
                {isEditingSettings ? (
                  <button
                    className="btn btn-compact"
                    onClick={() => {
                      setDraftName(project.name);
                      setDraftDescription(project.description);
                      setDraftIcon(project.icon);
                      setDraftWorkspaceId(project.workspaceId);
                      setDraftCategoryId(project.categoryId);
                      setDraftStatusId(project.statusId);
                      setDraftDirectory(project.directory);
                      setDraftIdeId(project.ideId || "");
                      setDraftGitHubAccountId(project.gitHubAccountId || "");
                      setDraftTagsText(project.tags.join(", "));
                      setIsEditingSettings(false);
                    }}
                  >
                    Cancel
                  </button>
                ) : (
                  <button className="btn btn-compact" onClick={() => setIsEditingSettings(true)}>
                    <Pencil size={12} /> Edit
                  </button>
                )}
              </div>

              {isEditingSettings ? (
                <div style={{ display: "flex", flexDirection: "column", gap: 11 }}>
                  <FormRow label="Name">
                    <input className="input" value={draftName} onChange={(e) => setDraftName(e.target.value)} />
                  </FormRow>
                  <FormRow label="Description">
                    <input
                      className="input"
                      value={draftDescription}
                      onChange={(e) => setDraftDescription(e.target.value)}
                    />
                  </FormRow>
                  <FormRow label="Icon">
                    <select className="input" value={draftIcon} onChange={(e) => setDraftIcon(e.target.value)}>
                      {PROJECT_ICON_OPTIONS.map((o) => (
                        <option key={o.symbol} value={o.symbol}>
                          {o.label}
                        </option>
                      ))}
                    </select>
                  </FormRow>
                  <FormRow label="Profile">
                    <select
                      className="input"
                      value={draftWorkspaceId}
                      onChange={(e) => setDraftWorkspaceId(e.target.value)}
                    >
                      {data.workspaces
                        .filter((w) => !w.isArchived)
                        .map((w) => (
                          <option key={w.id} value={w.id}>
                            {w.name}
                          </option>
                        ))}
                    </select>
                  </FormRow>
                  <FormRow label="Status">
                    <select className="input" value={draftStatusId} onChange={(e) => setDraftStatusId(e.target.value)}>
                      {data.statuses.map((s) => (
                        <option key={s.id} value={s.id}>
                          {s.name}
                        </option>
                      ))}
                    </select>
                  </FormRow>
                  <FormRow label="Category">
                    <select
                      className="input"
                      value={draftCategoryId}
                      onChange={(e) => setDraftCategoryId(e.target.value)}
                    >
                      {data.categories.map((c) => (
                        <option key={c.id} value={c.id}>
                          {c.name}
                        </option>
                      ))}
                    </select>
                  </FormRow>
                  <FormRow label="Local Directory">
                    <div style={{ display: "flex", gap: 8 }}>
                      <input
                        className="input"
                        value={draftDirectory}
                        onChange={(e) => setDraftDirectory(e.target.value)}
                      />
                      <button
                        className="btn"
                        onClick={async () => {
                          const picked = await window.devdock.pickDirectory();
                          if (picked) setDraftDirectory(picked);
                        }}
                      >
                        Browse…
                      </button>
                    </div>
                  </FormRow>
                  <FormRow label="Preferred IDE">
                    <select className="input" value={draftIdeId} onChange={(e) => setDraftIdeId(e.target.value)}>
                      <option value="">None</option>
                      {data.ides
                        .filter((i) => i.isAvailable || !i.isBuiltIn || i.id === draftIdeId)
                        .map((i) => (
                          <option key={i.id} value={i.id}>
                            {i.name}
                          </option>
                        ))}
                    </select>
                  </FormRow>
                  <FormRow label="GitHub Account">
                    <select
                      className="input"
                      value={draftGitHubAccountId}
                      onChange={(e) => setDraftGitHubAccountId(e.target.value)}
                    >
                      <option value="">Inherit from Profile</option>
                      {data.accounts.map((acc) => (
                        <option key={acc.id} value={acc.id}>
                          @{acc.accountName}
                        </option>
                      ))}
                    </select>
                  </FormRow>
                  <FormRow label="Tags">
                    <input
                      className="input"
                      placeholder="Comma-separated tags"
                      value={draftTagsText}
                      onChange={(e) => setDraftTagsText(e.target.value)}
                    />
                  </FormRow>
                  <FormRow label="Landing Page URL">
                    <input
                      className="input"
                      placeholder="https://yourproject.com"
                      value={draftLandingPageUrl}
                      onChange={(e) => setDraftLandingPageUrl(e.target.value)}
                    />
                  </FormRow>
                  <div className="divider" />
                  <div className="row-between" style={{ justifyContent: "flex-end" }}>
                    <button
                      className="btn btn-primary"
                      onClick={async () => {
                        const tags = draftTagsText
                          .split(",")
                          .map((t) => t.trim())
                          .filter(Boolean);
                        await updateCurrentProject((p) => ({
                          ...p,
                          name: draftName.trim() || p.name,
                          description: draftDescription.trim(),
                          icon: draftIcon,
                          workspaceId: draftWorkspaceId,
                          categoryId: draftCategoryId,
                          statusId: draftStatusId,
                          directory: draftDirectory.trim(),
                          ideId: draftIdeId || undefined,
                          gitHubAccountId: draftGitHubAccountId || undefined,
                          tags,
                          landingPageUrl: draftLandingPageUrl.trim() || undefined
                        }));
                        setIsEditingSettings(false);
                        notify("Project settings saved.");
                      }}
                    >
                      Save Changes
                    </button>
                  </div>
                </div>
              ) : (
                <div style={{ display: "flex", flexDirection: "column", gap: 10 }}>
                  <FormRow label="Name">
                    <strong>{project.name}</strong>
                  </FormRow>
                  <div className="divider" style={{ margin: "4px 0" }} />
                  <FormRow label="Description">
                    <span style={{ color: project.description ? "var(--text-primary)" : "var(--text-secondary)" }}>
                      {project.description || "No description added yet."}
                    </span>
                  </FormRow>
                  <div className="divider" style={{ margin: "4px 0" }} />
                  <FormRow label="Profile">
                    <span style={{ color: workspace?.colorHex, fontWeight: 500 }}>
                      {workspace?.name || "Unknown"}
                    </span>
                  </FormRow>
                  <div className="divider" style={{ margin: "4px 0" }} />
                  <FormRow label="Status">
                    <span className="status-pill" style={{ background: `${statusColor}20`, color: statusColor }}>
                      {status?.name || "Active"}
                    </span>
                  </FormRow>
                  <div className="divider" style={{ margin: "4px 0" }} />
                  <FormRow label="Category">
                    <span>{category?.name || "None"}</span>
                  </FormRow>
                  <div className="divider" style={{ margin: "4px 0" }} />
                  <FormRow label="Local Directory">
                    <div style={{ display: "flex", alignItems: "center", gap: 8 }}>
                      <span style={{ fontFamily: "monospace", fontSize: 12.5 }}>
                        {project.directory || "Not configured"}
                      </span>
                      {project.directory && (
                        <button
                          className="btn btn-compact"
                          title="Copy Path"
                          onClick={() => {
                            void navigator.clipboard.writeText(project.directory);
                            notify("Copied directory path.");
                          }}
                        >
                          <Copy size={11} />
                        </button>
                      )}
                    </div>
                  </FormRow>
                  <div className="divider" style={{ margin: "4px 0" }} />
                  <FormRow label="Activity & Usage">
                    <span style={{ fontSize: 12.5, color: "var(--text-secondary)" }}>
                      Opened {project.openCount ?? 0} {(project.openCount ?? 0) === 1 ? "time" : "times"} • Last Opened:{" "}
                      {relativeTime(project.lastOpenedAt)} • Updated {relativeTime(project.updatedAt)}
                    </span>
                  </FormRow>
                  <div className="divider" style={{ margin: "4px 0" }} />
                  <FormRow label="Preferred IDE">
                    <span>{ide?.name || "None"}</span>
                  </FormRow>
                  <div className="divider" style={{ margin: "4px 0" }} />
                  <FormRow label="GitHub Account">
                    <span>{effectiveAccount ? `@${effectiveAccount.accountName}` : "None"}</span>
                  </FormRow>
                  <div className="divider" style={{ margin: "4px 0" }} />
                  <FormRow label="Tags">
                    {project.tags.length === 0 ? (
                      <span style={{ color: "var(--text-secondary)" }}>No tags</span>
                    ) : (
                      <div style={{ display: "flex", gap: 6, flexWrap: "wrap" }}>
                        {project.tags.map((tag) => (
                          <span
                            key={tag}
                            style={{
                              fontSize: 11.5,
                              padding: "2px 8px",
                              borderRadius: 999,
                              background: "var(--bg-hover)"
                            }}
                          >
                            #{tag}
                          </span>
                        ))}
                      </div>
                    )}
                  </FormRow>
                  <div className="divider" style={{ margin: "4px 0" }} />
                  <FormRow label="Landing Page URL">
                    {(() => {
                      const landingUrl = resolveProjectLandingPageUrl(project);
                      return landingUrl ? (
                        <div style={{ display: "flex", alignItems: "center", gap: 8 }}>
                          <span style={{ fontSize: 12.5, color: "#0ea5e9" }}>{landingUrl}</span>
                          <button
                            className="btn btn-compact"
                            onClick={() => void window.devdock.openExternal(landingUrl)}
                          >
                            <Globe size={11} />
                            <span>Open</span>
                          </button>
                        </div>
                      ) : (
                        <span style={{ color: "var(--text-secondary)" }}>Not configured</span>
                      );
                    })()}
                  </FormRow>
                </div>
              )}
            </div>

            {/* Danger Zone */}
            <div className="card">
              <div className="row-between">
                <div>
                  <div style={{ fontSize: 15, fontWeight: 600, color: "#ef4444" }}>Danger Zone</div>
                  <div style={{ fontSize: 12, color: "var(--text-secondary)", marginTop: 3 }}>
                    Deleting a project removes its DevDock metadata only. Local files and GitHub repositories are never deleted.
                  </div>
                </div>
                <button className="btn" style={{ color: "#ef4444" }} onClick={() => setShowDeleteConfirm(true)}>
                  Delete Project
                </button>
              </div>
            </div>
          </div>
        )}
      </div>

      {showConnectRepo && (
        <ConnectRepoModal
          defaultFullName={git?.remoteUrl || ""}
          onClose={() => setShowConnectRepo(false)}
          onConnect={async (repo) => {
            await updateCurrentProject((p) => ({
              ...p,
              repositories: [...p.repositories, repo]
            }));
            setShowConnectRepo(false);
          }}
        />
      )}

      {editingDeployment && (
        <DeploymentEditorModal
          existing={editingDeployment === "new" || "prefill" in editingDeployment ? null : editingDeployment}
          prefill={"prefill" in (typeof editingDeployment === "object" ? editingDeployment : {}) ? (editingDeployment as { prefill: SuggestedDeploymentItem }).prefill : null}
          onClose={() => setEditingDeployment(null)}
          onSave={async (dep) => {
            const exists = project.deployments.some((d) => d.id === dep.id);
            const next = exists
              ? project.deployments.map((d) => (d.id === dep.id ? dep : d))
              : [...project.deployments, dep];
            await updateCurrentProject((p) => ({ ...p, deployments: next }));
            setEditingDeployment(null);
          }}
        />
      )}

      {editingLink && (
        <ProjectLinkEditorModal
          existing={editingLink === "new" ? null : editingLink}
          onClose={() => setEditingLink(null)}
          onSave={async (link) => {
            const exists = project.links.some((l) => l.id === link.id);
            const next = exists
              ? project.links.map((l) => (l.id === link.id ? link : l))
              : [...project.links, link];
            await updateCurrentProject((p) => ({ ...p, links: next }));
            setEditingLink(null);
          }}
        />
      )}

      {showDeleteConfirm && (
        <ConfirmModal
          title={`Delete ${project.name}?`}
          message="This only removes the project record from DevDock. Your local folder and GitHub repositories will not be touched."
          confirmLabel="Delete Project Metadata"
          onCancel={() => setShowDeleteConfirm(false)}
          onConfirm={async () => {
            await onPersist({
              ...data,
              projects: data.projects.filter((p) => p.id !== project.id)
            });
            setShowDeleteConfirm(false);
            onDeleted();
          }}
        />
      )}
    </div>
  );
}

function FormRow({ label, children }: { label: string; children: React.ReactNode }) {
  return (
    <div style={{ display: "grid", gridTemplateColumns: "140px 1fr", gap: 12, alignItems: "center", fontSize: 13 }}>
      <span style={{ color: "var(--text-secondary)", fontWeight: 500 }}>{label}</span>
      <div>{children}</div>
    </div>
  );
}

function ConnectRepoModal({
  defaultFullName,
  onClose,
  onConnect
}: {
  defaultFullName: string;
  onClose: () => void;
  onConnect: (repo: ProjectRepository) => Promise<void>;
}) {
  const initialClean = defaultFullName
    .replace(/^git@github\.com:/, "")
    .replace(/^https?:\/\/github\.com\//, "")
    .replace(/\.git$/, "");
  const [fullName, setFullName] = useState(initialClean);

  return (
    <div className="modal-backdrop" onClick={onClose}>
      <div className="modal-panel" style={{ width: 460 }} onClick={(e) => e.stopPropagation()}>
        <h3 style={{ margin: "0 0 12px" }}>Connect GitHub Repository</h3>
        <input
          className="input"
          placeholder="owner/repository (e.g. sahsisunny/devdock)"
          value={fullName}
          onChange={(e) => setFullName(e.target.value)}
        />
        <div className="row-between" style={{ marginTop: 18, justifyContent: "flex-end" }}>
          <button className="btn" onClick={onClose}>
            Cancel
          </button>
          <button
            className="btn btn-primary"
            disabled={!fullName.includes("/")}
            onClick={() => {
              const clean = fullName.replace(/^https?:\/\/github\.com\//, "").replace(/\.git$/, "").trim();
              void onConnect({
                id: `repo-${Date.now()}`,
                fullName: clean,
                repositoryUrl: `https://github.com/${clean}`,
                isPrimary: true
              });
            }}
          >
            Connect
          </button>
        </div>
      </div>
    </div>
  );
}

function DeploymentEditorModal({
  existing,
  prefill,
  onClose,
  onSave
}: {
  existing: DeploymentEnvironment | null;
  prefill?: SuggestedDeploymentItem | null;
  onClose: () => void;
  onSave: (dep: DeploymentEnvironment) => Promise<void>;
}) {
  const [name, setName] = useState(existing?.name || prefill?.name || "");
  const [environmentType, setEnvironmentType] = useState(
    existing?.environmentType || prefill?.environmentType || "Production"
  );
  const [provider, setProvider] = useState(existing?.provider || prefill?.provider || "Vercel");
  const [url, setUrl] = useState(existing?.url || prefill?.url || "");

  return (
    <div className="modal-backdrop" onClick={onClose}>
      <div className="modal-panel" style={{ width: 480 }} onClick={(e) => e.stopPropagation()}>
        <h3 style={{ margin: "0 0 14px" }}>{existing ? "Edit Deployment" : "New Deployment / Store Link"}</h3>
        <div style={{ display: "flex", flexDirection: "column", gap: 10 }}>
          <input className="input" placeholder="Name (e.g. Production Web, Play Store)" value={name} onChange={(e) => setName(e.target.value)} />
          <div style={{ display: "grid", gridTemplateColumns: "1fr 1fr", gap: 8 }}>
            <select className="input" value={environmentType} onChange={(e) => setEnvironmentType(e.target.value)}>
              <option value="Production">Production</option>
              <option value="Staging">Staging</option>
              <option value="Preview">Preview</option>
              <option value="Development">Development</option>
              <option value="Distribution">Distribution</option>
              <option value="CI/CD">CI/CD</option>
              <option value="Play Store">Play Store</option>
              <option value="App Store">App Store</option>
            </select>
            <input className="input" placeholder="Provider (Vercel, Play Store, App Store...)" value={provider} onChange={(e) => setProvider(e.target.value)} />
          </div>
          <input className="input" placeholder="https://..." value={url} onChange={(e) => setUrl(e.target.value)} />
        </div>
        <div className="row-between" style={{ marginTop: 18, justifyContent: "flex-end" }}>
          <button className="btn" onClick={onClose}>
            Cancel
          </button>
          <button
            className="btn btn-primary"
            disabled={!name.trim() || !url.trim()}
            onClick={() =>
              void onSave({
                id: existing?.id || `dep-${Date.now()}`,
                name: name.trim(),
                environmentType,
                provider: provider.trim() || "Custom",
                url: url.trim(),
                status: existing?.status || "Healthy"
              })
            }
          >
            Save
          </button>
        </div>
      </div>
    </div>
  );
}

function ProjectLinkEditorModal({
  existing,
  onClose,
  onSave
}: {
  existing: ProjectLink | null;
  onClose: () => void;
  onSave: (link: ProjectLink) => Promise<void>;
}) {
  const [title, setTitle] = useState(existing?.title || "");
  const [url, setUrl] = useState(existing?.url || "");
  const [type, setType] = useState<ProjectLink["type"]>(existing?.type || "Docs");
  const [isPinned, setIsPinned] = useState(existing?.isPinned ?? true);

  return (
    <div className="modal-backdrop" onClick={onClose}>
      <div className="modal-panel" style={{ width: 460 }} onClick={(e) => e.stopPropagation()}>
        <h3 style={{ margin: "0 0 14px" }}>{existing ? "Edit Link" : "New Project Link"}</h3>
        <div style={{ display: "flex", flexDirection: "column", gap: 10 }}>
          <input className="input" placeholder="Title" value={title} onChange={(e) => setTitle(e.target.value)} />
          <input className="input" placeholder="https://..." value={url} onChange={(e) => setUrl(e.target.value)} />
          <select className="input" value={type} onChange={(e) => setType(e.target.value as ProjectLink["type"])}>
            <option value="Docs">Docs</option>
            <option value="Design">Design</option>
            <option value="Dashboard">Dashboard</option>
            <option value="Repository">Repository</option>
            <option value="Other">Other</option>
          </select>
          <label style={{ display: "flex", alignItems: "center", gap: 8, fontSize: 13 }}>
            <input type="checkbox" checked={isPinned} onChange={(e) => setIsPinned(e.target.checked)} />
            <span>Pin to Overview</span>
          </label>
        </div>
        <div className="row-between" style={{ marginTop: 18, justifyContent: "flex-end" }}>
          <button className="btn" onClick={onClose}>
            Cancel
          </button>
          <button
            className="btn btn-primary"
            disabled={!title.trim() || !url.trim()}
            onClick={() =>
              void onSave({
                id: existing?.id || `link-${Date.now()}`,
                title: title.trim(),
                url: url.trim(),
                type,
                isPinned
              })
            }
          >
            Save
          </button>
        </div>
      </div>
    </div>
  );
}

function ProjectEditorModal({
  existing,
  workspaces,
  categories,
  statuses,
  ides,
  accounts,
  defaultWorkspaceId,
  onClose,
  onSave
}: {
  existing: Project | null;
  workspaces: Workspace[];
  categories: ProjectCategory[];
  statuses: DevDockData["statuses"];
  ides: DevDockData["ides"];
  accounts: ConnectedAccount[];
  defaultWorkspaceId: string;
  onClose: () => void;
  onSave: (p: Project) => Promise<void>;
}) {
  const [step, setStep] = useState<1 | 2>(existing ? 2 : 1);
  const [name, setName] = useState(existing?.name || "");
  const [directory, setDirectory] = useState(existing?.directory || "");
  const [description, setDescription] = useState(existing?.description || "");
  const [ideaPrompt, setIdeaPrompt] = useState("");
  const [icon, setIcon] = useState(existing?.icon || "cube.box.fill");
  const [workspaceId, setWorkspaceId] = useState(existing?.workspaceId || defaultWorkspaceId);
  const [categoryId, setCategoryId] = useState(existing?.categoryId || categories[0]?.id || "cat-1");
  const [statusId, setStatusId] = useState(existing?.statusId || statuses[0]?.id || "idea");
  const [ideId, setIdeId] = useState(
    existing?.ideId || ides.find((i) => i.isAvailable)?.id || ""
  );
  const [gitHubAccountId, setGitHubAccountId] = useState(existing?.gitHubAccountId || "");
  const [landingPageUrl, setLandingPageUrl] = useState(existing?.landingPageUrl || "");
  const [tagsText, setTagsText] = useState(existing?.tags.join(", ") || "");

  return (
    <div className="modal-backdrop" onClick={onClose}>
      <div className="modal-panel" style={{ width: 580 }} onClick={(e) => e.stopPropagation()}>
        {/* Header + Step Indicator */}
        <div className="row-between" style={{ marginBottom: 12 }}>
          <div>
            <h3 style={{ margin: 0, fontSize: 19 }}>{existing ? "Edit Project" : "New Project"}</h3>
            <div style={{ fontSize: 12, color: "var(--text-secondary)", marginTop: 2 }}>
              {step === 1
                ? "Step 1 of 2 — Pick a local folder or start from an idea"
                : "Step 2 of 2 — Review details & customize"}
            </div>
          </div>
          {!existing && (
            <div style={{ display: "flex", alignItems: "center", gap: 6, fontSize: 12 }}>
              <span
                className="status-pill"
                style={{
                  background: step === 1 ? "rgba(10,132,255,0.16)" : "#10b98120",
                  color: step === 1 ? "var(--accent)" : "#10b981"
                }}
              >
                1 Source
              </span>
              <ChevronRight size={12} color="var(--text-secondary)" />
              <span
                className="status-pill"
                style={{
                  background: step === 2 ? "rgba(10,132,255,0.16)" : "var(--bg-hover)",
                  color: step === 2 ? "var(--accent)" : "var(--text-secondary)"
                }}
              >
                2 Details
              </span>
            </div>
          )}
        </div>

        <div className="divider" style={{ margin: "10px 0 16px" }} />

        {step === 1 ? (
          <div style={{ display: "flex", flexDirection: "column", gap: 14 }}>
            {/* Option A: Import from Local Folder */}
            <div className="card" style={{ padding: 16, borderTop: "2.5px solid var(--accent)" }}>
              <div className="row-between">
                <div style={{ display: "flex", alignItems: "center", gap: 14 }}>
                  <div className="icon-badge" style={{ width: 46, height: 46, background: "#0a84ff20", color: "var(--accent)" }}>
                    <Folder size={22} />
                  </div>
                  <div>
                    <div style={{ fontSize: 15, fontWeight: 600 }}>Import from Local Folder</div>
                    <div style={{ fontSize: 12, color: "var(--text-secondary)", marginTop: 2 }}>
                      Select a project directory on disk to add it to DevDock.
                    </div>
                  </div>
                </div>
                <button
                  className="btn btn-primary"
                  onClick={async () => {
                    const picked = await window.devdock.pickDirectory();
                    if (picked) {
                      setDirectory(picked);
                      const base = picked.split(/[\\/]/).filter(Boolean).pop();
                      if (base && !name) setName(base);
                      if (statusId === "idea") setStatusId("in_progress");
                      setStep(2);
                    }
                  }}
                >
                  <Folder size={13} />
                  <span>Choose Folder…</span>
                </button>
              </div>
            </div>

            {/* Option B: Start as an Idea */}
            <div className="card" style={{ padding: 16, borderTop: "2.5px solid #a855f7" }}>
              <div style={{ display: "flex", alignItems: "center", gap: 10, marginBottom: 10 }}>
                <div className="icon-badge" style={{ width: 36, height: 36, background: "#a855f720", color: "#a855f7" }}>
                  <Lightbulb size={18} />
                </div>
                <div>
                  <div style={{ fontSize: 14.5, fontWeight: 600 }}>Start as an Idea (No Folder Yet)</div>
                  <div style={{ fontSize: 12, color: "var(--text-secondary)" }}>
                    Jot down a quick concept before creating a local directory.
                  </div>
                </div>
              </div>
              <div style={{ display: "flex", gap: 8 }}>
                <input
                  className="input"
                  placeholder="e.g. A desktop app to monitor Docker containers…"
                  value={ideaPrompt}
                  onChange={(e) => setIdeaPrompt(e.target.value)}
                />
                <button
                  className="btn"
                  onClick={() => {
                    if (ideaPrompt.trim()) setDescription(ideaPrompt.trim());
                    setStatusId("idea");
                    setStep(2);
                  }}
                >
                  Continue →
                </button>
              </div>
            </div>

            <div className="row-between" style={{ marginTop: 6 }}>
              <span style={{ fontSize: 11.5, color: "var(--text-secondary)" }}>
                You can also skip directly to manual entry.
              </span>
              <div style={{ display: "flex", gap: 8 }}>
                <button className="btn" onClick={onClose}>
                  Cancel
                </button>
                <button className="btn" onClick={() => setStep(2)}>
                  Skip to Details →
                </button>
              </div>
            </div>
          </div>
        ) : (
          <div>
            <div style={{ display: "flex", flexDirection: "column", gap: 10, maxHeight: 430, overflowY: "auto" }}>
              <FormRow label="Name">
                <input className="input" placeholder="Project Name" value={name} onChange={(e) => setName(e.target.value)} />
              </FormRow>
              <FormRow label="Description">
                <input
                  className="input"
                  placeholder="Short Description"
                  value={description}
                  onChange={(e) => setDescription(e.target.value)}
                />
              </FormRow>
              <FormRow label="Icon">
                <select className="input" value={icon} onChange={(e) => setIcon(e.target.value)}>
                  {PROJECT_ICON_OPTIONS.map((o) => (
                    <option key={o.symbol} value={o.symbol}>
                      {o.label}
                    </option>
                  ))}
                </select>
              </FormRow>
              <FormRow label="Profile">
                <select className="input" value={workspaceId} onChange={(e) => setWorkspaceId(e.target.value)}>
                  {workspaces
                    .filter((w) => !w.isArchived)
                    .map((w) => (
                      <option key={w.id} value={w.id}>
                        {w.name}
                      </option>
                    ))}
                </select>
              </FormRow>
              <FormRow label="Status">
                <select className="input" value={statusId} onChange={(e) => setStatusId(e.target.value)}>
                  {statuses
                    .filter((s) => !s.isArchived)
                    .map((s) => (
                      <option key={s.id} value={s.id}>
                        {s.name}
                      </option>
                    ))}
                </select>
              </FormRow>
              <FormRow label="Category">
                <select className="input" value={categoryId} onChange={(e) => setCategoryId(e.target.value)}>
                  {categories.map((c) => (
                    <option key={c.id} value={c.id}>
                      {c.name}
                    </option>
                  ))}
                </select>
              </FormRow>
              <FormRow label="Local Directory">
                <div style={{ display: "flex", gap: 8 }}>
                  <input
                    className="input"
                    placeholder="Optional folder path"
                    value={directory}
                    onChange={(e) => {
                      setDirectory(e.target.value);
                      if (!name && e.target.value) {
                        const base = e.target.value.split(/[\\/]/).filter(Boolean).pop();
                        if (base) setName(base);
                      }
                    }}
                  />
                  <button
                    className="btn"
                    onClick={async () => {
                      const picked = await window.devdock.pickDirectory();
                      if (picked) {
                        setDirectory(picked);
                        if (!name) {
                          const base = picked.split(/[\\/]/).filter(Boolean).pop();
                          if (base) setName(base);
                        }
                      }
                    }}
                  >
                    Browse…
                  </button>
                </div>
              </FormRow>
              <FormRow label="Preferred IDE">
                <select className="input" value={ideId} onChange={(e) => setIdeId(e.target.value)}>
                  <option value="">None</option>
                  {ides
                    .filter((i) => i.isAvailable || !i.isBuiltIn)
                    .map((i) => (
                      <option key={i.id} value={i.id}>
                        {i.name}
                      </option>
                    ))}
                </select>
              </FormRow>
              <FormRow label="GitHub Account">
                <select
                  className="input"
                  value={gitHubAccountId}
                  onChange={(e) => setGitHubAccountId(e.target.value)}
                >
                  <option value="">Inherit from Profile</option>
                  {accounts.map((a) => (
                    <option key={a.id} value={a.id}>
                      @{a.accountName}
                    </option>
                  ))}
                </select>
              </FormRow>
              <FormRow label="Landing Page URL">
                <input
                  className="input"
                  placeholder="https://yourproject.com (optional)"
                  value={landingPageUrl}
                  onChange={(e) => setLandingPageUrl(e.target.value)}
                />
              </FormRow>
              <FormRow label="Tags">
                <input
                  className="input"
                  placeholder="Tags (comma-separated)"
                  value={tagsText}
                  onChange={(e) => setTagsText(e.target.value)}
                />
              </FormRow>
            </div>

            <div className="divider" />
            <div className="row-between">
              {!existing ? (
                <button className="btn" onClick={() => setStep(1)}>
                  ← Back
                </button>
              ) : (
                <div />
              )}
              <div style={{ display: "flex", gap: 8 }}>
                <button className="btn" onClick={onClose}>
                  Cancel
                </button>
                <button
                  className="btn btn-primary"
                  disabled={!name.trim()}
                  onClick={() => {
                    const now = new Date().toISOString();
                    const tags = tagsText
                      .split(",")
                      .map((t) => t.trim())
                      .filter(Boolean);
                    void onSave({
                      id: existing?.id || `proj-${Date.now()}`,
                      workspaceId,
                      name: name.trim(),
                      description: description.trim(),
                      notes: existing?.notes || "",
                      icon,
                      directory: directory.trim(),
                      categoryId,
                      statusId,
                      tags,
                      ideId: ideId || undefined,
                      gitHubAccountId: gitHubAccountId || undefined,
                      landingPageUrl: landingPageUrl.trim() || undefined,
                      visibleTabs: existing?.visibleTabs,
                      repositories: existing?.repositories || [],
                      deployments: existing?.deployments || [],
                      links: existing?.links || [],
                      isFavorite: existing?.isFavorite || false,
                      lastOpenedAt: existing?.lastOpenedAt,
                      createdAt: existing?.createdAt || now,
                      updatedAt: now
                    });
                  }}
                >
                  {existing ? "Save Changes" : "Create Project"}
                </button>
              </div>
            </div>
          </div>
        )}
      </div>
    </div>
  );
}

function ProfileEditorModal({
  existing,
  accounts,
  onClose,
  onSave
}: {
  existing: Workspace | null;
  accounts: ConnectedAccount[];
  onClose: () => void;
  onSave: (w: Workspace) => Promise<void>;
}) {
  const [name, setName] = useState(existing?.name || "");
  const [description, setDescription] = useState(existing?.description || "");
  const [icon, setIcon] = useState(existing?.icon || "person.fill");
  const [colorHex, setColorHex] = useState(existing?.colorHex || "#3B82F6");
  const [defaultGitHubAccountId, setDefaultGitHubAccountId] = useState(existing?.defaultGitHubAccountId || "");
  const [defaultDirectory, setDefaultDirectory] = useState(existing?.defaultDirectory || "");

  return (
    <div className="modal-backdrop" onClick={onClose}>
      <div className="modal-panel" onClick={(e) => e.stopPropagation()}>
        <h3 style={{ margin: "0 0 14px" }}>{existing ? "Edit Profile" : "New Profile"}</h3>
        <div style={{ display: "flex", flexDirection: "column", gap: 10 }}>
          <input className="input" placeholder="Profile name" value={name} onChange={(e) => setName(e.target.value)} />
          <input
            className="input"
            placeholder="Description"
            value={description}
            onChange={(e) => setDescription(e.target.value)}
          />
          <select className="input" value={icon} onChange={(e) => setIcon(e.target.value)}>
            <option value="person.fill">Personal</option>
            <option value="building.2.fill">Office / Building</option>
            <option value="briefcase.fill">Briefcase / Freelance</option>
            <option value="graduationcap.fill">Learning</option>
            <option value="folder.fill">Folder</option>
          </select>
          <select
            className="input"
            value={defaultGitHubAccountId}
            onChange={(e) => setDefaultGitHubAccountId(e.target.value)}
          >
            <option value="">Default GitHub Account (None)</option>
            {accounts.map((a) => (
              <option key={a.id} value={a.id}>
                @{a.accountName}
              </option>
            ))}
          </select>
          <div style={{ display: "flex", gap: 8 }}>
            <input
              className="input"
              placeholder="Default folder (optional)"
              value={defaultDirectory}
              onChange={(e) => setDefaultDirectory(e.target.value)}
            />
            <button
              className="btn"
              onClick={async () => {
                const picked = await window.devdock.pickDirectory();
                if (picked) setDefaultDirectory(picked);
              }}
            >
              Browse…
            </button>
          </div>
          <div style={{ display: "flex", alignItems: "center", gap: 8 }}>
            <span style={{ fontSize: 12.5, color: "var(--text-secondary)" }}>Accent Color:</span>
            {["#3B82F6", "#8B5CF6", "#10B981", "#F59E0B", "#EC4899"].map((hex) => (
              <button
                key={hex}
                onClick={() => setColorHex(hex)}
                style={{
                  width: 22,
                  height: 22,
                  borderRadius: 999,
                  background: hex,
                  border: colorHex === hex ? "2px solid var(--text-primary)" : "none",
                  cursor: "pointer"
                }}
              />
            ))}
          </div>
        </div>
        <div className="row-between" style={{ marginTop: 18, justifyContent: "flex-end" }}>
          <button className="btn" onClick={onClose}>
            Cancel
          </button>
          <button
            className="btn btn-primary"
            disabled={!name.trim()}
            onClick={() => {
              const now = new Date().toISOString();
              void onSave({
                id: existing?.id || `ws-${Date.now()}`,
                name: name.trim(),
                description: description.trim(),
                icon,
                colorHex,
                defaultGitHubAccountId: defaultGitHubAccountId || undefined,
                defaultDirectory: defaultDirectory.trim() || undefined,
                isArchived: existing?.isArchived || false,
                createdAt: existing?.createdAt || now,
                updatedAt: now
              });
            }}
          >
            {existing ? "Save Profile" : "Create Profile"}
          </button>
        </div>
      </div>
    </div>
  );
}

function SettingsView({
  data,
  onPersist,
  onThemeChange,
  onEditIDE,
  notify,
  updateState,
  onCheckForUpdates,
  onOpenUpdateModal
}: {
  data: DevDockData;
  onPersist: (next: DevDockData) => Promise<void>;
  onThemeChange: (mode: AppearanceMode) => Promise<void>;
  onEditIDE: (ide: DevDockData["ides"][number]) => void;
  notify: (msg: string) => void;
  updateState: UpdateStatusState;
  onCheckForUpdates: () => void;
  onOpenUpdateModal: () => void;
}) {
  const [customIDEName, setCustomIDEName] = useState("");
  const [customIDEPath, setCustomIDEPath] = useState("");
  const [customIDECLI, setCustomIDECLI] = useState("");
  const [pendingRestore, setPendingRestore] = useState<{ data: DevDockData; fileName: string } | null>(null);
  const [showResetConfirm, setShowResetConfirm] = useState(false);
  const [showClearCacheConfirm, setShowClearCacheConfirm] = useState(false);
  const [showOrganizeAllConfirm, setShowOrganizeAllConfirm] = useState(false);

  const installedIDEs = data.ides.filter((i) => i.isAvailable || !i.isBuiltIn);

  const joinPath = (base: string, child: string) => {
    const sep = window.devdock.platform === "win32" ? "\\" : "/";
    return `${base.replace(/[\\/]+$/, "")}${sep}${child}`;
  };

  const targetDirForWorkspace = (ws: Workspace): string | null => {
    if (ws.defaultDirectory) return ws.defaultDirectory;
    if (!data.projectsRootDirectory) return null;
    return data.organizeByWorkspace ? joinPath(data.projectsRootDirectory, ws.name) : data.projectsRootDirectory;
  };

  const isInsideDirectory = (dir: string, root: string): boolean => {
    const normRoot = root.replace(/[\\/]+$/, "");
    const normDir = dir.replace(/[\\/]+$/, "");
    if (!normRoot || !normDir) return false;
    const lowerRoot = normRoot.toLowerCase();
    const lowerDir = normDir.toLowerCase();
    return lowerDir === lowerRoot || lowerDir.startsWith(`${lowerRoot}/`) || lowerDir.startsWith(`${lowerRoot}\\`);
  };

  const isOutsideRoot = (p: Project): boolean => {
    if (!data.projectsRootDirectory) return false;
    if (!p.directory || !p.directory.trim()) return false;
    return !isInsideDirectory(p.directory, data.projectsRootDirectory);
  };

  const outsideRootCount = data.projects.filter(isOutsideRoot).length;

  const projectsOutsideWorkspace = (ws: Workspace): Project[] => {
    const target = targetDirForWorkspace(ws);
    if (!target) return [];
    return data.projects.filter(
      (p) => p.workspaceId === ws.id && Boolean(p.directory?.trim()) && !isInsideDirectory(p.directory, target)
    );
  };

  const moveProjectsToTargets = async (projectsToMove: Project[]) => {
    let movedCount = 0;
    const updatedProjects = [...data.projects];
    for (const p of projectsToMove) {
      const ws = data.workspaces.find((w) => w.id === p.workspaceId);
      if (!ws) continue;
      const targetParent = targetDirForWorkspace(ws);
      if (!targetParent) continue;
      const folderName = p.directory.split(/[\\/]/).filter(Boolean).pop();
      if (!folderName) continue;
      const dest = joinPath(targetParent, folderName);
      const res = await window.devdock.moveDirectory(p.directory, dest);
      if (res.ok) {
        const idx = updatedProjects.findIndex((x) => x.id === p.id);
        if (idx >= 0) {
          updatedProjects[idx] = { ...updatedProjects[idx], directory: dest, updatedAt: new Date().toISOString() };
          movedCount += 1;
        }
      }
    }
    await onPersist({ ...data, projects: updatedProjects });
    notify(`Moved ${movedCount} project folder(s).`);
  };

  return (
    <div style={{ display: "flex", flexDirection: "column", gap: 20, maxWidth: 920 }}>
      {/* PageHeader */}
      <div style={{ display: "flex", alignItems: "center", gap: 14 }}>
        <div
          className="icon-badge"
          style={{
            width: 42,
            height: 42,
            background: "var(--bg-hover)",
            color: "var(--text-secondary)"
          }}
        >
          <Settings size={20} />
        </div>
        <div>
          <h1 style={{ margin: 0, fontSize: 24 }}>Settings</h1>
          <p style={{ margin: "3px 0 0", fontSize: 13, color: "var(--text-secondary)" }}>
            Appearance, installed IDEs, backups, and data management.
          </p>
        </div>
      </div>

      {/* 0. Software Updates */}
      <SoftwareUpdatesCard
        updateState={updateState}
        autoCheckUpdates={data.autoCheckUpdates !== false}
        onToggleAutoCheck={(enabled) => void onPersist({ ...data, autoCheckUpdates: enabled })}
        onCheckForUpdates={onCheckForUpdates}
        onOpenUpdateModal={onOpenUpdateModal}
      />

      {/* 1. Appearance */}
      <div className="card">
        <div style={{ display: "flex", alignItems: "center", gap: 8, marginBottom: 14 }}>
          <Paintbrush size={14} color="#a855f7" />
          <span style={{ fontSize: 16, fontWeight: 600 }}>Appearance</span>
        </div>
        <div className="row-between">
          <div>
            <div style={{ fontSize: 13.5, fontWeight: 500 }}>Theme</div>
            <div style={{ fontSize: 11.5, color: "var(--text-secondary)", marginTop: 2 }}>
              Choose light, dark, or match system appearance.
            </div>
          </div>
          <div className="segmented">
            {(["system", "light", "dark"] as AppearanceMode[]).map((mode) => (
              <button
                key={mode}
                className={`segmented-item ${data.appearanceMode === mode ? "active" : ""}`}
                onClick={() => void onThemeChange(mode)}
              >
                {mode.charAt(0).toUpperCase() + mode.slice(1)}
              </button>
            ))}
          </div>
        </div>
      </div>

      {/* 1b. System Tray Quick Launcher Widget */}
      {(() => {
        const wCfg: WidgetConfiguration = data.widgetConfig ?? {
          showStatusBarWidget: true,
          maxProjectsInStatusBar: 5,
          statusBarSections: ["most_opened", "favorites", "pinned_notes"],
          statusBarWorkspaceFilterId: null,
          statusBarShowOpenCounts: true,
          statusBarSelectedProjectIds: []
        };
        const updateWidget = (updater: (cfg: WidgetConfiguration) => WidgetConfiguration) => {
          void onPersist({ ...data, widgetConfig: updater(wCfg) });
        };
        const sectionMeta: Array<{ id: WidgetSectionKind; label: string }> = [
          { id: "most_opened", label: "Most Opened" },
          { id: "favorites", label: "Favorites" },
          { id: "recent", label: "Recently Opened" },
          { id: "pinned_notes", label: "Pinned Notes" }
        ];
        const activeProjects = [...data.projects].sort((a, b) => a.name.localeCompare(b.name));
        const chosenProjects = wCfg.statusBarSelectedProjectIds
          .map((id) => data.projects.find((p) => p.id === id))
          .filter((p): p is Project => Boolean(p));

        return (
          <div className="card" style={{ borderTop: "3px solid #3b82f6" }}>
            <div className="row-between" style={{ marginBottom: 6 }}>
              <div style={{ display: "flex", alignItems: "center", gap: 8 }}>
                <Laptop size={14} color="#3b82f6" />
                <span style={{ fontSize: 16, fontWeight: 600 }}>System Tray Status Widget</span>
              </div>
              <label style={{ display: "inline-flex", alignItems: "center", gap: 8, fontSize: 12.5, cursor: "pointer" }}>
                <input
                  type="checkbox"
                  checked={wCfg.showStatusBarWidget}
                  onChange={(e) => updateWidget((c) => ({ ...c, showStatusBarWidget: e.target.checked }))}
                />
                <span>Show in System Tray</span>
              </label>
            </div>
            <p style={{ margin: "0 0 12px", fontSize: 12, color: "var(--text-secondary)" }}>
              Quick-launch projects and copy pinned notes directly from the OS menu bar / system tray.
            </p>
            <div className="divider" />

            <div style={{ opacity: wCfg.showStatusBarWidget ? 1 : 0.5, pointerEvents: wCfg.showStatusBarWidget ? "auto" : "none", display: "flex", flexDirection: "column", gap: 12 }}>
              <div style={{ display: "grid", gridTemplateColumns: "1fr 1fr", gap: 12 }}>
                <div>
                  <div style={{ fontSize: 12, fontWeight: 500, color: "var(--text-secondary)", marginBottom: 6 }}>
                    Profile Filter
                  </div>
                  <select
                    className="input"
                    value={wCfg.statusBarWorkspaceFilterId || ""}
                    onChange={(e) =>
                      updateWidget((c) => ({ ...c, statusBarWorkspaceFilterId: e.target.value || null }))
                    }
                  >
                    <option value="">All Profiles</option>
                    {data.workspaces
                      .filter((w) => !w.isArchived)
                      .map((w) => (
                        <option key={w.id} value={w.id}>
                          {w.name}
                        </option>
                      ))}
                  </select>
                </div>
                <div>
                  <div style={{ fontSize: 12, fontWeight: 500, color: "var(--text-secondary)", marginBottom: 6 }}>
                    Items per Section
                  </div>
                  <select
                    className="input"
                    value={wCfg.maxProjectsInStatusBar}
                    onChange={(e) =>
                      updateWidget((c) => ({ ...c, maxProjectsInStatusBar: Number(e.target.value) || 5 }))
                    }
                  >
                    {[3, 5, 8, 10].map((n) => (
                      <option key={n} value={n}>
                        {n} items
                      </option>
                    ))}
                  </select>
                </div>
              </div>

              <label style={{ display: "inline-flex", alignItems: "center", gap: 8, fontSize: 12.5, cursor: "pointer" }}>
                <input
                  type="checkbox"
                  checked={wCfg.statusBarShowOpenCounts}
                  onChange={(e) => updateWidget((c) => ({ ...c, statusBarShowOpenCounts: e.target.checked }))}
                />
                <span>Show open count badges (e.g. 12×)</span>
              </label>

              <div>
                <div className="row-between" style={{ marginBottom: 6 }}>
                  <div>
                    <div style={{ fontSize: 12, fontWeight: 600, color: "var(--text-secondary)" }}>Selected Projects</div>
                    <div style={{ fontSize: 11, color: "var(--text-secondary)" }}>
                      Pin specific projects to always show in the tray menu (optional).
                    </div>
                  </div>
                  <select
                    className="input"
                    style={{ width: 200 }}
                    value=""
                    onChange={(e) => {
                      const id = e.target.value;
                      if (!id) return;
                      updateWidget((c) => ({
                        ...c,
                        statusBarSelectedProjectIds: c.statusBarSelectedProjectIds.includes(id)
                          ? c.statusBarSelectedProjectIds
                          : [...c.statusBarSelectedProjectIds, id]
                      }));
                    }}
                  >
                    <option value="">+ Add Project…</option>
                    {activeProjects.map((p) => (
                      <option key={p.id} value={p.id}>
                        {p.name}
                      </option>
                    ))}
                  </select>
                </div>
                {chosenProjects.length > 0 && (
                  <div style={{ display: "flex", gap: 6, flexWrap: "wrap", marginTop: 6 }}>
                    {chosenProjects.map((p) => (
                      <span
                        key={p.id}
                        style={{
                          display: "inline-flex",
                          alignItems: "center",
                          gap: 6,
                          fontSize: 11.5,
                          padding: "3px 9px",
                          borderRadius: 999,
                          background: "rgba(10,132,255,0.14)",
                          border: "1px solid rgba(10,132,255,0.3)"
                        }}
                      >
                        <span>{p.name}</span>
                        <button
                          type="button"
                          onClick={() =>
                            updateWidget((c) => ({
                              ...c,
                              statusBarSelectedProjectIds: c.statusBarSelectedProjectIds.filter((id) => id !== p.id)
                            }))
                          }
                          style={{ border: "none", background: "transparent", cursor: "pointer", padding: 0, display: "inline-flex", color: "inherit" }}
                        >
                          <X size={11} />
                        </button>
                      </span>
                    ))}
                  </div>
                )}
              </div>

              <div>
                <div style={{ fontSize: 12, fontWeight: 600, color: "var(--text-secondary)", marginBottom: 6 }}>
                  Sections to Display
                </div>
                <div style={{ display: "grid", gridTemplateColumns: "1fr 1fr", gap: 8 }}>
                  {sectionMeta.map((sec) => {
                    const checked = wCfg.statusBarSections.includes(sec.id);
                    return (
                      <label key={sec.id} style={{ display: "inline-flex", alignItems: "center", gap: 8, fontSize: 12.5, cursor: "pointer" }}>
                        <input
                          type="checkbox"
                          checked={checked}
                          onChange={(e) => {
                            const next = e.target.checked
                              ? sectionMeta.map((s) => s.id).filter((id) => id === sec.id || wCfg.statusBarSections.includes(id))
                              : wCfg.statusBarSections.filter((id) => id !== sec.id);
                            updateWidget((c) => ({ ...c, statusBarSections: next }));
                          }}
                        />
                        <span>{sec.label}</span>
                      </label>
                    );
                  })}
                </div>
              </div>
            </div>
          </div>
        );
      })()}

      {/* 2. Installed IDEs */}
      <div className="card">
        <div className="row-between" style={{ marginBottom: 12 }}>
          <span style={{ fontSize: 15, fontWeight: 600 }}>Installed IDEs</span>
          <span style={{ fontSize: 12, color: "var(--text-secondary)" }}>
            {installedIDEs.length} detected
          </span>
        </div>

        {installedIDEs.length === 0 ? (
          <p style={{ fontSize: 12.5, color: "var(--text-secondary)", margin: "0 0 12px" }}>
            No supported IDEs were detected on this machine. You can add a custom IDE below.
          </p>
        ) : (
          <div style={{ display: "flex", flexDirection: "column", gap: 8, marginBottom: 14 }}>
            {installedIDEs.map((ide) => (
              <div key={ide.id} className="row-between" style={{ padding: "4px 0" }}>
                <div style={{ display: "flex", alignItems: "center", gap: 10 }}>
                  <div
                    className="icon-badge"
                    style={{
                      width: 28,
                      height: 28,
                      borderRadius: 7,
                      background: "var(--bg-hover)",
                      color: "var(--accent)"
                    }}
                  >
                    <Code2 size={15} />
                  </div>
                  <div>
                    <div style={{ fontSize: 13.5, fontWeight: 500 }}>{ide.name}</div>
                    <div style={{ fontSize: 11, fontFamily: "monospace", color: "var(--text-secondary)" }}>
                      {ide.applicationPath || ide.cliCommand || "Detected"}
                    </div>
                  </div>
                </div>
                <div style={{ display: "flex", alignItems: "center", gap: 8 }}>
                  <span className="status-pill" style={{ background: "#10b98120", color: "#10b981" }}>
                    <CheckCircle2 size={11} />
                    <span>Installed</span>
                  </span>
                  <button className="btn btn-compact" onClick={() => onEditIDE(ide)}>
                    Edit
                  </button>
                  {!ide.isBuiltIn && (
                    <button
                      className="btn btn-compact"
                      onClick={() => void onPersist({ ...data, ides: data.ides.filter((i) => i.id !== ide.id) })}
                      title="Delete custom IDE"
                    >
                      <Trash2 size={13} color="#ef4444" />
                    </button>
                  )}
                </div>
              </div>
            ))}
          </div>
        )}

        <div className="divider" />
        <div style={{ fontSize: 13, fontWeight: 600, marginBottom: 10 }}>Add Custom IDE / Editor</div>
        <div style={{ display: "grid", gridTemplateColumns: "1.1fr 1.5fr auto 0.6fr auto", gap: 8 }}>
          <input
            className="input"
            placeholder="Name (e.g. Sublime Text)"
            value={customIDEName}
            onChange={(e) => setCustomIDEName(e.target.value)}
          />
          <input
            className="input"
            placeholder="Executable Path"
            value={customIDEPath}
            onChange={(e) => setCustomIDEPath(e.target.value)}
          />
          <button
            className="btn"
            onClick={async () => {
              const picked = await window.devdock.pickExecutable();
              if (picked) {
                setCustomIDEPath(picked);
                if (!customIDEName) {
                  const base = picked.split(/[\\/]/).filter(Boolean).pop()?.replace(/\.[^.]+$/, "");
                  if (base) setCustomIDEName(base);
                }
              }
            }}
          >
            Browse…
          </button>
          <input
            className="input"
            placeholder="CLI"
            value={customIDECLI}
            onChange={(e) => setCustomIDECLI(e.target.value)}
          />
          <button
            className="btn btn-primary"
            disabled={!customIDEName.trim()}
            onClick={() => {
              const name = customIDEName.trim();
              if (!name) return;
              const newIDE = {
                id: `custom-${Date.now()}`,
                name,
                applicationPath: customIDEPath.trim() || undefined,
                cliCommand: customIDECLI.trim() || undefined,
                isBuiltIn: false,
                isAvailable: true
              };
              void onPersist({ ...data, ides: [...data.ides, newIDE] });
              setCustomIDEName("");
              setCustomIDEPath("");
              setCustomIDECLI("");
            }}
          >
            Add
          </button>
        </div>
      </div>

      {/* 3. Project Folder Organization */}
      <div className="card">
        <div style={{ display: "flex", alignItems: "center", gap: 8, marginBottom: 14 }}>
          <FolderOpen size={14} color="#14b8a6" />
          <span style={{ fontSize: 16, fontWeight: 600 }}>Project Folder Organization</span>
        </div>

        <div className="row-between" style={{ marginBottom: 12 }}>
          <div>
            <div style={{ fontSize: 13.5, fontWeight: 500 }}>Unified Projects Root Folder</div>
            <div
              style={{
                fontSize: 11.5,
                fontFamily: data.projectsRootDirectory ? "monospace" : "inherit",
                color: "var(--text-secondary)",
                marginTop: 2
              }}
            >
              {data.projectsRootDirectory ||
                "Not configured — pick a single folder (e.g. ~/Developer or ~/Projects) to keep all code in one place."}
            </div>
          </div>
          <button
            className="btn"
            onClick={async () => {
              const picked = await window.devdock.pickDirectory();
              if (picked) {
                await onPersist({ ...data, projectsRootDirectory: picked });
              }
            }}
          >
            <Folder size={13} />
            <span>Choose Folder…</span>
          </button>
        </div>

        <label style={{ display: "flex", alignItems: "center", gap: 8, fontSize: 12.5, cursor: "pointer" }}>
          <input
            type="checkbox"
            checked={data.organizeByWorkspace}
            onChange={(e) => void onPersist({ ...data, organizeByWorkspace: e.target.checked })}
          />
          <span>Organize into Workspace subfolders (e.g. Root/Personal/Project)</span>
        </label>

        {data.projectsRootDirectory && (
          <>
            <div className="divider" />
            <div className="row-between">
              <span style={{ fontSize: 12, color: "var(--text-secondary)" }}>
                {outsideRootCount === 0
                  ? "All configured project folders are inside your root folder."
                  : `${outsideRootCount} project folder${outsideRootCount === 1 ? "" : "s"} currently outside your root folder.`}
              </span>
              <button
                className="btn btn-primary btn-compact"
                disabled={outsideRootCount === 0}
                onClick={() => setShowOrganizeAllConfirm(true)}
              >
                Move All to Root
              </button>
            </div>
          </>
        )}

        <div className="divider" />
        <div style={{ fontSize: 13, fontWeight: 600, marginBottom: 10 }}>Per-Profile Folders</div>
        {data.workspaces
          .filter((w) => !w.isArchived)
          .map((ws) => {
            const target = targetDirForWorkspace(ws);
            const wsOutside = projectsOutsideWorkspace(ws);
            return (
              <div key={ws.id} className="row-between" style={{ padding: "5px 0" }}>
                <div style={{ display: "flex", alignItems: "center", gap: 10 }}>
                  <ProfileIcon icon={ws.icon} size={18} color={ws.colorHex} />
                  <div>
                    <div style={{ fontSize: 13, fontWeight: 500 }}>{ws.name}</div>
                    <div
                      style={{
                        fontSize: 11,
                        fontFamily: target ? "monospace" : "inherit",
                        color: "var(--text-secondary)"
                      }}
                    >
                      {target || "No folder configured"}
                    </div>
                  </div>
                </div>
                <div style={{ display: "flex", gap: 8 }}>
                  <button
                    className="btn btn-compact"
                    onClick={async () => {
                      const picked = await window.devdock.pickDirectory();
                      if (picked) {
                        const nextWorkspaces = data.workspaces.map((w) =>
                          w.id === ws.id ? { ...w, defaultDirectory: picked, updatedAt: new Date().toISOString() } : w
                        );
                        await onPersist({ ...data, workspaces: nextWorkspaces });
                      }
                    }}
                  >
                    Choose Folder…
                  </button>
                  {wsOutside.length > 0 && (
                    <button
                      className="btn btn-primary btn-compact"
                      onClick={() => void moveProjectsToTargets(wsOutside)}
                    >
                      Move All ({wsOutside.length})
                    </button>
                  )}
                </div>
              </div>
            );
          })}
      </div>

      {/* 4. Backup & Restore */}
      <div className="card">
        <div style={{ display: "flex", alignItems: "center", gap: 8, marginBottom: 14 }}>
          <HardDrive size={14} color="#3b82f6" />
          <span style={{ fontSize: 16, fontWeight: 600 }}>Backup & Restore</span>
        </div>

        <div className="row-between">
          <div>
            <div style={{ fontSize: 13.5, fontWeight: 500 }}>Database Backup</div>
            <div style={{ fontSize: 11.5, color: "var(--text-secondary)", marginTop: 2 }}>
              Export or restore your workspaces, projects, links, and deployments as a portable backup file.
            </div>
          </div>
          <div style={{ display: "flex", gap: 8 }}>
            <button
              className="btn btn-primary"
              onClick={async () => {
                const res = await window.devdock.exportBackup(data);
                if (res.ok) notify(`Backup saved to ${res.path}`);
              }}
            >
              <Download size={13} />
              <span>Create Backup…</span>
            </button>
            <button
              className="btn"
              onClick={async () => {
                const res = await window.devdock.importBackup();
                if (res.ok && res.data && res.fileName) {
                  setPendingRestore({ data: res.data, fileName: res.fileName });
                } else if (res.error) {
                  notify(res.error);
                }
              }}
            >
              <Upload size={13} />
              <span>Restore Backup…</span>
            </button>
          </div>
        </div>

        <div className="divider" />

        <div className="row-between">
          <div>
            <div style={{ fontSize: 12.5, fontWeight: 500 }}>Local Data Store</div>
            <div style={{ fontSize: 11, fontFamily: "monospace", color: "var(--text-secondary)", marginTop: 2 }}>
              {window.devdock.dataPath}
            </div>
          </div>
          <button
            className="btn btn-compact"
            onClick={() => void window.devdock.revealFile(window.devdock.dataPath)}
          >
            <Folder size={13} />
            <span>Reveal in Folder</span>
          </button>
        </div>
      </div>

      {/* 5. Data Management */}
      <div className="card">
        <div style={{ display: "flex", alignItems: "center", gap: 8, marginBottom: 14 }}>
          <ShieldAlert size={14} color="#ef4444" />
          <span style={{ fontSize: 16, fontWeight: 600 }}>Data Management</span>
        </div>

        <div className="row-between">
          <div>
            <div style={{ fontSize: 13.5, fontWeight: 500 }}>Disconnect All GitHub Accounts</div>
            <div style={{ fontSize: 11.5, color: "var(--text-secondary)", marginTop: 2 }}>
              Removes connected GitHub account links from DevDock. Workspaces, projects, and remote repositories stay intact.
            </div>
          </div>
          <button className="btn" onClick={() => setShowClearCacheConfirm(true)}>
            Disconnect All
          </button>
        </div>

        <div className="divider" />

        <div className="row-between">
          <div>
            <div style={{ fontSize: 13.5, fontWeight: 500, color: "#ef4444" }}>
              Delete All Data & Reset DevDock
            </div>
            <div style={{ fontSize: 11.5, color: "var(--text-secondary)", marginTop: 2 }}>
              Removes all DevDock workspaces, projects, links, and connected accounts. Local project folders and GitHub repos are never touched.
            </div>
          </div>
          <button className="btn" style={{ color: "#ef4444" }} onClick={() => setShowResetConfirm(true)}>
            Reset App Data
          </button>
        </div>
      </div>

      {pendingRestore && (
        <ConfirmModal
          title="Restore from Backup?"
          message={`This will replace your current DevDock data with ${pendingRestore.fileName}.`}
          confirmLabel="Restore & Replace Current Data"
          onCancel={() => setPendingRestore(null)}
          onConfirm={async () => {
            await onPersist(pendingRestore.data);
            setPendingRestore(null);
            notify("Backup restored.");
          }}
        />
      )}

      {showClearCacheConfirm && (
        <ConfirmModal
          title="Disconnect All GitHub Accounts?"
          message="This removes all connected GitHub account entries from DevDock. Local projects and remote repositories will not be affected."
          confirmLabel="Disconnect All"
          onCancel={() => setShowClearCacheConfirm(false)}
          onConfirm={async () => {
            await onPersist({ ...data, accounts: [] });
            setShowClearCacheConfirm(false);
            notify("Connected GitHub accounts removed.");
          }}
        />
      )}

      {showResetConfirm && (
        <ConfirmModal
          title="Reset All DevDock Data?"
          message="This permanently deletes all DevDock workspaces, projects, and connected accounts. Your local code folders and GitHub repositories will not be affected."
          confirmLabel="Delete All DevDock Data"
          onCancel={() => setShowResetConfirm(false)}
          onConfirm={async () => {
            const fresh = await window.devdock.resetAllData();
            await onPersist(fresh);
            setShowResetConfirm(false);
            notify("All DevDock data reset.");
          }}
        />
      )}

      {showOrganizeAllConfirm && (
        <ConfirmModal
          title="Move All Project Folders to Root?"
          message={`This moves local project directories from their current paths into ${data.projectsRootDirectory}${data.organizeByWorkspace ? "/<Workspace>" : ""} and updates DevDock paths. Existing folders with the same name will be skipped.`}
          confirmLabel="Move Folders on Disk"
          onCancel={() => setShowOrganizeAllConfirm(false)}
          onConfirm={async () => {
            setShowOrganizeAllConfirm(false);
            await moveProjectsToTargets(data.projects.filter(isOutsideRoot));
          }}
        />
      )}
    </div>
  );
}

function IDEEditorModal({
  ide,
  onClose,
  onSave
}: {
  ide: DevDockData["ides"][number];
  onClose: () => void;
  onSave: (updated: DevDockData["ides"][number]) => Promise<void>;
}) {
  const [name, setName] = useState(ide.name);
  const [applicationPath, setApplicationPath] = useState(ide.applicationPath || "");
  const [cliCommand, setCliCommand] = useState(ide.cliCommand || "");

  return (
    <div className="modal-backdrop" onClick={onClose}>
      <div className="modal-panel" onClick={(e) => e.stopPropagation()}>
        <h3 style={{ margin: "0 0 14px" }}>Edit {ide.name}</h3>
        <div style={{ display: "flex", flexDirection: "column", gap: 10 }}>
          <input className="input" placeholder="IDE Name" value={name} onChange={(e) => setName(e.target.value)} />
          <div style={{ display: "flex", gap: 8 }}>
            <input
              className="input"
              placeholder="Application Path"
              value={applicationPath}
              onChange={(e) => setApplicationPath(e.target.value)}
            />
            <button
              className="btn"
              onClick={async () => {
                const picked = await window.devdock.pickExecutable();
                if (picked) setApplicationPath(picked);
              }}
            >
              Browse…
            </button>
          </div>
          <input
            className="input"
            placeholder="CLI Command (optional)"
            value={cliCommand}
            onChange={(e) => setCliCommand(e.target.value)}
          />
        </div>
        <div className="row-between" style={{ marginTop: 18, justifyContent: "flex-end" }}>
          <button className="btn" onClick={onClose}>
            Cancel
          </button>
          <button
            className="btn btn-primary"
            disabled={!name.trim()}
            onClick={() =>
              void onSave({
                ...ide,
                name: name.trim(),
                applicationPath: applicationPath.trim() || undefined,
                cliCommand: cliCommand.trim() || undefined
              })
            }
          >
            Save
          </button>
        </div>
      </div>
    </div>
  );
}

function ConfirmModal({
  title,
  message,
  confirmLabel,
  onCancel,
  onConfirm
}: {
  title: string;
  message: string;
  confirmLabel: string;
  onCancel: () => void;
  onConfirm: () => Promise<void>;
}) {
  return (
    <div className="modal-backdrop" onClick={onCancel}>
      <div className="modal-panel" style={{ width: 440 }} onClick={(e) => e.stopPropagation()}>
        <h3 style={{ margin: "0 0 8px" }}>{title}</h3>
        <p style={{ margin: "0 0 18px", fontSize: 13, color: "var(--text-secondary)", lineHeight: 1.5 }}>
          {message}
        </p>
        <div className="row-between" style={{ justifyContent: "flex-end" }}>
          <button className="btn" onClick={onCancel}>
            Cancel
          </button>
          <button className="btn btn-primary" style={{ background: "#ef4444", borderColor: "#ef4444" }} onClick={() => void onConfirm()}>
            {confirmLabel}
          </button>
        </div>
      </div>
    </div>
  );
}

const CATEGORY_ICON_OPTIONS: Array<{ symbol: string; label: string }> = [
  { symbol: "globe", label: "Web / Frontend" },
  { symbol: "iphone", label: "Mobile App" },
  { symbol: "server.rack", label: "Backend / Server" },
  { symbol: "square.stack.3d.up.fill", label: "Full Stack" },
  { symbol: "brain.head.profile", label: "AI / Machine Learning" },
  { symbol: "function", label: "DSA / Learning" },
  { symbol: "gearshape.2.fill", label: "Automation / DevOps" },
  { symbol: "terminal", label: "CLI / Script" },
  { symbol: "laptop", label: "Desktop App" },
  { symbol: "tag.fill", label: "General / Tag" }
];

const STATUS_ICON_OPTIONS: Array<{ symbol: string; label: string }> = [
  { symbol: "lightbulb.fill", label: "Idea" },
  { symbol: "map.fill", label: "Planning" },
  { symbol: "hammer.fill", label: "In Progress" },
  { symbol: "pause.circle.fill", label: "On Hold" },
  { symbol: "checkmark.seal.fill", label: "Completed" },
  { symbol: "archivebox.fill", label: "Archived" },
  { symbol: "eye.fill", label: "In Review" }
];

const STATUS_COLOR_OPTIONS = [
  "#A855F7",
  "#06B6D4",
  "#3B82F6",
  "#F59E0B",
  "#10B981",
  "#EF4444",
  "#EC4899",
  "#6B7280"
];

const PRESET_CATEGORIES: Array<{ name: string; icon: string }> = [
  { name: "DevOps / Cloud", icon: "gearshape.2.fill" },
  { name: "Desktop App", icon: "laptop" },
  { name: "Frontend / UI", icon: "globe" },
  { name: "Database / Data", icon: "server.rack" },
  { name: "Auth & Security", icon: "tag.fill" },
  { name: "Analytics / BI", icon: "function" },
  { name: "CLI / Developer Tool", icon: "terminal" },
  { name: "Microservice", icon: "server.rack" },
  { name: "Package / SDK", icon: "square.stack.3d.up.fill" },
  { name: "Docs / Knowledge Base", icon: "tag.fill" }
];

const PRESET_STATUSES: Array<{ name: string; icon: string; colorHex: string; isArchived: boolean }> = [
  { name: "In Review", icon: "eye.fill", colorHex: "#06B6D4", isArchived: false },
  { name: "Testing / QA", icon: "checkmark.seal.fill", colorHex: "#10B981", isArchived: false },
  { name: "Blocked", icon: "pause.circle.fill", colorHex: "#EF4444", isArchived: false },
  { name: "Staging", icon: "map.fill", colorHex: "#A855F7", isArchived: false },
  { name: "Deployed / Live", icon: "checkmark.seal.fill", colorHex: "#10B981", isArchived: false },
  { name: "Maintenance", icon: "hammer.fill", colorHex: "#F59E0B", isArchived: false },
  { name: "Deprecated", icon: "archivebox.fill", colorHex: "#6B7280", isArchived: true }
];

function StatusIcon({ icon, size = 16, color }: { icon: string; size?: number; color?: string }) {
  switch (icon) {
    case "lightbulb.fill":
      return <Lightbulb size={size} color={color} />;
    case "map.fill":
      return <MapIcon size={size} color={color} />;
    case "hammer.fill":
      return <Hammer size={size} color={color} />;
    case "pause.circle.fill":
      return <PauseCircle size={size} color={color} />;
    case "checkmark.seal.fill":
      return <CheckCircle2 size={size} color={color} />;
    case "archivebox.fill":
      return <Inbox size={size} color={color} />;
    case "eye.fill":
      return <Eye size={size} color={color} />;
    default:
      return <Flag size={size} color={color} />;
  }
}

function ProfilesAndTagsView({
  data,
  onPersist,
  onNewProfile,
  onEditProfile,
  notify
}: {
  data: DevDockData;
  onPersist: (next: DevDockData) => Promise<void>;
  onNewProfile: () => void;
  onEditProfile: (ws: Workspace) => void;
  notify: (msg: string) => void;
}) {
  const [newCatName, setNewCatName] = useState("");
  const [newCatIcon, setNewCatIcon] = useState("tag.fill");
  const [editingCategory, setEditingCategory] = useState<ProjectCategory | null>(null);

  const [newStatusName, setNewStatusName] = useState("");
  const [newStatusIcon, setNewStatusIcon] = useState("hammer.fill");
  const [newStatusColor, setNewStatusColor] = useState("#3B82F6");
  const [newStatusArchived, setNewStatusArchived] = useState(false);
  const [editingStatus, setEditingStatus] = useState<ProjectStatusItem | null>(null);

  const [deletingWorkspace, setDeletingWorkspace] = useState<Workspace | null>(null);
  const [importWorkspace, setImportWorkspace] = useState<ParsedCodeWorkspace | null>(null);

  useEffect(() => {
    const onKey = (e: KeyboardEvent) => {
      if (e.key === "Escape") {
        setEditingCategory(null);
        setEditingStatus(null);
        setDeletingWorkspace(null);
        setImportWorkspace(null);
      }
    };
    window.addEventListener("keydown", onKey);
    return () => window.removeEventListener("keydown", onKey);
  }, []);

  const missingPresetCategories = PRESET_CATEGORIES.filter(
    (p) => !data.categories.some((c) => c.name.toLowerCase() === p.name.toLowerCase())
  );
  const missingPresetStatuses = PRESET_STATUSES.filter(
    (p) => !data.statuses.some((s) => s.name.toLowerCase() === p.name.toLowerCase())
  );

  return (
    <div style={{ display: "flex", flexDirection: "column", gap: 22 }}>
      {/* PageHeader */}
      <div className="row-between">
        <div style={{ display: "flex", alignItems: "center", gap: 14 }}>
          <div
            className="icon-badge"
            style={{ width: 42, height: 42, background: "#0a84ff20", color: "var(--accent)" }}
          >
            <Layers size={20} />
          </div>
          <div>
            <h1 style={{ margin: 0, fontSize: 24 }}>Profiles, Categories & Statuses</h1>
            <p style={{ margin: "3px 0 0", fontSize: 13, color: "var(--text-secondary)" }}>
              Create, edit, and organize profiles, project categories, and lifecycle statuses.
            </p>
          </div>
        </div>
        <div style={{ display: "flex", gap: 8 }}>
          <button
            className="btn"
            onClick={async () => {
              const parsed = await window.devdock.pickCodeWorkspace();
              if (parsed) setImportWorkspace(parsed);
            }}
          >
            <FileDown size={14} />
            <span>Add .code-workspace</span>
          </button>
          <button className="btn btn-primary" onClick={onNewProfile}>
            <Plus size={14} />
            <span>New Profile</span>
          </button>
        </div>
      </div>

      {/* Profiles Section */}
      <div>
        <div style={{ display: "flex", alignItems: "center", gap: 8, marginBottom: 12 }}>
          <Folder size={14} color="#3b82f6" />
          <span style={{ fontSize: 16, fontWeight: 600 }}>Profiles</span>
        </div>

        <div className="projects-grid">
          {data.workspaces
            .filter((w) => !w.isArchived)
            .map((ws) => {
              const projectCount = data.projects.filter((p) => p.workspaceId === ws.id).length;
              const ghAccount = data.accounts.find((a) => a.id === ws.defaultGitHubAccountId);
              const target =
                ws.defaultDirectory ||
                (data.projectsRootDirectory
                  ? data.organizeByWorkspace
                    ? `${data.projectsRootDirectory}/${ws.name}`
                    : data.projectsRootDirectory
                  : null);
              return (
                <div
                  key={ws.id}
                  className="card"
                  style={{
                    padding: 14,
                    borderTop: `2.5px solid ${ws.colorHex}`
                  }}
                >
                  <div className="row-between">
                    <div style={{ display: "flex", alignItems: "center", gap: 12 }}>
                      <div
                        className="icon-badge"
                        style={{
                          width: 38,
                          height: 38,
                          background: `${ws.colorHex}20`,
                          color: ws.colorHex
                        }}
                      >
                        <ProfileIcon icon={ws.icon} size={18} color={ws.colorHex} />
                      </div>
                      <div>
                        <div style={{ fontSize: 14.5, fontWeight: 600 }}>{ws.name}</div>
                        <div style={{ fontSize: 11.5, color: "var(--text-secondary)" }}>
                          {projectCount} project{projectCount === 1 ? "" : "s"}
                        </div>
                      </div>
                    </div>
                    <div style={{ display: "flex", gap: 4 }}>
                      <button
                        className="btn btn-compact"
                        onClick={() => onEditProfile(ws)}
                        title="Edit Profile"
                      >
                        <Pencil size={13} />
                      </button>
                      <button
                        className="btn btn-compact"
                        disabled={projectCount > 0}
                        onClick={() => setDeletingWorkspace(ws)}
                        title={
                          projectCount > 0
                            ? `Remove or move all ${projectCount} project(s) first to delete this workspace.`
                            : "Delete Workspace"
                        }
                      >
                        <Trash2 size={13} color={projectCount > 0 ? "var(--text-secondary)" : "#ef4444"} />
                      </button>
                    </div>
                  </div>
                  {ws.description && (
                    <div style={{ fontSize: 12, color: "var(--text-secondary)", marginTop: 8 }}>
                      {ws.description}
                    </div>
                  )}
                  {(ghAccount || target) && (
                    <div style={{ display: "flex", gap: 12, marginTop: 8, fontSize: 11 }}>
                      {ghAccount && <span style={{ color: "#6366f1" }}>@{ghAccount.accountName}</span>}
                      {target && (
                        <span style={{ fontFamily: "monospace", color: "var(--text-secondary)" }}>{target}</span>
                      )}
                    </div>
                  )}
                </div>
              );
            })}
        </div>
      </div>

      <div className="divider" />

      {/* Project Categories Section */}
      <div>
        <div style={{ display: "flex", alignItems: "center", gap: 8, marginBottom: 12 }}>
          <Tag size={14} color="var(--accent)" />
          <span style={{ fontSize: 16, fontWeight: 600 }}>Project Categories</span>
        </div>

        <div className="card" style={{ padding: 14, marginBottom: 12 }}>
          <div style={{ display: "grid", gridTemplateColumns: "auto 180px 1fr auto", gap: 10, alignItems: "center" }}>
            <div
              className="icon-badge"
              style={{ width: 34, height: 34, background: "#0a84ff20", color: "var(--accent)" }}
            >
              <CategoryIcon icon={newCatIcon} size={16} color="var(--accent)" />
            </div>
            <select className="input" value={newCatIcon} onChange={(e) => setNewCatIcon(e.target.value)}>
              {CATEGORY_ICON_OPTIONS.map((opt) => (
                <option key={opt.symbol} value={opt.symbol}>
                  {opt.label}
                </option>
              ))}
            </select>
            <input
              className="input"
              placeholder="New category name (e.g. DevOps, Desktop App)"
              value={newCatName}
              onChange={(e) => setNewCatName(e.target.value)}
            />
            <button
              className="btn btn-primary"
              disabled={!newCatName.trim()}
              onClick={() => {
                const name = newCatName.trim();
                if (!name) return;
                const cat: ProjectCategory = { id: `cat-${Date.now()}`, name, icon: newCatIcon };
                void onPersist({ ...data, categories: [...data.categories, cat] });
                setNewCatName("");
                setNewCatIcon("tag.fill");
              }}
            >
              Add Category
            </button>
          </div>
        </div>

        <div className="projects-grid">
          {data.categories.map((cat) => {
            const count = data.projects.filter((p) => p.categoryId === cat.id).length;
            return (
              <div key={cat.id} className="card" style={{ padding: 14 }}>
                <div className="row-between">
                  <div style={{ display: "flex", alignItems: "center", gap: 12 }}>
                    <div
                      className="icon-badge"
                      style={{ width: 36, height: 36, background: "#0a84ff20", color: "var(--accent)" }}
                    >
                      <CategoryIcon icon={cat.icon} size={17} color="var(--accent)" />
                    </div>
                    <div>
                      <div style={{ fontSize: 14, fontWeight: 600 }}>{cat.name}</div>
                      <div style={{ fontSize: 11.5, color: "var(--text-secondary)" }}>
                        {count} project{count === 1 ? "" : "s"}
                      </div>
                    </div>
                  </div>
                  <div style={{ display: "flex", gap: 4 }}>
                    <button className="btn btn-compact" onClick={() => setEditingCategory(cat)}>
                      <Pencil size={13} />
                    </button>
                    <button
                      className="btn btn-compact"
                      onClick={() =>
                        void onPersist({
                          ...data,
                          categories: data.categories.filter((c) => c.id !== cat.id)
                        })
                      }
                    >
                      <Trash2 size={13} />
                    </button>
                  </div>
                </div>
              </div>
            );
          })}
        </div>

        {missingPresetCategories.length > 0 && (
          <div className="card" style={{ padding: 14, marginTop: 12 }}>
            <div className="row-between" style={{ marginBottom: 10 }}>
              <span style={{ fontSize: 12, fontWeight: 600, color: "var(--text-secondary)" }}>
                Suggested Categories (Click to Add)
              </span>
              <button
                className="btn btn-compact"
                onClick={() => {
                  const additions = missingPresetCategories.map((p, idx) => ({
                    id: `cat-${Date.now()}-${idx}`,
                    name: p.name,
                    icon: p.icon
                  }));
                  void onPersist({ ...data, categories: [...data.categories, ...additions] });
                }}
              >
                Add All ({missingPresetCategories.length})
              </button>
            </div>
            <div className="filter-chips" style={{ marginTop: 0 }}>
              {missingPresetCategories.map((preset) => (
                <button
                  key={preset.name}
                  className="filter-chip"
                  onClick={() => {
                    const cat: ProjectCategory = {
                      id: `cat-${Date.now()}`,
                      name: preset.name,
                      icon: preset.icon
                    };
                    void onPersist({ ...data, categories: [...data.categories, cat] });
                  }}
                >
                  <CategoryIcon icon={preset.icon} size={12} />
                  <span>{preset.name}</span>
                </button>
              ))}
            </div>
          </div>
        )}
      </div>

      <div className="divider" />

      {/* Lifecycle Statuses Section */}
      <div>
        <div style={{ display: "flex", alignItems: "center", gap: 8, marginBottom: 12 }}>
          <Flag size={14} color="#3b82f6" />
          <span style={{ fontSize: 16, fontWeight: 600 }}>Lifecycle Statuses</span>
        </div>

        <div className="card" style={{ padding: 14, marginBottom: 12 }}>
          <div
            style={{
              display: "grid",
              gridTemplateColumns: "150px auto 1fr auto auto",
              gap: 10,
              alignItems: "center"
            }}
          >
            <select className="input" value={newStatusIcon} onChange={(e) => setNewStatusIcon(e.target.value)}>
              {STATUS_ICON_OPTIONS.map((opt) => (
                <option key={opt.symbol} value={opt.symbol}>
                  {opt.label}
                </option>
              ))}
            </select>
            <div style={{ display: "flex", gap: 5 }}>
              {STATUS_COLOR_OPTIONS.map((hex) => (
                <button
                  key={hex}
                  onClick={() => setNewStatusColor(hex)}
                  style={{
                    width: 16,
                    height: 16,
                    borderRadius: 999,
                    background: hex,
                    border: newStatusColor === hex ? "2px solid var(--text-primary)" : "none",
                    cursor: "pointer"
                  }}
                />
              ))}
            </div>
            <input
              className="input"
              placeholder="New status (e.g. In Review, Blocked)"
              value={newStatusName}
              onChange={(e) => setNewStatusName(e.target.value)}
            />
            <label style={{ display: "flex", alignItems: "center", gap: 6, fontSize: 12.5 }}>
              <input
                type="checkbox"
                checked={newStatusArchived}
                onChange={(e) => setNewStatusArchived(e.target.checked)}
              />
              <span>Hidden/Archived</span>
            </label>
            <button
              className="btn btn-primary"
              disabled={!newStatusName.trim()}
              onClick={() => {
                const name = newStatusName.trim();
                if (!name) return;
                const nextOrder = Math.max(5, ...data.statuses.map((s) => s.sortOrder)) + 1;
                const st: ProjectStatusItem = {
                  id: `st-${Date.now()}`,
                  name,
                  icon: newStatusIcon,
                  colorHex: newStatusColor,
                  isArchived: newStatusArchived,
                  sortOrder: nextOrder
                };
                void onPersist({ ...data, statuses: [...data.statuses, st] });
                setNewStatusName("");
                setNewStatusArchived(false);
              }}
            >
              Add Status
            </button>
          </div>
        </div>

        <div className="projects-grid">
          {data.statuses.map((st) => {
            const count = data.projects.filter((p) => p.statusId === st.id).length;
            return (
              <div key={st.id} className="card" style={{ padding: 14 }}>
                <div className="row-between">
                  <div style={{ display: "flex", alignItems: "center", gap: 12 }}>
                    <div
                      className="icon-badge"
                      style={{ width: 36, height: 36, background: `${st.colorHex}20`, color: st.colorHex }}
                    >
                      <StatusIcon icon={st.icon} size={17} color={st.colorHex} />
                    </div>
                    <div>
                      <div style={{ display: "flex", alignItems: "center", gap: 6 }}>
                        <span style={{ fontSize: 14, fontWeight: 600 }}>{st.name}</span>
                        {st.isArchived && (
                          <span
                            style={{
                              fontSize: 10,
                              fontWeight: 600,
                              padding: "2px 6px",
                              borderRadius: 999,
                              background: "var(--bg-hover)",
                              color: "var(--text-secondary)"
                            }}
                          >
                            Archived
                          </span>
                        )}
                      </div>
                      <div style={{ fontSize: 11.5, color: "var(--text-secondary)" }}>
                        {count} project{count === 1 ? "" : "s"}
                      </div>
                    </div>
                  </div>
                  <div style={{ display: "flex", gap: 4 }}>
                    <button className="btn btn-compact" onClick={() => setEditingStatus(st)}>
                      <Pencil size={13} />
                    </button>
                    <button
                      className="btn btn-compact"
                      onClick={() =>
                        void onPersist({
                          ...data,
                          statuses: data.statuses.filter((s) => s.id !== st.id)
                        })
                      }
                    >
                      <Trash2 size={13} />
                    </button>
                  </div>
                </div>
              </div>
            );
          })}
        </div>

        {missingPresetStatuses.length > 0 && (
          <div className="card" style={{ padding: 14, marginTop: 12 }}>
            <div className="row-between" style={{ marginBottom: 10 }}>
              <span style={{ fontSize: 12, fontWeight: 600, color: "var(--text-secondary)" }}>
                Suggested Statuses (Click to Add)
              </span>
              <button
                className="btn btn-compact"
                onClick={() => {
                  const baseOrder = Math.max(5, ...data.statuses.map((s) => s.sortOrder)) + 1;
                  const additions = missingPresetStatuses.map((p, idx) => ({
                    id: `st-${Date.now()}-${idx}`,
                    name: p.name,
                    icon: p.icon,
                    colorHex: p.colorHex,
                    isArchived: p.isArchived,
                    sortOrder: baseOrder + idx
                  }));
                  void onPersist({ ...data, statuses: [...data.statuses, ...additions] });
                }}
              >
                Add All ({missingPresetStatuses.length})
              </button>
            </div>
            <div className="filter-chips" style={{ marginTop: 0 }}>
              {missingPresetStatuses.map((preset) => (
                <button
                  key={preset.name}
                  className="filter-chip"
                  style={{
                    background: `${preset.colorHex}18`,
                    borderColor: `${preset.colorHex}40`,
                    color: preset.colorHex
                  }}
                  onClick={() => {
                    const nextOrder = Math.max(5, ...data.statuses.map((s) => s.sortOrder)) + 1;
                    const st: ProjectStatusItem = {
                      id: `st-${Date.now()}`,
                      name: preset.name,
                      icon: preset.icon,
                      colorHex: preset.colorHex,
                      isArchived: preset.isArchived,
                      sortOrder: nextOrder
                    };
                    void onPersist({ ...data, statuses: [...data.statuses, st] });
                  }}
                >
                  <StatusIcon icon={preset.icon} size={12} color={preset.colorHex} />
                  <span>{preset.name}</span>
                </button>
              ))}
            </div>
          </div>
        )}
      </div>

      {editingCategory && (
        <CategoryEditorModal
          category={editingCategory}
          onClose={() => setEditingCategory(null)}
          onSave={async (updated) => {
            await onPersist({
              ...data,
              categories: data.categories.map((c) => (c.id === updated.id ? updated : c))
            });
            setEditingCategory(null);
          }}
        />
      )}

      {editingStatus && (
        <StatusEditorModal
          status={editingStatus}
          onClose={() => setEditingStatus(null)}
          onSave={async (updated) => {
            await onPersist({
              ...data,
              statuses: data.statuses.map((s) => (s.id === updated.id ? updated : s))
            });
            setEditingStatus(null);
          }}
        />
      )}

      {deletingWorkspace && (
        <ConfirmModal
          title={`Delete Workspace "${deletingWorkspace.name}"?`}
          message="This removes the empty workspace metadata from DevDock."
          confirmLabel="Delete Workspace"
          onCancel={() => setDeletingWorkspace(null)}
          onConfirm={async () => {
            await onPersist({
              ...data,
              workspaces: data.workspaces.filter((w) => w.id !== deletingWorkspace.id)
            });
            setDeletingWorkspace(null);
          }}
        />
      )}

      {importWorkspace && (
        <ImportCodeWorkspaceModal
          parsed={importWorkspace}
          workspaces={data.workspaces}
          categories={data.categories}
          statuses={data.statuses}
          ides={data.ides}
          onClose={() => setImportWorkspace(null)}
          onImport={async (newProjects) => {
            await onPersist({ ...data, projects: [...newProjects, ...data.projects] });
            setImportWorkspace(null);
            notify(`Imported ${newProjects.length} project(s) from ${importWorkspace.name}.`);
          }}
        />
      )}
    </div>
  );
}

function CategoryEditorModal({
  category,
  onClose,
  onSave
}: {
  category: ProjectCategory;
  onClose: () => void;
  onSave: (updated: ProjectCategory) => Promise<void>;
}) {
  const [name, setName] = useState(category.name);
  const [icon, setIcon] = useState(category.icon);

  return (
    <div className="modal-backdrop" onClick={onClose}>
      <div className="modal-panel" style={{ width: 440 }} onClick={(e) => e.stopPropagation()}>
        <h3 style={{ margin: "0 0 14px" }}>Edit Category</h3>
        <div style={{ display: "flex", flexDirection: "column", gap: 10 }}>
          <input className="input" placeholder="Category Name" value={name} onChange={(e) => setName(e.target.value)} />
          <select className="input" value={icon} onChange={(e) => setIcon(e.target.value)}>
            {CATEGORY_ICON_OPTIONS.map((opt) => (
              <option key={opt.symbol} value={opt.symbol}>
                {opt.label}
              </option>
            ))}
          </select>
        </div>
        <div className="row-between" style={{ marginTop: 18, justifyContent: "flex-end" }}>
          <button className="btn" onClick={onClose}>
            Cancel
          </button>
          <button
            className="btn btn-primary"
            disabled={!name.trim()}
            onClick={() => void onSave({ ...category, name: name.trim(), icon })}
          >
            Save
          </button>
        </div>
      </div>
    </div>
  );
}

function StatusEditorModal({
  status,
  onClose,
  onSave
}: {
  status: ProjectStatusItem;
  onClose: () => void;
  onSave: (updated: ProjectStatusItem) => Promise<void>;
}) {
  const [name, setName] = useState(status.name);
  const [icon, setIcon] = useState(status.icon);
  const [colorHex, setColorHex] = useState(status.colorHex);
  const [isArchived, setIsArchived] = useState(status.isArchived);

  return (
    <div className="modal-backdrop" onClick={onClose}>
      <div className="modal-panel" style={{ width: 440 }} onClick={(e) => e.stopPropagation()}>
        <h3 style={{ margin: "0 0 14px" }}>Edit Status</h3>
        <div style={{ display: "flex", flexDirection: "column", gap: 10 }}>
          <input className="input" placeholder="Status Name" value={name} onChange={(e) => setName(e.target.value)} />
          <select className="input" value={icon} onChange={(e) => setIcon(e.target.value)}>
            {STATUS_ICON_OPTIONS.map((opt) => (
              <option key={opt.symbol} value={opt.symbol}>
                {opt.label}
              </option>
            ))}
          </select>
          <div style={{ display: "flex", alignItems: "center", gap: 8 }}>
            <span style={{ fontSize: 12.5, color: "var(--text-secondary)" }}>Color:</span>
            {STATUS_COLOR_OPTIONS.map((hex) => (
              <button
                key={hex}
                onClick={() => setColorHex(hex)}
                style={{
                  width: 20,
                  height: 20,
                  borderRadius: 999,
                  background: hex,
                  border: colorHex === hex ? "2.5px solid var(--text-primary)" : "none",
                  cursor: "pointer"
                }}
              />
            ))}
          </div>
          <label style={{ display: "flex", alignItems: "center", gap: 8, fontSize: 13 }}>
            <input type="checkbox" checked={isArchived} onChange={(e) => setIsArchived(e.target.checked)} />
            <span>Hide from normal active views (Archived)</span>
          </label>
        </div>
        <div className="row-between" style={{ marginTop: 18, justifyContent: "flex-end" }}>
          <button className="btn" onClick={onClose}>
            Cancel
          </button>
          <button
            className="btn btn-primary"
            disabled={!name.trim()}
            onClick={() => void onSave({ ...status, name: name.trim(), icon, colorHex, isArchived })}
          >
            Save
          </button>
        </div>
      </div>
    </div>
  );
}

function ImportCodeWorkspaceModal({
  parsed,
  workspaces,
  categories,
  statuses,
  ides,
  onClose,
  onImport
}: {
  parsed: ParsedCodeWorkspace;
  workspaces: Workspace[];
  categories: ProjectCategory[];
  statuses: ProjectStatusItem[];
  ides: DevDockData["ides"];
  onClose: () => void;
  onImport: (projects: Project[]) => Promise<void>;
}) {
  const [workspaceId, setWorkspaceId] = useState(workspaces[0]?.id || "ws-personal");
  const [ideId, setIdeId] = useState(ides.find((i) => i.isAvailable)?.id || ides[0]?.id || "");

  return (
    <div className="modal-backdrop" onClick={onClose}>
      <div className="modal-panel" onClick={(e) => e.stopPropagation()}>
        <h3 style={{ margin: "0 0 8px" }}>Import .code-workspace</h3>
        <p style={{ margin: "0 0 14px", fontSize: 12.5, color: "var(--text-secondary)" }}>
          Found {parsed.folders.length} folder(s) in {parsed.name}.code-workspace.
        </p>
        <div style={{ display: "flex", flexDirection: "column", gap: 10 }}>
          <select className="input" value={workspaceId} onChange={(e) => setWorkspaceId(e.target.value)}>
            {workspaces.map((w) => (
              <option key={w.id} value={w.id}>
                Profile: {w.name}
              </option>
            ))}
          </select>
          <select className="input" value={ideId} onChange={(e) => setIdeId(e.target.value)}>
            {ides.map((i) => (
              <option key={i.id} value={i.id}>
                IDE: {i.name}
              </option>
            ))}
          </select>
          <div style={{ maxHeight: 160, overflowY: "auto", fontSize: 12, color: "var(--text-secondary)" }}>
            {parsed.folders.map((f) => (
              <div key={f.path} style={{ padding: "4px 0" }}>
                <strong>{f.name}</strong> — <span style={{ fontFamily: "monospace" }}>{f.path}</span>
              </div>
            ))}
          </div>
        </div>
        <div className="row-between" style={{ marginTop: 18, justifyContent: "flex-end" }}>
          <button className="btn" onClick={onClose}>
            Cancel
          </button>
          <button
            className="btn btn-primary"
            disabled={parsed.folders.length === 0}
            onClick={() => {
              const now = new Date().toISOString();
              const catId = categories[0]?.id || "cat-1";
              const stId = statuses[2]?.id || statuses[0]?.id || "in_progress";
              const items: Project[] = parsed.folders.map((f, idx) => ({
                id: `proj-${Date.now()}-${idx}`,
                workspaceId,
                name: f.name,
                description: `Imported from ${parsed.name}.code-workspace`,
                notes: "",
                icon: "cube.box.fill",
                directory: f.path,
                categoryId: catId,
                statusId: stId,
                tags: [],
                ideId: ideId || undefined,
                repositories: [],
                deployments: [],
                links: [],
                isFavorite: false,
                createdAt: now,
                updatedAt: now
              }));
              void onImport(items);
            }}
          >
            Import {parsed.folders.length} Folder(s)
          </button>
        </div>
      </div>
    </div>
  );
}

function ConnectedAccountsView({
  data,
  onPersist,
  notify
}: {
  data: DevDockData;
  onPersist: (next: DevDockData) => Promise<void>;
  notify: (msg: string) => void;
}) {
  const [showConnectModal, setShowConnectModal] = useState(false);
  const [isConnectingLocal, setIsConnectingLocal] = useState(false);
  const [localError, setLocalError] = useState<string | null>(null);
  const [localGitUser, setLocalGitUser] = useState<LocalGitUser>({});

  useEffect(() => {
    void window.devdock.getLocalGitUser().then(setLocalGitUser);
    const onKey = (e: KeyboardEvent) => {
      if (e.key === "Escape") setShowConnectModal(false);
    };
    window.addEventListener("keydown", onKey);
    return () => window.removeEventListener("keydown", onKey);
  }, []);

  const connectLocal = async () => {
    setIsConnectingLocal(true);
    setLocalError(null);
    const detected = await window.devdock.detectGitHubAccounts();
    if (detected.length === 0) {
      setLocalError("No active `gh` or Git credential found. Run `gh auth login` in Terminal or add a token manually.");
    } else {
      const merged = [...data.accounts];
      for (const acc of detected) {
        if (!merged.some((a) => a.accountName.toLowerCase() === acc.accountName.toLowerCase())) {
          merged.push(acc);
        }
      }
      await onPersist({ ...data, accounts: merged });
      notify(`Imported ${detected.length} local GitHub account(s).`);
    }
    setIsConnectingLocal(false);
  };

  return (
    <div style={{ display: "flex", flexDirection: "column", gap: 20 }}>
      {/* PageHeader */}
      <div className="row-between">
        <div style={{ display: "flex", alignItems: "center", gap: 14 }}>
          <div
            className="icon-badge"
            style={{ width: 42, height: 42, background: "#6366f120", color: "#6366f1" }}
          >
            <KeyRound size={20} />
          </div>
          <div>
            <h1 style={{ margin: 0, fontSize: 24 }}>Connected Accounts</h1>
            <p style={{ margin: "3px 0 0", fontSize: 13, color: "var(--text-secondary)" }}>
              Use your local Git / GitHub CLI (gh) session or connect a Personal Access Token.
            </p>
          </div>
        </div>
        <div style={{ display: "flex", gap: 8 }}>
          <button className="btn btn-primary" disabled={isConnectingLocal} onClick={() => void connectLocal()}>
            <Terminal size={13} />
            <span>{isConnectingLocal ? "Connecting…" : "Use Local Account"}</span>
          </button>
          <button className="btn" onClick={() => setShowConnectModal(true)}>
            <KeyRound size={13} />
            <span>Add Token</span>
          </button>
        </div>
      </div>

      {/* Local Git Identity Card */}
      <div className="card" style={{ padding: 16 }}>
        <div className="row-between">
          <div style={{ display: "flex", alignItems: "center", gap: 14 }}>
            <div className="icon-badge" style={{ width: 42, height: 42, background: "#14b8a620", color: "#14b8a6" }}>
              <Laptop size={20} />
            </div>
            <div>
              <div style={{ fontSize: 14.5, fontWeight: 600 }}>Local Git Identity</div>
              <div style={{ fontSize: 12, color: "var(--text-secondary)", marginTop: 2 }}>
                {localGitUser.name
                  ? `${localGitUser.name}${localGitUser.email ? ` <${localGitUser.email}>` : ""}`
                  : "No global git user.name configured"}
              </div>
              {localError && (
                <div style={{ fontSize: 11.5, color: "#f97316", marginTop: 3 }}>{localError}</div>
              )}
            </div>
          </div>
          <button className="btn" disabled={isConnectingLocal} onClick={() => void connectLocal()}>
            Import All Local Accounts
          </button>
        </div>
      </div>

      {data.accounts.length === 0 ? (
        <div className="card" style={{ textAlign: "center", padding: 36 }}>
          <KeyRound size={32} style={{ opacity: 0.5, marginBottom: 8 }} />
          <h3 style={{ margin: "0 0 6px" }}>No Connected GitHub Accounts</h3>
          <p style={{ margin: "0 0 16px", fontSize: 13, color: "var(--text-secondary)" }}>
            Click "Use Local Account" to import your existing gh / Git credentials, or add a Personal Access Token.
          </p>
          <button className="btn btn-primary" onClick={() => void connectLocal()}>
            Use Local GitHub Account
          </button>
        </div>
      ) : (
        data.accounts.map((account) => (
          <div key={account.id} className="card" style={{ padding: 16 }}>
            <div className="row-between">
              <div style={{ display: "flex", alignItems: "center", gap: 14 }}>
                <div
                  className="icon-badge"
                  style={{ width: 44, height: 44, background: "#6366f120", color: "#6366f1" }}
                >
                  <User size={20} />
                </div>
                <div>
                  <div style={{ display: "flex", alignItems: "center", gap: 8 }}>
                    <span style={{ fontSize: 16, fontWeight: 600 }}>{account.accountName}</span>
                    <span className="status-pill" style={{ background: "#10b98120", color: "#10b981" }}>
                      <ShieldCheck size={11} />
                      <span>GitHub</span>
                    </span>
                  </div>
                  <div style={{ fontSize: 11, fontFamily: "monospace", color: "var(--text-secondary)", marginTop: 3 }}>
                    Credential Ref: {account.credentialReference || `gh-cli:${account.accountName}`}
                  </div>
                </div>
              </div>
              <button
                className="btn"
                onClick={() =>
                  void onPersist({
                    ...data,
                    accounts: data.accounts.filter((a) => a.id !== account.id)
                  })
                }
              >
                Disconnect
              </button>
            </div>
          </div>
        ))
      )}

      {showConnectModal && (
        <ConnectGitHubModal
          onClose={() => setShowConnectModal(false)}
          onConnect={async (account) => {
            const exists = data.accounts.some(
              (a) => a.accountName.toLowerCase() === account.accountName.toLowerCase()
            );
            const nextAccounts = exists
              ? data.accounts.map((a) =>
                  a.accountName.toLowerCase() === account.accountName.toLowerCase() ? account : a
                )
              : [...data.accounts, account];
            await onPersist({ ...data, accounts: nextAccounts });
            setShowConnectModal(false);
            notify(`Connected @${account.accountName}`);
          }}
        />
      )}
    </div>
  );
}

function ConnectGitHubModal({
  onClose,
  onConnect
}: {
  onClose: () => void;
  onConnect: (account: ConnectedAccount) => Promise<void>;
}) {
  const [accountName, setAccountName] = useState("");
  const [token, setToken] = useState("");
  const [error, setError] = useState<string | null>(null);
  const [isVerifying, setIsVerifying] = useState(false);

  return (
    <div className="modal-backdrop" onClick={onClose}>
      <div className="modal-panel" style={{ width: 460 }} onClick={(e) => e.stopPropagation()}>
        <h3 style={{ margin: "0 0 6px" }}>Connect GitHub Account</h3>
        <p style={{ margin: "0 0 14px", fontSize: 12.5, color: "var(--text-secondary)" }}>
          Add a Personal Access Token (PAT) to link your GitHub account.
        </p>
        <div style={{ display: "flex", flexDirection: "column", gap: 10 }}>
          <input
            className="input"
            placeholder="GitHub username (optional if using PAT)"
            value={accountName}
            onChange={(e) => setAccountName(e.target.value)}
          />
          <input
            type="password"
            className="input"
            placeholder="ghp_... Personal Access Token"
            value={token}
            onChange={(e) => setToken(e.target.value)}
          />
          {error && <div style={{ fontSize: 12, color: "#ef4444" }}>{error}</div>}
        </div>
        <div className="row-between" style={{ marginTop: 18, justifyContent: "flex-end" }}>
          <button className="btn" onClick={onClose}>
            Cancel
          </button>
          <button
            className="btn btn-primary"
            disabled={!token.trim() || isVerifying}
            onClick={async () => {
              setIsVerifying(true);
              setError(null);
              const res = await window.devdock.verifyGitHubToken(token);
              setIsVerifying(false);
              if (!res.ok) {
                setError(res.error || "Invalid GitHub token.");
                return;
              }
              const login = res.login || accountName.trim();
              if (!login) {
                setError("Could not determine GitHub username.");
                return;
              }
              await onConnect({
                id: `pat-${login}`,
                provider: "github",
                accountName: login,
                credentialReference: `token:${login}`,
                isDefault: false
              });
            }}
          >
            {isVerifying ? "Verifying…" : "Verify & Connect"}
          </button>
        </div>
      </div>
    </div>
  );
}
