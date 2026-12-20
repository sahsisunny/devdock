import { shell } from "electron";
import { spawn } from "node:child_process";
import crypto from "node:crypto";
import fs from "node:fs";
import os from "node:os";
import path from "node:path";
import type { UpdateInstallMode, UpdateReleaseInfo, UpdateStatusState } from "../src/types";

export const LATEST_RELEASE_ENDPOINT = "https://api.github.com/repos/sahsisunny/devdock/releases/latest";
export const RELEASES_PAGE_URL = "https://github.com/sahsisunny/devdock/releases";

export interface GitHubReleaseAssetPayload {
  name: string;
  browser_download_url: string;
  size?: number;
}

export interface GitHubReleasePayload {
  tag_name: string;
  name?: string;
  body?: string;
  published_at?: string;
  html_url?: string;
  draft?: boolean;
  prerelease?: boolean;
  assets?: GitHubReleaseAssetPayload[];
}

export interface ParsedSemver {
  major: number;
  minor: number;
  patch: number;
  prerelease: string[];
}

export function parseSemver(raw: string): ParsedSemver | null {
  const trimmed = raw.trim().replace(/^v/i, "");
  if (!trimmed) return null;
  const withoutBuild = trimmed.split("+")[0] || "";
  const [core, ...rest] = withoutBuild.split("-");
  const prereleaseRaw = rest.join("-");
  const nums = core.split(".");
  if (nums.length === 0 || nums.length > 3) return null;
  const major = Number(nums[0]);
  const minor = nums.length > 1 ? Number(nums[1]) : 0;
  const patch = nums.length > 2 ? Number(nums[2]) : 0;
  if (
    !Number.isInteger(major) || major < 0 ||
    !Number.isInteger(minor) || minor < 0 ||
    !Number.isInteger(patch) || patch < 0
  ) {
    return null;
  }
  return {
    major,
    minor,
    patch,
    prerelease: prereleaseRaw ? prereleaseRaw.split(".") : []
  };
}

export function compareSemver(aRaw: string, bRaw: string): number {
  const a = parseSemver(aRaw);
  const b = parseSemver(bRaw);
  if (!a || !b) return 0;
  if (a.major !== b.major) return a.major < b.major ? -1 : 1;
  if (a.minor !== b.minor) return a.minor < b.minor ? -1 : 1;
  if (a.patch !== b.patch) return a.patch < b.patch ? -1 : 1;

  if (a.prerelease.length === 0 && b.prerelease.length === 0) return 0;
  if (a.prerelease.length === 0) return 1;
  if (b.prerelease.length === 0) return -1;

  const len = Math.max(a.prerelease.length, b.prerelease.length);
  for (let i = 0; i < len; i++) {
    if (i >= a.prerelease.length) return -1;
    if (i >= b.prerelease.length) return 1;
    const pa = a.prerelease[i];
    const pb = b.prerelease[i];
    if (pa === pb) continue;
    const na = /^\d+$/.test(pa) ? Number(pa) : null;
    const nb = /^\d+$/.test(pb) ? Number(pb) : null;
    if (na !== null && nb !== null) return na < nb ? -1 : 1;
    if (na !== null) return -1;
    if (nb !== null) return 1;
    return pa < pb ? -1 : 1;
  }
  return 0;
}

export function isNewerVersion(candidate: string, current: string): boolean {
  return compareSemver(candidate, current) > 0;
}

export function parseSha256Sums(text: string): Record<string, string> {
  const map: Record<string, string> = {};
  for (const rawLine of text.split(/\r?\n/)) {
    const line = rawLine.trim();
    if (!line || line.startsWith("#")) continue;
    const match = line.match(/^([a-fA-F0-9]{64})\s+\*?(.+)$/);
    if (!match) continue;
    const hash = match[1].toLowerCase();
    const fileName = path.basename(match[2].trim().replace(/^\.\//, ""));
    if (fileName) {
      map[fileName] = hash;
    }
  }
  return map;
}

export function selectAssetForEnvironment(
  assets: GitHubReleaseAssetPayload[],
  platform: NodeJS.Platform = process.platform,
  arch: string = process.arch,
  env: NodeJS.ProcessEnv = process.env,
  linuxHints?: { hasDpkg?: boolean; hasRpm?: boolean; hasPacman?: boolean }
): { asset?: GitHubReleaseAssetPayload; installMode: UpdateInstallMode } {
  const isArm64 = arch === "arm64";
  const byName = (pred: (lower: string) => boolean) =>
    assets.find((a) => pred(a.name.toLowerCase()));

  if (platform === "win32") {
    const archToken = isArm64 ? "arm64" : "x64";
    if (env.PORTABLE_EXECUTABLE_FILE) {
      const portable =
        byName((n) => n.includes(`win-${archToken}`) && n.includes("portable") && n.endsWith(".exe")) ||
        byName((n) => n.includes("portable") && n.endsWith(".exe") && (isArm64 ? n.includes("arm64") : !n.includes("arm64")));
      if (portable) return { asset: portable, installMode: "win-portable" };
    }
    const setup =
      byName((n) => n.includes(`win-${archToken}`) && n.includes("setup") && n.endsWith(".exe")) ||
      byName((n) => n.endsWith("-setup.exe") && (isArm64 ? n.includes("arm64") : !n.includes("arm64")));
    if (setup) return { asset: setup, installMode: "win-installer" };

    const msi = byName((n) => n.endsWith(".msi") && (isArm64 ? n.includes("arm64") : !n.includes("arm64")));
    if (msi) return { asset: msi, installMode: "win-installer" };

    const winZip = byName((n) => n.includes("win") && n.endsWith(".zip") && (isArm64 ? n.includes("arm64") : !n.includes("arm64")));
    if (winZip) return { asset: winZip, installMode: "archive" };
    return { installMode: "external" };
  }

  if (platform === "linux") {
    const appImage =
      byName((n) => n.endsWith(".appimage") && (isArm64 ? n.includes("arm64") || n.includes("aarch64") : !n.includes("arm64") && !n.includes("aarch64")));
    if (env.APPIMAGE && appImage) {
      return { asset: appImage, installMode: "appimage" };
    }

    const deb = byName((n) => n.endsWith(".deb") && (isArm64 ? n.includes("arm64") : !n.includes("arm64")));
    const rpm = byName((n) => n.endsWith(".rpm") && (isArm64 ? n.includes("aarch64") || n.includes("arm64") : !n.includes("aarch64") && !n.includes("arm64")));
    const pacman = !isArm64 ? byName((n) => n.endsWith(".pacman")) : undefined;
    const tar = byName((n) => n.endsWith(".tar.gz") && (isArm64 ? n.includes("arm64") : !n.includes("arm64")));

    if (linuxHints?.hasDpkg && deb) return { asset: deb, installMode: "linux-package" };
    if (linuxHints?.hasRpm && rpm) return { asset: rpm, installMode: "linux-package" };
    if (linuxHints?.hasPacman && pacman) return { asset: pacman, installMode: "linux-package" };
    if (appImage) return { asset: appImage, installMode: env.APPIMAGE ? "appimage" : "linux-package" };
    if (deb) return { asset: deb, installMode: "linux-package" };
    if (rpm) return { asset: rpm, installMode: "linux-package" };
    if (tar) return { asset: tar, installMode: "archive" };
    return { installMode: "external" };
  }

  if (platform === "darwin") {
    const macZip = byName((n) => n.endsWith("-macos.zip") || (n.endsWith(".zip") && n.includes("mac")));
    if (macZip) return { asset: macZip, installMode: "external" };
    const dmg = byName((n) => n.endsWith(".dmg"));
    if (dmg) return { asset: dmg, installMode: "external" };
  }

  return { installMode: "external" };
}

function detectLinuxPackageHints(): { hasDpkg: boolean; hasRpm: boolean; hasPacman: boolean } {
  if (process.platform !== "linux") {
    return { hasDpkg: false, hasRpm: false, hasPacman: false };
  }
  return {
    hasDpkg: fs.existsSync("/etc/debian_version") && fs.existsSync("/usr/bin/dpkg"),
    hasRpm: fs.existsSync("/usr/bin/rpm") && (fs.existsSync("/etc/redhat-release") || fs.existsSync("/etc/fedora-release")),
    hasPacman: fs.existsSync("/usr/bin/pacman")
  };
}

let currentState: UpdateStatusState = {
  phase: "idle",
  currentVersion: "1.1.4"
};

export function initUpdaterState(currentVersion: string, lastCheckedAt?: string): void {
  currentState = {
    phase: "idle",
    currentVersion,
    lastCheckedAt
  };
}

export function getUpdateStatus(): UpdateStatusState {
  return currentState;
}

function emitState(next: UpdateStatusState, notifyWindow?: (state: UpdateStatusState) => void): UpdateStatusState {
  currentState = next;
  notifyWindow?.(next);
  return next;
}

export async function checkForUpdates(options: {
  currentVersion: string;
  userInitiated: boolean;
  skippedVersion?: string;
  onCheckedAt?: (iso: string) => void;
  onNotifyWindow?: (state: UpdateStatusState) => void;
}): Promise<UpdateStatusState> {
  const { currentVersion, userInitiated, skippedVersion, onCheckedAt, onNotifyWindow } = options;

  if (
    currentState.phase === "checking" ||
    currentState.phase === "downloading" ||
    currentState.phase === "verifying" ||
    currentState.phase === "installing"
  ) {
    return currentState;
  }

  emitState(
    {
      ...currentState,
      phase: "checking",
      currentVersion,
      error: undefined,
      message: "Checking GitHub Releases..."
    },
    onNotifyWindow
  );

  try {
    const res = await fetch(LATEST_RELEASE_ENDPOINT, {
      headers: {
        Accept: "application/vnd.github+json",
        "User-Agent": `DevDock/${currentVersion}`
      }
    });

    if (!res.ok) {
      throw new Error(`GitHub Releases returned HTTP ${res.status}`);
    }

    const payload = (await res.json()) as GitHubReleasePayload;
    const checkedAt = new Date().toISOString();
    onCheckedAt?.(checkedAt);

    if (payload.draft) {
      return emitState(
        {
          phase: "up-to-date",
          currentVersion,
          lastCheckedAt: checkedAt,
          message: `DevDock v${currentVersion} is up to date.`
        },
        onNotifyWindow
      );
    }

    const tagName = payload.tag_name;
    const version = tagName.replace(/^v/i, "");
    const assets = payload.assets ?? [];
    const selected = selectAssetForEnvironment(
      assets,
      process.platform,
      process.arch,
      process.env,
      detectLinuxPackageHints()
    );
    const checksumAsset = assets.find((a) => a.name.toUpperCase().includes("SHA256SUMS"));

    const release: UpdateReleaseInfo = {
      version,
      tagName,
      name: payload.name?.trim() || `DevDock ${tagName}`,
      releaseNotes: (payload.body || "").trim(),
      publishedAt: payload.published_at,
      releaseUrl: payload.html_url || RELEASES_PAGE_URL,
      assetName: selected.asset?.name,
      assetUrl: selected.asset?.browser_download_url,
      assetSizeBytes: selected.asset?.size,
      checksumsUrl: checksumAsset?.browser_download_url,
      installMode: selected.installMode
    };

    if (!isNewerVersion(version, currentVersion)) {
      return emitState(
        {
          phase: "up-to-date",
          currentVersion,
          lastCheckedAt: checkedAt,
          message: `You are running the latest version (v${currentVersion}).`
        },
        onNotifyWindow
      );
    }

    if (!userInitiated && skippedVersion === version) {
      return emitState(
        {
          phase: "up-to-date",
          currentVersion,
          lastCheckedAt: checkedAt,
          message: `v${version} was skipped.`
        },
        onNotifyWindow
      );
    }

    return emitState(
      {
        phase: "available",
        currentVersion,
        lastCheckedAt: checkedAt,
        release,
        message: `DevDock v${version} is available.`
      },
      onNotifyWindow
    );
  } catch (err) {
    const errMsg = err instanceof Error ? err.message : String(err);
    if (!userInitiated) {
      return emitState(
        {
          ...currentState,
          phase: "idle",
          currentVersion,
          error: undefined
        },
        onNotifyWindow
      );
    }
    return emitState(
      {
        ...currentState,
        phase: "error",
        currentVersion,
        error: errMsg
      },
      onNotifyWindow
    );
  }
}

export async function downloadAndInstallUpdate(options: {
  currentVersion: string;
  onNotifyWindow?: (state: UpdateStatusState) => void;
  onQuitApp: () => void;
}): Promise<{ ok: boolean; error?: string; message?: string }> {
  const { currentVersion, onNotifyWindow, onQuitApp } = options;
  const release = currentState.release;
  if (!release || !release.assetUrl || !release.assetName) {
    if (release?.releaseUrl) {
      await shell.openExternal(release.releaseUrl);
      return { ok: true, message: "Opened release page in browser." };
    }
    return { ok: false, error: "No downloadable release asset found for this platform." };
  }

  const stagingDir = fs.mkdtempSync(path.join(os.tmpdir(), "devdock-update-"));
  const destPath = path.join(stagingDir, release.assetName);

  try {
    emitState(
      {
        ...currentState,
        phase: "downloading",
        progress: 0,
        receivedBytes: 0,
        totalBytes: release.assetSizeBytes,
        error: undefined
      },
      onNotifyWindow
    );

    const res = await fetch(release.assetUrl, {
      headers: { "User-Agent": `DevDock/${currentVersion}` }
    });
    if (!res.ok || !res.body) {
      throw new Error(`Failed to download update (HTTP ${res.status})`);
    }

    const headerLen = Number(res.headers.get("content-length") || "0");
    const totalBytes = headerLen > 0 ? headerLen : release.assetSizeBytes;
    const hash = crypto.createHash("sha256");
    const writeStream = fs.createWriteStream(destPath);
    const reader = res.body.getReader();

    let receivedBytes = 0;
    let lastReport = 0;

    try {
      while (true) {
        const { done, value } = await reader.read();
        if (done) break;
        if (!value || value.byteLength === 0) continue;
        hash.update(value);
        if (!writeStream.write(value)) {
          await new Promise<void>((resolve) => writeStream.once("drain", resolve));
        }
        receivedBytes += value.byteLength;
        const now = Date.now();
        if (now - lastReport >= 100) {
          lastReport = now;
          const progress = totalBytes && totalBytes > 0 ? Math.min(1, receivedBytes / totalBytes) : undefined;
          emitState(
            {
              ...currentState,
              phase: "downloading",
              progress,
              receivedBytes,
              totalBytes
            },
            onNotifyWindow
          );
        }
      }
      await new Promise<void>((resolve, reject) => {
        writeStream.end(() => resolve());
        writeStream.on("error", reject);
      });
    } catch (err) {
      writeStream.destroy();
      throw err;
    }

    const actualSha256 = hash.digest("hex");

    if (release.checksumsUrl) {
      emitState(
        {
          ...currentState,
          phase: "verifying",
          progress: 1,
          receivedBytes,
          totalBytes
        },
        onNotifyWindow
      );

      const sumRes = await fetch(release.checksumsUrl, {
        headers: { "User-Agent": `DevDock/${currentVersion}` }
      });
      if (!sumRes.ok) {
        fs.rmSync(stagingDir, { recursive: true, force: true });
        throw new Error(`Could not fetch SHA256SUMS.txt (HTTP ${sumRes.status}) to verify the update.`);
      }
      const sumText = await sumRes.text();
      const map = parseSha256Sums(sumText);
      const expected = map[release.assetName];
      if (!expected) {
        fs.rmSync(stagingDir, { recursive: true, force: true });
        throw new Error(`No SHA-256 checksum found for ${release.assetName} in SHA256SUMS.txt.`);
      }
      if (expected !== actualSha256) {
        fs.rmSync(stagingDir, { recursive: true, force: true });
        throw new Error("Downloaded update failed SHA-256 checksum verification.");
      }
    }

    if (release.assetName.toLowerCase().endsWith(".appimage")) {
      try {
        fs.chmodSync(destPath, 0o755);
      } catch {
        // Ignore chmod failure on unsupported filesystems
      }
    }

    emitState(
      {
        ...currentState,
        phase: "installing",
        downloadedFilePath: destPath
      },
      onNotifyWindow
    );

    if (release.installMode === "appimage" && process.env.APPIMAGE) {
      const targetAppImage = process.env.APPIMAGE;
      fs.chmodSync(destPath, 0o755);
      const scriptPath = path.join(stagingDir, "apply-update.sh");
      const script = [
        "#!/bin/sh",
        'PID="$1"',
        'NEW_FILE="$2"',
        'TARGET_FILE="$3"',
        'STAGING_DIR="$4"',
        'while kill -0 "$PID" 2>/dev/null; do sleep 0.2; done',
        'BACKUP="${TARGET_FILE}.bak"',
        'rm -f "$BACKUP"',
        'if [ -e "$TARGET_FILE" ]; then mv "$TARGET_FILE" "$BACKUP" || exit 1; fi',
        'if mv "$NEW_FILE" "$TARGET_FILE"; then',
        '  chmod +x "$TARGET_FILE"',
        '  rm -f "$BACKUP"',
        "else",
        '  [ -e "$BACKUP" ] && mv "$BACKUP" "$TARGET_FILE"',
        "  exit 1",
        "fi",
        'nohup "$TARGET_FILE" >/dev/null 2>&1 &',
        'rm -rf "$STAGING_DIR"'
      ].join("\n");
      fs.writeFileSync(scriptPath, script, { mode: 0o755 });
      const child = spawn("/bin/sh", [scriptPath, String(process.pid), destPath, targetAppImage, stagingDir], {
        detached: true,
        stdio: "ignore"
      });
      child.unref();
      emitState(
        {
          ...currentState,
          phase: "ready",
          downloadedFilePath: destPath,
          message: `Installing DevDock v${release.version} and relaunching…`
        },
        onNotifyWindow
      );
      setTimeout(onQuitApp, 250);
      return { ok: true, message: `Installing DevDock v${release.version} and relaunching...` };
    }

    if (release.installMode === "win-portable" && process.env.PORTABLE_EXECUTABLE_FILE) {
      const targetExe = process.env.PORTABLE_EXECUTABLE_FILE;
      const scriptPath = path.join(stagingDir, "apply-update.ps1");
      const psScript = [
        "param([int]$OldPid, [string]$NewExe, [string]$TargetExe, [string]$StagingDir)",
        "while (Get-Process -Id $OldPid -ErrorAction SilentlyContinue) { Start-Sleep -Milliseconds 250 }",
        "$Backup = \"$TargetExe.bak\"",
        "if (Test-Path $Backup) { Remove-Item -Force $Backup -ErrorAction SilentlyContinue }",
        "if (Test-Path $TargetExe) { Move-Item -Force $TargetExe $Backup }",
        "Move-Item -Force $NewExe $TargetExe",
        "Remove-Item -Force $Backup -ErrorAction SilentlyContinue",
        "Start-Process -FilePath $TargetExe",
        "Remove-Item -Recurse -Force $StagingDir -ErrorAction SilentlyContinue"
      ].join("\r\n");
      fs.writeFileSync(scriptPath, psScript, "utf8");
      const child = spawn(
        "powershell.exe",
        ["-NoProfile", "-ExecutionPolicy", "Bypass", "-File", scriptPath, String(process.pid), destPath, targetExe, stagingDir],
        { detached: true, stdio: "ignore" }
      );
      child.unref();
      emitState(
        {
          ...currentState,
          phase: "ready",
          downloadedFilePath: destPath,
          message: `Installing DevDock v${release.version} and relaunching…`
        },
        onNotifyWindow
      );
      setTimeout(onQuitApp, 250);
      return { ok: true, message: `Installing DevDock v${release.version} and relaunching...` };
    }

    if (release.installMode === "win-installer") {
      const openErr = await shell.openPath(destPath);
      if (openErr) {
        shell.showItemInFolder(destPath);
        emitState(
          {
            ...currentState,
            phase: "ready",
            downloadedFilePath: destPath,
            message: `Downloaded ${release.assetName}. Run it to complete the update.`
          },
          onNotifyWindow
        );
        return { ok: true, message: `Downloaded ${release.assetName}.` };
      }
      setTimeout(onQuitApp, 350);
      return { ok: true, message: `Launching ${release.assetName} installer...` };
    }

    // Linux package (.deb/.rpm/.pacman/.AppImage non-installed) or macOS/archive fallback
    const openErr = await shell.openPath(destPath);
    if (openErr) {
      shell.showItemInFolder(destPath);
    }
    const msg = openErr
      ? `Verified update downloaded to ${destPath}.`
      : `Opened ${release.assetName} to install DevDock v${release.version}.`;

    emitState(
      {
        ...currentState,
        phase: "ready",
        downloadedFilePath: destPath,
        message: msg
      },
      onNotifyWindow
    );
    return { ok: true, message: msg };
  } catch (err) {
    const errMsg = err instanceof Error ? err.message : String(err);
    fs.rmSync(stagingDir, { recursive: true, force: true });
    emitState(
      {
        ...currentState,
        phase: "error",
        error: errMsg
      },
      onNotifyWindow
    );
    return { ok: false, error: errMsg };
  }
}
