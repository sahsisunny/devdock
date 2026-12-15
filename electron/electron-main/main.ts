import { app, BrowserWindow, dialog, ipcMain, nativeTheme, shell } from "electron";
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
  ProjectCategory,
  ProjectStatusItem
} from "../src/types";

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
      workspaces: parsed.workspaces || defaultData().workspaces,
      categories: parsed.categories?.length ? parsed.categories : DEFAULT_CATEGORIES,
      statuses: parsed.statuses?.length ? parsed.statuses : DEFAULT_STATUSES,
      projects: (parsed.projects || []).map((p) => ({
        ...p,
        notes: p.notes || "",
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
}

function createWindow(): void {
  const win = new BrowserWindow({
    width: 1220,
    height: 780,
    minWidth: 980,
    minHeight: 640,
    title: "DevDock",
    icon: path.join(__dirname, "../../dist/app-icon.png"),
    backgroundColor: nativeTheme.shouldUseDarkColors ? "#18181b" : "#f5f5f7",
    titleBarStyle: process.platform === "darwin" ? "hiddenInset" : "default",
    webPreferences: {
      preload: path.join(__dirname, "preload.js"),
      contextIsolation: true,
      nodeIntegration: false
    }
  });

  if (process.env.VITE_DEV_SERVER_URL) {
    void win.loadURL(process.env.VITE_DEV_SERVER_URL);
  } else {
    void win.loadFile(path.join(__dirname, "../../dist/index.html"));
  }
}

app.whenReady().then(() => {
  const initial = loadStore();
  nativeTheme.themeSource = initial.appearanceMode;
  createWindow();

  app.on("activate", () => {
    if (BrowserWindow.getAllWindows().length === 0) {
      createWindow();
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
  if (!directory || !fs.existsSync(directory)) {
    return { ok: false, error: `Directory not found: ${directory}` };
  }
  const store = loadStore();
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

    const child = spawn(targetCmd, [directory], {
      detached: true,
      stdio: "ignore",
      shell: process.platform === "win32"
    });
    child.unref();
    return { ok: true };
  } catch (err) {
    return { ok: false, error: err instanceof Error ? err.message : String(err) };
  }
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
    spawn("cmd.exe", ["/c", "start", "cmd.exe", "/K", `cd /d "${directory}"`], {
      detached: true,
      stdio: "ignore",
      shell: true
    }).unref();
  } else {
    const term = ["x-terminal-emulator", "gnome-terminal", "konsole", "xfce4-terminal", "xterm"].find((t) =>
      Boolean(commandExists(t))
    );
    if (term) {
      spawn(term, ["--working-directory", directory], { detached: true, stdio: "ignore" }).unref();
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

ipcMain.handle("devdock:fetch-github-repo-data", async (_event, fullName: string) => {
  try {
    const clean = fullName.replace(/^https?:\/\/github\.com\//, "").replace(/\.git$/, "").trim();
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

ipcMain.handle("devdock:open-external", async (_event, url: string) => {
  await shell.openExternal(url);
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
