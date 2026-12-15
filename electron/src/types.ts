export type AppearanceMode = "system" | "light" | "dark";

export interface Workspace {
  id: string;
  name: string;
  description: string;
  icon: string;
  colorHex: string;
  defaultIdeId?: string;
  defaultGitHubAccountId?: string;
  defaultDirectory?: string;
  isArchived: boolean;
  createdAt: string;
  updatedAt: string;
}

export interface ProjectCategory {
  id: string;
  name: string;
  icon: string;
}

export interface ProjectStatusItem {
  id: string;
  name: string;
  icon: string;
  colorHex: string;
  isArchived: boolean;
  sortOrder: number;
}

export interface IDEConfiguration {
  id: string;
  name: string;
  applicationPath?: string;
  cliCommand?: string;
  isBuiltIn: boolean;
  isAvailable?: boolean;
}

export interface ConnectedAccount {
  id: string;
  provider: string;
  accountName: string;
  credentialReference: string;
  isDefault: boolean;
}

export interface ProjectRepository {
  id: string;
  fullName: string;
  repositoryUrl: string;
  isPrimary: boolean;
}

export interface DeploymentEnvironment {
  id: string;
  name: string;
  environmentType: string;
  provider: string;
  url: string;
  status: "Healthy" | "Building" | "Failed" | "Inactive";
}

export interface ProjectLink {
  id: string;
  title: string;
  url: string;
  type: "Docs" | "Design" | "Dashboard" | "Repository" | "Other";
  isPinned: boolean;
}

export interface Project {
  id: string;
  workspaceId: string;
  name: string;
  description: string;
  notes: string;
  icon: string;
  directory: string;
  categoryId: string;
  statusId: string;
  tags: string[];
  ideId?: string;
  gitHubAccountId?: string;
  visibleTabs?: string[];
  repositories: ProjectRepository[];
  deployments: DeploymentEnvironment[];
  links: ProjectLink[];
  isFavorite: boolean;
  lastOpenedAt?: string;
  createdAt: string;
  updatedAt: string;
}

export interface GitHubPullRequestItem {
  number: number;
  title: string;
  state: string;
  html_url: string;
  user: { login: string };
  updated_at: string;
}

export interface GitHubIssueItem {
  number: number;
  title: string;
  state: string;
  html_url: string;
  user: { login: string };
  updated_at: string;
}

export interface GitHubCommitItem {
  sha: string;
  html_url: string;
  commit: {
    message: string;
    author: { name: string; date: string };
  };
}

export interface DevDockData {
  appearanceMode: AppearanceMode;
  projectsRootDirectory: string;
  organizeByWorkspace: boolean;
  workspaces: Workspace[];
  categories: ProjectCategory[];
  statuses: ProjectStatusItem[];
  projects: Project[];
  ides: IDEConfiguration[];
  accounts: ConnectedAccount[];
}

export interface GitStatusSummary {
  isGitRepo: boolean;
  branch?: string;
  remoteUrl?: string;
  dirtyCount: number;
}

export interface LocalGitUser {
  name?: string;
  email?: string;
}

export interface ParsedCodeWorkspace {
  filePath: string;
  name: string;
  folders: Array<{ name: string; path: string }>;
}

export interface DevDockBridge {
  platform: string;
  appVersion: string;
  dataPath: string;
  loadData: () => Promise<DevDockData>;
  saveData: (data: DevDockData) => Promise<void>;
  setAppearance: (mode: AppearanceMode) => Promise<void>;
  detectIDEs: () => Promise<IDEConfiguration[]>;
  detectGitHubAccounts: () => Promise<ConnectedAccount[]>;
  getLocalGitUser: () => Promise<LocalGitUser>;
  verifyGitHubToken: (token: string) => Promise<{ ok: boolean; login?: string; error?: string }>;
  launchProject: (directory: string, ideId?: string) => Promise<{ ok: boolean; error?: string }>;
  openFolder: (directory: string) => Promise<void>;
  revealFile: (filePath: string) => Promise<void>;
  openTerminal: (directory: string) => Promise<void>;
  pickDirectory: () => Promise<string | null>;
  pickExecutable: () => Promise<string | null>;
  pickCodeWorkspace: () => Promise<ParsedCodeWorkspace | null>;
  inspectGit: (directory: string) => Promise<GitStatusSummary>;
  fetchGitHubRepoData: (
    fullName: string
  ) => Promise<{
    prs: GitHubPullRequestItem[];
    issues: GitHubIssueItem[];
    commits: GitHubCommitItem[];
    error?: string;
  }>;
  openExternal: (url: string) => Promise<void>;
  exportBackup: (data: DevDockData) => Promise<{ ok: boolean; path?: string }>;
  importBackup: () => Promise<{ ok: boolean; data?: DevDockData; fileName?: string; error?: string }>;
  moveDirectory: (fromDir: string, toDir: string) => Promise<{ ok: boolean; error?: string }>;
  resetAllData: () => Promise<DevDockData>;
}

declare global {
  interface Window {
    devdock: DevDockBridge;
  }
}
