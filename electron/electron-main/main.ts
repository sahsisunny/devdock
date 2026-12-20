import { app, BrowserWindow, clipboard, dialog, ipcMain, Menu, nativeImage, nativeTheme, shell, Tray } from "electron";
import { execFile, spawn } from "node:child_process";
import fs from "node:fs";
import os from "node:os";
import path from "node:path";
import { promisify } from "node:util";
import type {
  AppearanceMode,
  ConnectedAccount,
  DevDockData,
  GitStatusSummary,
  IDEConfiguration,
  Project,
  ProjectCardStyle,
  ProjectCategory,
  ProjectNote,
  ProjectStatusItem,
  SuggestedDeploymentItem,
  UpdateStatusState,
  WidgetConfiguration,
  WidgetSectionKind
} from "../src/types";
import {
  checkForUpdates,
  downloadAndInstallUpdate,
  getUpdateStatus,
  initUpdaterState
} from "./updater";

const execFileAsync = promisify(execFile);

app.setName("DevDock");
const DATA_DIR = path.join(app.getPath("appData"), "DevDock");
const DATA_FILE = path.join(DATA_DIR, "devdock-store.json");

function loadSharedAppCopy(): {
  defaults?: {
    profiles?: Array<{ name: string; description: string; icon: string; colorHex: string }>;
    categories?: Array<{ name: string; icon: string }>;
    statuses?: Array<{ id: string; name: string; icon: string; colorHex: string; isArchived: boolean; sortOrder: number }>;
  };
} | null {
  const candidates = [
    path.join(process.resourcesPath || "", "app-copy.json"),
    path.join(__dirname, "../../../Resources/app-copy.json"),
    path.join(__dirname, "../../dist/app-copy.json")
  ];
  for (const p of candidates) {
    try {
      if (p && fs.existsSync(p)) {
        return JSON.parse(fs.readFileSync(p, "utf8"));
      }
    } catch {
      // Try next path
    }
  }
  return null;
}

function ensureDataDir(): void {
  fs.mkdirSync(DATA_DIR, { recursive: true });
}

function commandExists(cmd: string): string | undefined {
  const pathEnv = process.env.PATH || "";
  const exts = process.platform === "win32" ? [".exe", ".cmd", ".bat", ""] : [""];
  const dirs = pathEnv.split(path.delimiter).filter(Boolean);
  for (const dir of dirs) {
    for (const ext of exts) {
      const candidate = path.join(dir, `${cmd}${ext}`);
      if (fs.existsSync(candidate)) {
        return candidate;
      }
    }
  }
  return undefined;
}

function firstExisting(paths: string[]): string | undefined {
  return paths.find((p) => fs.existsSync(p));
}

function detectBuiltInIDEs(): IDEConfiguration[] {
  const home = os.homedir();
  const localAppData = process.env.LOCALAPPDATA || path.join(home, "AppData", "Local");
  const programFiles = process.env.ProgramFiles || "C:\\Program Files";

  const specs: Array<{
    id: string;
    name: string;
    cli: string;
    macPaths: string[];
    winPaths: string[];
    linuxPaths: string[];
  }> = [
    {
      id: "builtin-antigravity",
      name: "Antigravity IDE",
      cli: "agy",
      macPaths: [
        "/Applications/Antigravity IDE.app",
        path.join(home, "Applications/Antigravity IDE.app"),
        "/Applications/Antigravity.app"
      ],
      winPaths: [
        path.join(localAppData, "Programs/Antigravity IDE/Antigravity IDE.exe"),
        path.join(programFiles, "Antigravity IDE/Antigravity IDE.exe")
      ],
      linuxPaths: [
        "/usr/bin/antigravity-ide",
        "/opt/antigravity-ide/antigravity-ide",
        path.join(home, ".local/bin/agy")
      ]
    },
    {
      id: "builtin-cursor",
      name: "Cursor",
      cli: "cursor",
      macPaths: ["/Applications/Cursor.app", path.join(home, "Applications/Cursor.app")],
      winPaths: [path.join(localAppData, "Programs/cursor/Cursor.exe")],
      linuxPaths: ["/usr/bin/cursor", "/opt/cursor/cursor", path.join(home, ".local/bin/cursor")]
    },
    {
      id: "builtin-vscode",
      name: "Visual Studio Code",
      cli: "code",
      macPaths: [
        "/Applications/Visual Studio Code.app",
        path.join(home, "Applications/Visual Studio Code.app")
      ],
      winPaths: [
        path.join(localAppData, "Programs/Microsoft VS Code/Code.exe"),
        path.join(programFiles, "Microsoft VS Code/Code.exe")
      ],
      linuxPaths: ["/usr/bin/code", "/snap/bin/code", "/usr/share/code/code"]
    },
    {
      id: "builtin-zed",
      name: "Zed",
      cli: "zed",
      macPaths: ["/Applications/Zed.app"],
      winPaths: [path.join(localAppData, "Programs/Zed/Zed.exe")],
      linuxPaths: ["/usr/bin/zed", path.join(home, ".local/bin/zed")]
    },
    {
      id: "builtin-webstorm",
      name: "WebStorm",
      cli: "webstorm",
      macPaths: ["/Applications/WebStorm.app"],
      winPaths: [path.join(programFiles, "JetBrains/WebStorm/bin/webstorm64.exe")],
      linuxPaths: ["/usr/local/bin/webstorm", "/snap/bin/webstorm"]
    },
    {
      id: "builtin-intellij",
      name: "IntelliJ IDEA",
      cli: "idea",
      macPaths: ["/Applications/IntelliJ IDEA.app", "/Applications/IntelliJ IDEA CE.app"],
      winPaths: [path.join(programFiles, "JetBrains/IntelliJ IDEA/bin/idea64.exe")],
      linuxPaths: ["/usr/local/bin/idea", "/snap/bin/intellij-idea-community"]
    },
    {
      id: "builtin-android-studio",
      name: "Android Studio",
      cli: "studio",
      macPaths: ["/Applications/Android Studio.app"],
      winPaths: [path.join(programFiles, "Android/Android Studio/bin/studio64.exe")],
      linuxPaths: ["/usr/local/android-studio/bin/studio.sh", "/snap/bin/android-studio"]
    }
  ];

  return specs.map((spec) => {
    const candidates =
      process.platform === "darwin"
        ? spec.macPaths
        : process.platform === "win32"
        ? spec.winPaths
        : spec.linuxPaths;

    const appPath = firstExisting(candidates);
    const cliPath = commandExists(spec.cli);
    return {
      id: spec.id,
      name: spec.name,
      applicationPath: appPath ?? cliPath,
      cliCommand: spec.cli,
      isBuiltIn: true,
      isAvailable: Boolean(appPath || cliPath)
    };
  });
}

async function detectGitHubAccounts(): Promise<ConnectedAccount[]> {
  const gh = commandExists("gh");
  if (!gh) return [];
  try {
    const { stdout, stderr } = await execFileAsync(gh, ["auth", "status"]);
    const combined = `${stdout}\n${stderr}`;
    const accounts: ConnectedAccount[] = [];
    const lines = combined.split("\n");
    for (const line of lines) {
      const m = line.match(/Logged in to github\.com account ([^\s(]+)/i);
      if (m && m[1]) {
        const name = m[1].trim();
        if (!accounts.some((a) => a.accountName === name)) {
          accounts.push({
            id: `gh-${name}`,
            provider: "github",
            accountName: name,
            credentialReference: `gh-cli:${name}`,
            isDefault: accounts.length === 0
          });
        }
      }
    }
    return accounts;
  } catch {
    return [];
  }
}

const DEFAULT_CATEGORIES: ProjectCategory[] = (
  loadSharedAppCopy()?.defaults?.categories ?? [
    { name: "Web Development", icon: "globe" },
    { name: "Mobile Application", icon: "iphone" },
    { name: "Backend / API", icon: "server.rack" },
    { name: "Full Stack", icon: "square.stack.3d.up.fill" },
    { name: "AI / Machine Learning", icon: "brain.head.profile" },
    { name: "DSA / Learning", icon: "function" },
    { name: "Automation", icon: "gearshape.2.fill" },
    { name: "Other", icon: "tag.fill" }
  ]
).map((c, idx) => ({ id: `cat-${idx + 1}`, name: c.name, icon: c.icon }));

const DEFAULT_STATUSES: ProjectStatusItem[] = (
  loadSharedAppCopy()?.defaults?.statuses ?? [
    { id: "idea", name: "Idea", icon: "lightbulb.fill", colorHex: "#A855F7", isArchived: false, sortOrder: 0 },
    { id: "planning", name: "Planning", icon: "map.fill", colorHex: "#06B6D4", isArchived: false, sortOrder: 1 },
    { id: "in_progress", name: "In Progress", icon: "hammer.fill", colorHex: "#3B82F6", isArchived: false, sortOrder: 2 },
    { id: "on_hold", name: "On Hold", icon: "pause.circle.fill", colorHex: "#F59E0B", isArchived: false, sortOrder: 3 },
    { id: "completed", name: "Completed", icon: "checkmark.seal.fill", colorHex: "#10B981", isArchived: false, sortOrder: 4 },
    { id: "archived", name: "Archived", icon: "archivebox.fill", colorHex: "#6B7280", isArchived: true, sortOrder: 5 }
  ]
).map((s) => ({
  id: s.id,
  name: s.name,
  icon: s.icon,
  colorHex: s.colorHex,
  isArchived: s.isArchived,
  sortOrder: s.sortOrder
}));

const DEFAULT_WIDGET_CONFIG: WidgetConfiguration = {
  showStatusBarWidget: true,
  maxProjectsInStatusBar: 5,
  statusBarSections: ["most_opened", "favorites", "pinned_notes"],
  statusBarWorkspaceFilterId: null,
  statusBarShowOpenCounts: true,
  statusBarSelectedProjectIds: []
};

const WIDGET_SECTION_ORDER: WidgetSectionKind[] = ["most_opened", "favorites", "recent", "pinned_notes"];

function normalizeSelectedProjectIds(ids?: string[]): string[] {
  if (!Array.isArray(ids)) return [];
  const seen = new Set<string>();
  const unique: string[] = [];
  for (const id of ids) {
    if (typeof id === "string" && !seen.has(id)) {
      seen.add(id);
      unique.push(id);
    }
  }
  return unique;
}

function normalizeProjectsCardStyle(value?: unknown): ProjectCardStyle {
  return value === "Compact" || value === "List" || value === "Default" ? value : "Default";
}

function normalizeWidgetConfig(cfg?: Partial<WidgetConfiguration>): WidgetConfiguration {
  return {
    showStatusBarWidget: cfg?.showStatusBarWidget ?? DEFAULT_WIDGET_CONFIG.showStatusBarWidget,
    maxProjectsInStatusBar: cfg?.maxProjectsInStatusBar ?? DEFAULT_WIDGET_CONFIG.maxProjectsInStatusBar,
    statusBarSections: cfg?.statusBarSections?.length
      ? cfg.statusBarSections
      : DEFAULT_WIDGET_CONFIG.statusBarSections,
    statusBarWorkspaceFilterId: cfg?.statusBarWorkspaceFilterId ?? null,
    statusBarShowOpenCounts: cfg?.statusBarShowOpenCounts ?? DEFAULT_WIDGET_CONFIG.statusBarShowOpenCounts,
    statusBarSelectedProjectIds: normalizeSelectedProjectIds(cfg?.statusBarSelectedProjectIds)
  };
}

function defaultData(): DevDockData {
  const now = new Date().toISOString();
  const profiles = loadSharedAppCopy()?.defaults?.profiles ?? [
    { name: "Personal", description: "Side projects, experiments, and personal tools", icon: "person.fill", colorHex: "#3B82F6" },
    { name: "Office", description: "Work repositories, services, and team apps", icon: "building.2.fill", colorHex: "#8B5CF6" },
    { name: "Freelance", description: "Client deliverables and consulting projects", icon: "briefcase.fill", colorHex: "#10B981" },
    { name: "Learning", description: "Courses, DSA practice, and prototypes", icon: "graduationcap.fill", colorHex: "#F59E0B" }
  ];
  return {
    appearanceMode: "system",
    projectsRootDirectory: "",
    organizeByWorkspace: true,
    projectsGroupByCategory: false,
    projectsCardStyle: "Default",
    widgetConfig: { ...DEFAULT_WIDGET_CONFIG },
    autoCheckUpdates: true,
    workspaces: profiles.map((p) => ({
      id: `ws-${p.name.toLowerCase()}`,
      name: p.name,
      description: p.description,
      icon: p.icon,
      colorHex: p.colorHex,
      isArchived: false,
      createdAt: now,
      updatedAt: now
    })),
    categories: DEFAULT_CATEGORIES,
    statuses: DEFAULT_STATUSES,
    projects: [],
    ides: detectBuiltInIDEs(),
    accounts: []
  };
}

function normalizeProjectNotes(project: Partial<Project>): ProjectNote[] {
  if (Array.isArray(project.projectNotes)) {
    return project.projectNotes;
  }
  const legacy = (project.notes || "").trim();
  if (!legacy || !project.id) return [];
  const now = project.updatedAt || project.createdAt || new Date().toISOString();
  return [
    {
      id: `note-legacy-${project.id}`,
      projectId: project.id,
      title: "Project Notes",
      content: legacy,
      colorHex: "#8B5CF6",
      isPinned: true,
      tags: [],
      createdAt: project.createdAt || now,
      updatedAt: now
    }
  ];
}

function loadStore(): DevDockData {
  ensureDataDir();
  if (!fs.existsSync(DATA_FILE)) {
    const initial = defaultData();
    fs.writeFileSync(DATA_FILE, JSON.stringify(initial, null, 2), "utf8");
    return initial;
  }
  try {
    const raw = fs.readFileSync(DATA_FILE, "utf8");
    const parsed = JSON.parse(raw) as Partial<DevDockData>;
    const detected = detectBuiltInIDEs();
    const customIDEs = (parsed.ides || []).filter((i) => !i.isBuiltIn);
    return {
      appearanceMode: parsed.appearanceMode || "system",
      projectsRootDirectory: parsed.projectsRootDirectory || "",
      organizeByWorkspace: parsed.organizeByWorkspace ?? true,
      projectsGroupByCategory:
        typeof parsed.projectsGroupByCategory === "boolean" ? parsed.projectsGroupByCategory : false,
      projectsCardStyle: normalizeProjectsCardStyle(parsed.projectsCardStyle),
      widgetConfig: normalizeWidgetConfig(parsed.widgetConfig),
      autoCheckUpdates: parsed.autoCheckUpdates ?? true,
      skippedUpdateVersion: parsed.skippedUpdateVersion,
      lastUpdateCheckAt: parsed.lastUpdateCheckAt,
      workspaces: parsed.workspaces || defaultData().workspaces,
      categories: parsed.categories?.length ? parsed.categories : DEFAULT_CATEGORIES,
      statuses: parsed.statuses?.length ? parsed.statuses : DEFAULT_STATUSES,
      projects: (parsed.projects || []).map((p) => ({
        ...p,
        notes: p.notes || "",
        openCount: p.openCount ?? 0,
        projectNotes: normalizeProjectNotes(p),
        icon: p.icon || "cube.box.fill",
        tags: p.tags || [],
        repositories: p.repositories || [],
        deployments: p.deployments || [],
        links: p.links || []
      })),
      ides: [...detected, ...customIDEs],
      accounts: parsed.accounts || []
    };
  } catch {
    return defaultData();
  }
}

function saveStore(data: DevDockData): void {
  ensureDataDir();
  fs.writeFileSync(DATA_FILE, JSON.stringify(data, null, 2), "utf8");
  syncTrayMenu(data);
}

let mainWindow: BrowserWindow | null = null;
let appTray: Tray | null = null;

function resolveAppIconPath(): string {
  const candidates = [
    path.join(process.resourcesPath || "", "app-icon.png"),
    path.join(__dirname, "../../dist/app-icon.png"),
    path.join(__dirname, "../../public/app-icon.png")
  ];
  return candidates.find((p) => p && fs.existsSync(p)) || candidates[1];
}

function focusMainWindow(): BrowserWindow {
  if (mainWindow && !mainWindow.isDestroyed()) {
    if (mainWindow.isMinimized()) mainWindow.restore();
    mainWindow.show();
    mainWindow.focus();
    return mainWindow;
  }
  return createWindow();
}

function launchProjectDirectory(
  directory: string,
  ideId: string | undefined,
  store: DevDockData
): { ok: boolean; error?: string } {
  if (!directory || !fs.existsSync(directory)) {
    return { ok: false, error: `Directory not found: ${directory}` };
  }
  const ide = store.ides.find((i) => i.id === ideId) || store.ides.find((i) => i.isAvailable);
  if (!ide) {
    return { ok: false, error: "No IDE configured or detected." };
  }

  try {
    if (process.platform === "darwin" && ide.applicationPath?.endsWith(".app")) {
      const child = spawn("/usr/bin/open", ["-a", ide.applicationPath, directory], {
        detached: true,
        stdio: "ignore"
      });
      child.unref();
      return { ok: true };
    }

    const targetCmd = ide.applicationPath || (ide.cliCommand ? commandExists(ide.cliCommand) : undefined);
    if (!targetCmd) {
      return { ok: false, error: `${ide.name} executable not found on this system.` };
    }

    const isWinCmdScript = process.platform === "win32" && /\.(cmd|bat)$/i.test(targetCmd);
    const child = isWinCmdScript
      ? spawn("cmd.exe", ["/d", "/s", "/c", targetCmd, directory], {
          detached: true,
          stdio: "ignore",
          windowsVerbatimArguments: false
        })
      : spawn(targetCmd, [directory], {
          detached: true,
          stdio: "ignore"
        });
    child.unref();
    return { ok: true };
  } catch (err) {
    return { ok: false, error: err instanceof Error ? err.message : String(err) };
  }
}

function launchProjectFromTray(projectId: string): void {
  const store = loadStore();
  const project = store.projects.find((p) => p.id === projectId);
  if (!project) return;
  const res = launchProjectDirectory(project.directory, project.ideId, store);
  if (!res.ok) {
    const win = focusMainWindow();
    win.webContents.send("devdock:tray-open-project", project.id);
    return;
  }
  const now = new Date().toISOString();
  const next: DevDockData = {
    ...store,
    projects: store.projects.map((p) =>
      p.id === project.id ? { ...p, openCount: (p.openCount ?? 0) + 1, lastOpenedAt: now, updatedAt: now } : p
    )
  };
  saveStore(next);
  if (mainWindow && !mainWindow.isDestroyed()) {
    mainWindow.webContents.send("devdock:data-updated-from-tray", next);
  }
}

function normalizeExternalUrl(raw?: string | null): string | null {
  const trimmed = (raw || "").trim();
  if (!trimmed) return null;
  const candidate = /^https?:\/\//i.test(trimmed)
    ? trimmed
    : !/^[a-zA-Z][a-zA-Z0-9+.-]*:/.test(trimmed) && trimmed.includes(".")
      ? `https://${trimmed}`
      : "";
  if (!candidate) return null;
  try {
    const parsed = new URL(candidate);
    if (parsed.protocol !== "https:" && parsed.protocol !== "http:") return null;
    if (!parsed.hostname) return null;
    return parsed.toString();
  } catch {
    return null;
  }
}

async function safeOpenExternal(raw?: string | null): Promise<void> {
  const safe = normalizeExternalUrl(raw);
  if (!safe) return;
  await shell.openExternal(safe);
}

function resolveProjectRepoUrl(p: Project): string | null {
  const primary = p.repositories.find((r) => r.isPrimary) || p.repositories[0];
  if (primary?.repositoryUrl) return normalizeExternalUrl(primary.repositoryUrl);
  const ghLink = p.links.find((l) => l.type === "Repository");
  return normalizeExternalUrl(ghLink?.url);
}

function resolveProjectLandingUrl(p: Project): string | null {
  const explicit = normalizeExternalUrl(p.landingPageUrl);
  if (explicit) return explicit;
  const webDeployments = p.deployments.filter((d) => {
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
  const liveLink = p.links.find((l) => /landing|website|live/i.test(l.title));
  return normalizeExternalUrl(liveLink?.url);
}

function syncTrayMenu(data: DevDockData): void {
  const cfg = normalizeWidgetConfig(data.widgetConfig);
  if (!cfg.showStatusBarWidget) {
    if (appTray) {
      appTray.destroy();
      appTray = null;
    }
    return;
  }

  if (!appTray) {
    const icon = nativeImage.createFromPath(resolveAppIconPath()).resize({ width: 18, height: 18 });
    appTray = new Tray(icon);
    appTray.setToolTip("DevDock — Quick Launcher");
  }

  const archivedStatusIds = new Set(data.statuses.filter((s) => s.isArchived).map((s) => s.id));
  const activeProjects = data.projects.filter(
    (p) => !archivedStatusIds.has(p.statusId) && (!cfg.statusBarWorkspaceFilterId || p.workspaceId === cfg.statusBarWorkspaceFilterId)
  );
  const limit = Math.max(1, cfg.maxProjectsInStatusBar);

  const projectLabel = (p: Project): string =>
    cfg.statusBarShowOpenCounts ? `${p.name} (${p.openCount ?? 0}×)` : p.name;

  const projectMenuItem = (p: Project): Electron.MenuItemConstructorOptions => {
    const repoUrl = resolveProjectRepoUrl(p);
    const landingUrl = resolveProjectLandingUrl(p);
    return {
      label: projectLabel(p),
      submenu: [
        {
          label: "Open in IDE",
          click: () => launchProjectFromTray(p.id)
        },
        {
          label: "Open Repository",
          enabled: Boolean(repoUrl),
          click: () => {
            if (repoUrl) void shell.openExternal(repoUrl);
          }
        },
        {
          label: "Open Landing Page",
          enabled: Boolean(landingUrl),
          click: () => {
            if (landingUrl) void shell.openExternal(landingUrl);
          }
        }
      ]
    };
  };

  const menuTemplate: Electron.MenuItemConstructorOptions[] = [
    {
      label: "Open DevDock",
      click: () => {
        focusMainWindow();
      }
    },
    {
      label: "Widget Settings…",
      click: () => {
        const win = focusMainWindow();
        win.webContents.send("devdock:tray-open-settings");
      }
    }
  ];

  const seenProjectIds = new Set<string>();
  const selectedList: Project[] = [];
  for (const id of cfg.statusBarSelectedProjectIds) {
    if (seenProjectIds.has(id)) continue;
    const project = data.projects.find((p) => p.id === id);
    if (project) {
      seenProjectIds.add(project.id);
      selectedList.push(project);
    }
  }

  if (selectedList.length > 0) {
    menuTemplate.push({ type: "separator" }, { label: "Selected Projects", enabled: false });
    for (const p of selectedList) {
      menuTemplate.push(projectMenuItem(p));
    }
  }

  const sectionSet = new Set(cfg.statusBarSections);
  const orderedSections = WIDGET_SECTION_ORDER.filter((section) => sectionSet.has(section));

  for (const section of orderedSections) {
    if (section === "most_opened") {
      const items = activeProjects
        .filter((p) => !seenProjectIds.has(p.id))
        .sort((a, b) => {
          const diff = (b.openCount ?? 0) - (a.openCount ?? 0);
          if (diff !== 0) return diff;
          return (b.lastOpenedAt || b.updatedAt).localeCompare(a.lastOpenedAt || a.updatedAt);
        })
        .slice(0, limit);
      if (items.length > 0) {
        for (const p of items) seenProjectIds.add(p.id);
        menuTemplate.push({ type: "separator" }, { label: "Most Opened", enabled: false });
        for (const p of items) {
          menuTemplate.push(projectMenuItem(p));
        }
      }
    } else if (section === "favorites") {
      const items = activeProjects
        .filter((p) => p.isFavorite && !seenProjectIds.has(p.id))
        .sort((a, b) => (b.lastOpenedAt || b.updatedAt).localeCompare(a.lastOpenedAt || a.updatedAt))
        .slice(0, limit);
      if (items.length > 0) {
        for (const p of items) seenProjectIds.add(p.id);
        menuTemplate.push({ type: "separator" }, { label: "Favorites", enabled: false });
        for (const p of items) {
          menuTemplate.push(projectMenuItem(p));
        }
      }
    } else if (section === "recent") {
      const items = activeProjects
        .filter((p) => !seenProjectIds.has(p.id))
        .sort((a, b) => (b.lastOpenedAt || b.updatedAt).localeCompare(a.lastOpenedAt || a.updatedAt))
        .slice(0, limit);
      if (items.length > 0) {
        for (const p of items) seenProjectIds.add(p.id);
        menuTemplate.push({ type: "separator" }, { label: "Recently Opened", enabled: false });
        for (const p of items) {
          menuTemplate.push(projectMenuItem(p));
        }
      }
    } else if (section === "pinned_notes") {
      const pairs: Array<{ note: ProjectNote; project: Project }> = [];
      for (const p of activeProjects) {
        for (const note of p.projectNotes || []) {
          if (note.isPinned) pairs.push({ note, project: p });
        }
      }
      pairs.sort((a, b) => b.note.updatedAt.localeCompare(a.note.updatedAt));
      const sliced = pairs.slice(0, Math.min(limit, 5));
      if (sliced.length > 0) {
        menuTemplate.push({ type: "separator" }, { label: "Pinned Notes (Copy)", enabled: false });
        for (const { note, project } of sliced) {
          menuTemplate.push({
            label: `${note.title || "Note"} · ${project.name}`,
            click: () => {
              clipboard.writeText(note.content.trim() || note.title);
            }
          });
        }
      }
    }
  }

  appTray.setContextMenu(Menu.buildFromTemplate(menuTemplate));
}

function createWindow(): BrowserWindow {
  const win = new BrowserWindow({
    width: 1220,
    height: 780,
    minWidth: 980,
    minHeight: 640,
    title: "DevDock",
    icon: resolveAppIconPath(),
    backgroundColor: nativeTheme.shouldUseDarkColors ? "#18181b" : "#f5f5f7",
    titleBarStyle: process.platform === "darwin" ? "hiddenInset" : "default",
    webPreferences: {
      preload: path.join(__dirname, "preload.js"),
      contextIsolation: true,
      nodeIntegration: false,
      sandbox: true
    }
  });

  win.webContents.setWindowOpenHandler(({ url }) => {
    void safeOpenExternal(url);
    return { action: "deny" };
  });

  win.webContents.on("will-navigate", (event, url) => {
    const devUrl = process.env.VITE_DEV_SERVER_URL;
    const isAllowedDev = Boolean(devUrl && url.startsWith(devUrl));
    const isLocalApp = url.startsWith("file://");
    if (!isAllowedDev && !isLocalApp) {
      event.preventDefault();
      void safeOpenExternal(url);
    }
  });

  mainWindow = win;
  win.on("closed", () => {
    if (mainWindow === win) {
      mainWindow = null;
    }
  });

  if (process.env.VITE_DEV_SERVER_URL) {
    void win.loadURL(process.env.VITE_DEV_SERVER_URL);
  } else {
    void win.loadFile(path.join(__dirname, "../../dist/index.html"));
  }
  return win;
}

const gotSingleInstanceLock = app.requestSingleInstanceLock();
if (!gotSingleInstanceLock) {
  app.quit();
} else {
  app.on("second-instance", () => {
    focusMainWindow();
  });
}

app.whenReady().then(() => {
  if (!gotSingleInstanceLock) return;
  const initial = loadStore();
  nativeTheme.themeSource = initial.appearanceMode;
  initUpdaterState(app.getVersion(), initial.lastUpdateCheckAt);
  createWindow();
  syncTrayMenu(initial);

  if (initial.autoCheckUpdates !== false) {
    const lastMs = initial.lastUpdateCheckAt ? Date.parse(initial.lastUpdateCheckAt) : 0;
    const sixHoursMs = 6 * 60 * 60 * 1000;
    if (!lastMs || Number.isNaN(lastMs) || Date.now() - lastMs >= sixHoursMs) {
      setTimeout(() => {
        const latest = loadStore();
        void checkForUpdates({
          currentVersion: app.getVersion(),
          userInitiated: false,
          skippedVersion: latest.skippedUpdateVersion,
          onCheckedAt: (iso) => {
            const cur = loadStore();
            saveStore({ ...cur, lastUpdateCheckAt: iso });
          },
          onNotifyWindow: (state: UpdateStatusState) => {
            mainWindow?.webContents.send("devdock:update-status", state);
          }
        });
      }, 2500);
    }
  }

  app.on("activate", () => {
    if (BrowserWindow.getAllWindows().length === 0) {
      createWindow();
    } else {
      focusMainWindow();
    }
  });
});

app.on("window-all-closed", () => {
  if (process.platform !== "darwin") {
    app.quit();
  }
});

ipcMain.on("devdock:get-version", (event) => {
  event.returnValue = app.getVersion();
});

ipcMain.on("devdock:get-data-path", (event) => {
  event.returnValue = DATA_FILE;
});

ipcMain.handle("devdock:load-data", () => loadStore());

ipcMain.handle("devdock:save-data", (_event, data: DevDockData) => {
  saveStore(data);
});

ipcMain.handle("devdock:set-appearance", (_event, mode: AppearanceMode) => {
  nativeTheme.themeSource = mode;
});

ipcMain.handle("devdock:detect-ides", () => detectBuiltInIDEs());

ipcMain.handle("devdock:detect-github-accounts", () => detectGitHubAccounts());

ipcMain.handle("devdock:get-local-git-user", async () => {
  try {
    const [{ stdout: nameOut }, { stdout: emailOut }] = await Promise.all([
      execFileAsync("git", ["config", "--global", "user.name"]).catch(() => ({ stdout: "" })),
      execFileAsync("git", ["config", "--global", "user.email"]).catch(() => ({ stdout: "" }))
    ]);
    return {
      name: nameOut.trim() || undefined,
      email: emailOut.trim() || undefined
    };
  } catch {
    return {};
  }
});

ipcMain.handle("devdock:verify-github-token", async (_event, token: string) => {
  try {
    const res = await fetch("https://api.github.com/user", {
      headers: {
        Authorization: `Bearer ${token.trim()}`,
        Accept: "application/vnd.github+json",
        "User-Agent": "DevDock"
      }
    });
    if (!res.ok) {
      return { ok: false, error: `GitHub returned HTTP ${res.status}` };
    }
    const body = (await res.json()) as { login?: string };
    return { ok: true, login: body.login };
  } catch (err) {
    return { ok: false, error: err instanceof Error ? err.message : String(err) };
  }
});

ipcMain.handle("devdock:launch-project", async (_event, directory: string, ideId?: string) => {
  return launchProjectDirectory(directory, ideId, loadStore());
});

ipcMain.handle("devdock:open-folder", async (_event, directory: string) => {
  if (directory && fs.existsSync(directory)) {
    await shell.openPath(directory);
  }
});

ipcMain.handle("devdock:reveal-file", (_event, filePath: string) => {
  if (filePath && fs.existsSync(filePath)) {
    shell.showItemInFolder(filePath);
  }
});

ipcMain.handle("devdock:open-terminal", async (_event, directory: string) => {
  if (!directory || !fs.existsSync(directory)) return;
  if (process.platform === "darwin") {
    spawn("/usr/bin/open", ["-a", "Terminal", directory], { detached: true, stdio: "ignore" }).unref();
  } else if (process.platform === "win32") {
    spawn("cmd.exe", ["/c", "start", "cmd.exe"], {
      cwd: directory,
      detached: true,
      stdio: "ignore"
    }).unref();
  } else {
    const candidates: Array<{ bin: string; args: (dir: string) => string[] }> = [
      { bin: "gnome-terminal", args: (dir) => ["--working-directory", dir] },
      { bin: "konsole", args: (dir) => ["--workdir", dir] },
      { bin: "xfce4-terminal", args: (dir) => ["--working-directory", dir] },
      { bin: "x-terminal-emulator", args: () => [] },
      { bin: "xterm", args: () => [] }
    ];
    const match = candidates.find((c) => Boolean(commandExists(c.bin)));
    if (match) {
      spawn(match.bin, match.args(directory), {
        cwd: directory,
        detached: true,
        stdio: "ignore"
      }).unref();
    }
  }
});

ipcMain.handle("devdock:pick-directory", async () => {
  const res = await dialog.showOpenDialog({
    properties: ["openDirectory", "createDirectory"]
  });
  return res.canceled ? null : res.filePaths[0] ?? null;
});

ipcMain.handle("devdock:pick-executable", async () => {
  const res = await dialog.showOpenDialog({
    properties: ["openFile"],
    filters:
      process.platform === "win32"
        ? [{ name: "Applications", extensions: ["exe", "cmd", "bat"] }]
        : undefined
  });
  return res.canceled ? null : res.filePaths[0] ?? null;
});

ipcMain.handle("devdock:pick-code-workspace", async () => {
  const res = await dialog.showOpenDialog({
    title: "Select .code-workspace file",
    properties: ["openFile"],
    filters: [{ name: "Workspace", extensions: ["code-workspace", "json"] }]
  });
  if (res.canceled || !res.filePaths[0]) return null;
  try {
    const filePath = res.filePaths[0];
    const raw = fs.readFileSync(filePath, "utf8");
    const cleaned = raw.replace(/\/\/.*$/gm, "").replace(/,\s*([}\]])/g, "$1");
    const parsed = JSON.parse(cleaned) as { folders?: Array<{ path: string; name?: string }> };
    const baseDir = path.dirname(filePath);
    const folders = (parsed.folders || []).map((f) => {
      const resolved = path.isAbsolute(f.path) ? f.path : path.resolve(baseDir, f.path);
      return {
        name: f.name || path.basename(resolved),
        path: resolved
      };
    });
    return {
      filePath,
      name: path.basename(filePath, ".code-workspace"),
      folders
    };
  } catch {
    return null;
  }
});

ipcMain.handle("devdock:inspect-git", async (_event, directory: string): Promise<GitStatusSummary> => {
  if (!directory || !fs.existsSync(path.join(directory, ".git"))) {
    return { isGitRepo: false, dirtyCount: 0 };
  }
  try {
    const [{ stdout: branchOut }, { stdout: statusOut }, { stdout: remoteOut }] = await Promise.all([
      execFileAsync("git", ["-C", directory, "rev-parse", "--abbrev-ref", "HEAD"]),
      execFileAsync("git", ["-C", directory, "status", "--porcelain"]),
      execFileAsync("git", ["-C", directory, "remote", "get-url", "origin"]).catch(() => ({ stdout: "" }))
    ]);
    const dirtyCount = statusOut.split("\n").filter((l) => l.trim().length > 0).length;
    return {
      isGitRepo: true,
      branch: branchOut.trim() || undefined,
      remoteUrl: remoteOut.trim() || undefined,
      dirtyCount
    };
  } catch {
    return { isGitRepo: true, dirtyCount: 0 };
  }
});

const GITHUB_REPO_RE = /^[A-Za-z0-9_.-]+\/[A-Za-z0-9_.-]+$/;

ipcMain.handle("devdock:fetch-github-repo-data", async (_event, fullName: string) => {
  try {
    const clean = fullName.replace(/^https?:\/\/github\.com\//, "").replace(/\.git$/, "").trim();
    if (!GITHUB_REPO_RE.test(clean)) {
      return { prs: [], issues: [], commits: [], error: "Invalid GitHub repository format." };
    }
    const headers = {
      Accept: "application/vnd.github+json",
      "User-Agent": "DevDock"
    };
    const [prsRes, issuesRes, commitsRes] = await Promise.all([
      fetch(`https://api.github.com/repos/${clean}/pulls?state=all&per_page=20`, { headers }),
      fetch(`https://api.github.com/repos/${clean}/issues?state=all&per_page=20`, { headers }),
      fetch(`https://api.github.com/repos/${clean}/commits?per_page=20`, { headers })
    ]);
    if (!prsRes.ok) {
      return { prs: [], issues: [], commits: [], error: `GitHub API returned HTTP ${prsRes.status}` };
    }
    const prs = (await prsRes.json()) as unknown[];
    const rawIssues = issuesRes.ok ? ((await issuesRes.json()) as Array<{ pull_request?: unknown }>) : [];
    const issues = rawIssues.filter((i) => !i.pull_request);
    const commits = commitsRes.ok ? ((await commitsRes.json()) as unknown[]) : [];
    return { prs, issues, commits };
  } catch (err) {
    return {
      prs: [],
      issues: [],
      commits: [],
      error: err instanceof Error ? err.message : String(err)
    };
  }
});

async function resolveGitHubAuthHeaders(): Promise<Record<string, string>> {
  const headers: Record<string, string> = {
    Accept: "application/vnd.github+json",
    "User-Agent": "DevDock"
  };
  const gh = commandExists("gh");
  if (gh) {
    try {
      const { stdout } = await execFileAsync(gh, ["auth", "token"]);
      const token = stdout.trim();
      if (token) {
        headers.Authorization = `Bearer ${token}`;
      }
    } catch {
      // Fall back to unauthenticated request
    }
  }
  return headers;
}

ipcMain.handle("devdock:fetch-github-workflows", async (_event, fullName: string) => {
  try {
    const clean = fullName.replace(/^https?:\/\/github\.com\//, "").replace(/\.git$/, "").trim();
    if (!GITHUB_REPO_RE.test(clean)) {
      return { runs: [], error: "Invalid GitHub repository format." };
    }
    const headers = await resolveGitHubAuthHeaders();
    const res = await fetch(`https://api.github.com/repos/${clean}/actions/runs?per_page=15`, { headers });
    if (!res.ok) {
      return { runs: [], error: `GitHub API returned HTTP ${res.status}` };
    }
    const body = (await res.json()) as { workflow_runs?: unknown[] };
    return { runs: body.workflow_runs || [] };
  } catch (err) {
    return {
      runs: [],
      error: err instanceof Error ? err.message : String(err)
    };
  }
});

function readLimitedUTF8(filePath: string, maxBytes = 12288): string | null {
  try {
    if (!fs.existsSync(filePath) || !fs.statSync(filePath).isFile()) return null;
    const fd = fs.openSync(filePath, "r");
    try {
      const buf = Buffer.alloc(maxBytes);
      const read = fs.readSync(fd, buf, 0, maxBytes, 0);
      return buf.subarray(0, read).toString("utf8");
    } finally {
      fs.closeSync(fd);
    }
  } catch {
    return null;
  }
}

ipcMain.handle(
  "devdock:suggest-deployments",
  async (
    _event,
    directory: string,
    projectName: string,
    categoryName: string,
    repoUrls: string[],
    existingUrls: string[]
  ): Promise<SuggestedDeploymentItem[]> => {
    const suggestions: SuggestedDeploymentItem[] = [];
    const safeSlug =
      projectName
        .toLowerCase()
        .replace(/[^a-z0-9\s-]/g, "")
        .trim()
        .replace(/\s+/g, "-") || "app";
    const packageSlug = safeSlug.replace(/-/g, "");
    let hasDetectedHosting = false;
    let hasDetectedDistribution = false;

    const primaryRepoUrl = repoUrls[0]?.replace(/\/+$/, "");
    let repoFullName = "";
    if (primaryRepoUrl) {
      repoFullName = primaryRepoUrl.replace(/^https?:\/\/github\.com\//, "").replace(/\.git$/, "");
      suggestions.push({
        name: "GitHub Actions",
        environmentType: "CI/CD",
        provider: "GitHub Actions",
        url: `${primaryRepoUrl}/actions`,
        reason: `Workflows in ${repoFullName}`,
        needsUserURL: false
      });
      suggestions.push({
        name: "GitHub Releases",
        environmentType: "Distribution",
        provider: "GitHub Releases",
        url: `${primaryRepoUrl}/releases`,
        reason: `Releases in ${repoFullName}`,
        needsUserURL: false
      });
      hasDetectedDistribution = true;
    }

    if (directory && fs.existsSync(directory)) {
      const workflowsDir = path.join(directory, ".github", "workflows");
      let workflowFiles: string[] = [];
      try {
        workflowFiles = fs
          .readdirSync(workflowsDir)
          .filter((f) => f.endsWith(".yml") || f.endsWith(".yaml"))
          .sort();
      } catch {
        workflowFiles = [];
      }

      let workflowBlob = "";
      for (const wf of workflowFiles.slice(0, 8)) {
        const text = readLimitedUTF8(path.join(workflowsDir, wf), 8192);
        if (text) workflowBlob += `\n${text.toLowerCase()}`;
      }

      if (workflowBlob.includes("deploy-pages") || workflowBlob.includes("github-pages")) {
        const [owner, repo] = repoFullName.split("/");
        suggestions.push({
          name: "GitHub Pages",
          environmentType: "Production",
          provider: "Deployed URL",
          url: owner && repo ? `https://${owner.toLowerCase()}.github.io/${repo}` : `https://${safeSlug}.github.io`,
          reason: "Detected GitHub Pages workflow",
          needsUserURL: !owner || !repo
        });
        hasDetectedHosting = true;
      }

      if (workflowBlob.includes("upload-google-play") || workflowBlob.includes("fastlane supply")) {
        suggestions.push({
          name: "Google Play Store",
          environmentType: "Play Store",
          provider: "Google Play Store",
          url: `https://play.google.com/store/apps/details?id=com.example.${packageSlug}`,
          reason: "Detected Play Store deploy workflow",
          needsUserURL: true
        });
        hasDetectedDistribution = true;
      }

      if (workflowBlob.includes("upload-testflight") || workflowBlob.includes("pilot")) {
        suggestions.push({
          name: "TestFlight Beta",
          environmentType: "Preview",
          provider: "TestFlight",
          url: "https://testflight.apple.com",
          reason: "Detected TestFlight workflow",
          needsUserURL: true
        });
        hasDetectedDistribution = true;
      }

      const cnameRaw = readLimitedUTF8(path.join(directory, "CNAME"), 512);
      const cnameLine = cnameRaw?.split(/\r?\n/)[0]?.trim();
      if (cnameLine && !cnameLine.includes(" ")) {
        suggestions.push({
          name: "Custom Domain",
          environmentType: "Production",
          provider: "Deployed URL",
          url: cnameLine.startsWith("http") ? cnameLine : `https://${cnameLine}`,
          reason: "Extracted from CNAME",
          needsUserURL: false
        });
        hasDetectedHosting = true;
      }

      for (const pkgRel of ["package.json", path.join("web", "package.json")]) {
        const pkgText = readLimitedUTF8(path.join(directory, pkgRel), 16384);
        if (!pkgText) continue;
        try {
          const pkg = JSON.parse(pkgText) as {
            homepage?: string;
            dependencies?: Record<string, string>;
            devDependencies?: Record<string, string>;
          };
          if (pkg.homepage && /^https?:\/\//i.test(pkg.homepage) && !pkg.homepage.includes("github.com")) {
            suggestions.push({
              name: pkgRel.startsWith("web") ? "Web Landing Page" : "Live Website",
              environmentType: "Production",
              provider: "Deployed URL",
              url: pkg.homepage,
              reason: `Extracted homepage from ${pkgRel}`,
              needsUserURL: false
            });
            hasDetectedHosting = true;
          }
          const allDeps = { ...pkg.dependencies, ...pkg.devDependencies };
          if (allDeps.vercel && !fs.existsSync(path.join(directory, "vercel.json"))) {
            suggestions.push({
              name: "Vercel Production",
              environmentType: "Production",
              provider: "Vercel",
              url: `https://${safeSlug}.vercel.app`,
              reason: "Detected Vercel dependency",
              needsUserURL: true
            });
            hasDetectedHosting = true;
          }
          if (allDeps["netlify-cli"] && !fs.existsSync(path.join(directory, "netlify.toml"))) {
            suggestions.push({
              name: "Netlify Production",
              environmentType: "Production",
              provider: "Netlify",
              url: `https://${safeSlug}.netlify.app`,
              reason: "Detected Netlify CLI dependency",
              needsUserURL: true
            });
            hasDetectedHosting = true;
          }
        } catch {
          // Ignore invalid JSON
        }
      }

      if (fs.existsSync(path.join(directory, "vercel.json"))) {
        suggestions.push({
          name: "Vercel Production",
          environmentType: "Production",
          provider: "Vercel",
          url: `https://${safeSlug}.vercel.app`,
          reason: "Detected vercel.json",
          needsUserURL: true
        });
        hasDetectedHosting = true;
      }

      if (fs.existsSync(path.join(directory, "netlify.toml")) || fs.existsSync(path.join(directory, "web", "netlify.toml"))) {
        suggestions.push({
          name: "Netlify Production",
          environmentType: "Production",
          provider: "Netlify",
          url: `https://${safeSlug}.netlify.app`,
          reason: "Detected netlify.toml",
          needsUserURL: true
        });
        hasDetectedHosting = true;
      }

      if (fs.existsSync(path.join(directory, "fly.toml"))) {
        suggestions.push({
          name: "Fly.io Production",
          environmentType: "Production",
          provider: "Fly.io",
          url: `https://${safeSlug}.fly.dev`,
          reason: "Detected fly.toml",
          needsUserURL: true
        });
        hasDetectedHosting = true;
      }

      if (fs.existsSync(path.join(directory, "render.yaml"))) {
        suggestions.push({
          name: "Render Production",
          environmentType: "Production",
          provider: "Render",
          url: `https://${safeSlug}.onrender.com`,
          reason: "Detected render.yaml",
          needsUserURL: true
        });
        hasDetectedHosting = true;
      }

      if (fs.existsSync(path.join(directory, "railway.json")) || fs.existsSync(path.join(directory, "railway.toml"))) {
        suggestions.push({
          name: "Railway Production",
          environmentType: "Production",
          provider: "Railway",
          url: `https://${safeSlug}.up.railway.app`,
          reason: "Detected Railway config",
          needsUserURL: true
        });
        hasDetectedHosting = true;
      }

      // Android / Google Play Store detection
      const gradleCandidates = [
        path.join(directory, "android", "app", "build.gradle.kts"),
        path.join(directory, "android", "app", "build.gradle"),
        path.join(directory, "app", "build.gradle.kts"),
        path.join(directory, "app", "build.gradle")
      ];
      let androidId: string | null = null;
      for (const gPath of gradleCandidates) {
        const txt = readLimitedUTF8(gPath, 16384);
        if (!txt) continue;
        const m = txt.match(/applicationId\s*=?\s*["']([A-Za-z0-9_.]+)["']/);
        if (m?.[1]) {
          androidId = m[1];
          break;
        }
      }
      if (androidId || fs.existsSync(path.join(directory, "android"))) {
        const pkgId = androidId || `com.example.${packageSlug}`;
        suggestions.push({
          name: "Google Play Store",
          environmentType: "Play Store",
          provider: "Google Play Store",
          url: `https://play.google.com/store/apps/details?id=${pkgId}`,
          reason: androidId ? `Detected applicationId ${androidId}` : "Detected Android project",
          needsUserURL: !androidId
        });
        hasDetectedDistribution = true;
      }

      // Apple App Store / TestFlight detection
      const isAppleProject =
        fs.existsSync(path.join(directory, "ios")) ||
        fs.existsSync(path.join(directory, "Package.swift")) ||
        (() => {
          try {
            return fs.readdirSync(directory).some((f) => f.endsWith(".xcodeproj") || f.endsWith(".xcworkspace"));
          } catch {
            return false;
          }
        })();
      if (isAppleProject) {
        suggestions.push({
          name: "App Store",
          environmentType: "App Store",
          provider: "App Store",
          url: "https://apps.apple.com",
          reason: "Detected Apple / iOS / macOS project",
          needsUserURL: true
        });
        suggestions.push({
          name: "TestFlight Beta",
          environmentType: "Preview",
          provider: "TestFlight",
          url: "https://testflight.apple.com",
          reason: "Apple beta distribution",
          needsUserURL: true
        });
        hasDetectedDistribution = true;
      }

      // README live link extraction
      const readme = readLimitedUTF8(path.join(directory, "README.md"), 16384);
      if (readme) {
        const urls = readme.match(/https?:\/\/[^\s)>\]"']+/g) || [];
        const liveUrl = urls.find((u) => {
          const low = u.toLowerCase();
          return (
            !low.includes("github.com") &&
            !low.includes("localhost") &&
            !low.includes("127.0.0.1") &&
            !low.includes("img.shields.io") &&
            !low.includes("badge") &&
            !low.endsWith(".svg") &&
            !low.endsWith(".png")
          );
        });
        if (liveUrl) {
          suggestions.push({
            name: "Deployed URL",
            environmentType: "Production",
            provider: "Deployed URL",
            url: liveUrl.replace(/[.,;]+$/, ""),
            reason: "Extracted live URL from README.md",
            needsUserURL: false
          });
          hasDetectedHosting = true;
        }
      }
    }

    const catLow = categoryName.toLowerCase();
    if (!hasDetectedDistribution && (catLow.includes("mobile") || catLow.includes("ios") || catLow.includes("android"))) {
      suggestions.push({
        name: "Google Play Store",
        environmentType: "Play Store",
        provider: "Google Play Store",
        url: `https://play.google.com/store/apps/details?id=com.example.${packageSlug}`,
        reason: "Mobile app distribution",
        needsUserURL: true
      });
      suggestions.push({
        name: "App Store",
        environmentType: "App Store",
        provider: "App Store",
        url: "https://apps.apple.com",
        reason: "iOS / macOS App Store listing",
        needsUserURL: true
      });
    }

    if (!hasDetectedHosting) {
      suggestions.push({
        name: "Deployed URL",
        environmentType: "Production",
        provider: "Deployed URL",
        url: `https://${safeSlug}.com`,
        reason: "Production website or landing page",
        needsUserURL: true
      });
    }

    const existingNormalized = new Set(existingUrls.map((u) => u.trim().replace(/\/+$/, "").toLowerCase()));
    const seen = new Set<string>();
    return suggestions.filter((s) => {
      const key = `${s.name.toLowerCase()}|${s.url.trim().replace(/\/+$/, "").toLowerCase()}`;
      const normUrl = s.url.trim().replace(/\/+$/, "").toLowerCase();
      if (existingNormalized.has(normUrl) || seen.has(key)) return false;
      seen.add(key);
      return true;
    });
  }
);

ipcMain.handle("devdock:open-external", async (_event, url: string) => {
  await safeOpenExternal(url);
});

ipcMain.handle("devdock:export-backup", async (_event, data: DevDockData) => {
  const res = await dialog.showSaveDialog({
    title: "Save Backup",
    defaultPath: `DevDock-Backup-${new Date().toISOString().slice(0, 10)}.json`,
    filters: [{ name: "JSON", extensions: ["json"] }]
  });
  if (res.canceled || !res.filePath) {
    return { ok: false };
  }
  fs.writeFileSync(res.filePath, JSON.stringify(data, null, 2), "utf8");
  return { ok: true, path: res.filePath };
});

ipcMain.handle("devdock:import-backup", async () => {
  const res = await dialog.showOpenDialog({
    title: "Select Backup",
    properties: ["openFile"],
    filters: [{ name: "JSON", extensions: ["json"] }]
  });
  if (res.canceled || !res.filePaths[0]) {
    return { ok: false };
  }
  try {
    const filePath = res.filePaths[0];
    const parsed = JSON.parse(fs.readFileSync(filePath, "utf8")) as DevDockData;
    if (!Array.isArray(parsed.workspaces) || !Array.isArray(parsed.projects)) {
      return { ok: false, error: "Invalid backup file format." };
    }
    return { ok: true, data: parsed, fileName: path.basename(filePath) };
  } catch (err) {
    return { ok: false, error: err instanceof Error ? err.message : String(err) };
  }
});

ipcMain.handle("devdock:move-directory", async (_event, fromDir: string, toDir: string) => {
  try {
    if (!fs.existsSync(fromDir)) {
      return { ok: false, error: `Source not found: ${fromDir}` };
    }
    if (fs.existsSync(toDir)) {
      return { ok: false, error: `Destination already exists: ${toDir}` };
    }
    fs.mkdirSync(path.dirname(toDir), { recursive: true });
    try {
      fs.renameSync(fromDir, toDir);
    } catch {
      fs.cpSync(fromDir, toDir, { recursive: true });
      fs.rmSync(fromDir, { recursive: true, force: true });
    }
    return { ok: true };
  } catch (err) {
    return { ok: false, error: err instanceof Error ? err.message : String(err) };
  }
});

ipcMain.handle("devdock:reset-all-data", () => {
  const fresh = defaultData();
  saveStore(fresh);
  return fresh;
});

ipcMain.handle("devdock:get-update-status", () => getUpdateStatus());

ipcMain.handle("devdock:check-for-updates", async (_event, userInitiated = true) => {
  const store = loadStore();
  return checkForUpdates({
    currentVersion: app.getVersion(),
    userInitiated,
    skippedVersion: store.skippedUpdateVersion,
    onCheckedAt: (iso) => {
      const cur = loadStore();
      saveStore({ ...cur, lastUpdateCheckAt: iso });
    },
    onNotifyWindow: (state: UpdateStatusState) => {
      mainWindow?.webContents.send("devdock:update-status", state);
    }
  });
});

ipcMain.handle("devdock:download-install-update", async () => {
  return downloadAndInstallUpdate({
    currentVersion: app.getVersion(),
    onNotifyWindow: (state: UpdateStatusState) => {
      mainWindow?.webContents.send("devdock:update-status", state);
    },
    onQuitApp: () => {
      app.quit();
      setTimeout(() => {
        app.exit(0);
      }, 600);
    }
  });
});
