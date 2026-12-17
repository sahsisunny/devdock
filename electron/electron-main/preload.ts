import { contextBridge, ipcRenderer } from "electron";
import type { AppearanceMode, DevDockBridge, DevDockData, UpdateStatusState } from "../src/types";

const api: DevDockBridge = {
  platform: process.platform,
  appVersion: ipcRenderer.sendSync("devdock:get-version") as string,
  dataPath: ipcRenderer.sendSync("devdock:get-data-path") as string,
  loadData: () => ipcRenderer.invoke("devdock:load-data"),
  saveData: (data: DevDockData) => ipcRenderer.invoke("devdock:save-data", data),
  setAppearance: (mode: AppearanceMode) => ipcRenderer.invoke("devdock:set-appearance", mode),
  detectIDEs: () => ipcRenderer.invoke("devdock:detect-ides"),
  detectGitHubAccounts: () => ipcRenderer.invoke("devdock:detect-github-accounts"),
  getLocalGitUser: () => ipcRenderer.invoke("devdock:get-local-git-user"),
  verifyGitHubToken: (token: string) => ipcRenderer.invoke("devdock:verify-github-token", token),
  launchProject: (directory: string, ideId?: string) =>
    ipcRenderer.invoke("devdock:launch-project", directory, ideId),
  openFolder: (directory: string) => ipcRenderer.invoke("devdock:open-folder", directory),
  revealFile: (filePath: string) => ipcRenderer.invoke("devdock:reveal-file", filePath),
  openTerminal: (directory: string) => ipcRenderer.invoke("devdock:open-terminal", directory),
  pickDirectory: () => ipcRenderer.invoke("devdock:pick-directory"),
  pickExecutable: () => ipcRenderer.invoke("devdock:pick-executable"),
  pickCodeWorkspace: () => ipcRenderer.invoke("devdock:pick-code-workspace"),
  inspectGit: (directory: string) => ipcRenderer.invoke("devdock:inspect-git", directory),
  fetchGitHubRepoData: (fullName: string) =>
    ipcRenderer.invoke("devdock:fetch-github-repo-data", fullName),
  fetchGitHubWorkflowRuns: (fullName: string) =>
    ipcRenderer.invoke("devdock:fetch-github-workflows", fullName),
  suggestDeployments: (
    directory: string,
    projectName: string,
    categoryName: string,
    repoUrls: string[],
    existingUrls: string[]
  ) =>
    ipcRenderer.invoke(
      "devdock:suggest-deployments",
      directory,
      projectName,
      categoryName,
      repoUrls,
      existingUrls
    ),
  onTrayOpenProject: (callback: (projectId: string) => void) => {
    const handler = (_event: Electron.IpcRendererEvent, projectId: string) => callback(projectId);
    ipcRenderer.on("devdock:tray-open-project", handler);
    return () => ipcRenderer.removeListener("devdock:tray-open-project", handler);
  },
  onTrayOpenSettings: (callback: () => void) => {
    const handler = () => callback();
    ipcRenderer.on("devdock:tray-open-settings", handler);
    return () => ipcRenderer.removeListener("devdock:tray-open-settings", handler);
  },
  onDataUpdatedFromTray: (callback: (data: DevDockData) => void) => {
    const handler = (_event: Electron.IpcRendererEvent, data: DevDockData) => callback(data);
    ipcRenderer.on("devdock:data-updated-from-tray", handler);
    return () => ipcRenderer.removeListener("devdock:data-updated-from-tray", handler);
  },
  openExternal: (url: string) => ipcRenderer.invoke("devdock:open-external", url),
  exportBackup: (data: DevDockData) => ipcRenderer.invoke("devdock:export-backup", data),
  importBackup: () => ipcRenderer.invoke("devdock:import-backup"),
  moveDirectory: (fromDir: string, toDir: string) =>
    ipcRenderer.invoke("devdock:move-directory", fromDir, toDir),
  resetAllData: () => ipcRenderer.invoke("devdock:reset-all-data"),
  getUpdateStatus: () => ipcRenderer.invoke("devdock:get-update-status"),
  checkForUpdates: (userInitiated = true) =>
    ipcRenderer.invoke("devdock:check-for-updates", userInitiated),
  downloadAndInstallUpdate: () => ipcRenderer.invoke("devdock:download-install-update"),
  onUpdateStatus: (callback: (state: UpdateStatusState) => void) => {
    const handler = (_event: Electron.IpcRendererEvent, state: UpdateStatusState) => callback(state);
    ipcRenderer.on("devdock:update-status", handler);
    return () => ipcRenderer.removeListener("devdock:update-status", handler);
  }
};

contextBridge.exposeInMainWorld("devdock", api);
