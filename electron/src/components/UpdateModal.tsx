import React from "react";
import {
  ArrowDownCircle,
  CheckCircle2,
  ExternalLink,
  RefreshCw,
  ShieldCheck,
  X
} from "lucide-react";
import type { UpdateStatusState } from "../types";

function formatBytes(bytes?: number): string {
  if (!bytes || bytes <= 0) return "0 B";
  const units = ["B", "KB", "MB", "GB"];
  let value = bytes;
  let unitIndex = 0;
  while (value >= 1024 && unitIndex < units.length - 1) {
    value /= 1024;
    unitIndex += 1;
  }
  return `${value.toFixed(unitIndex === 0 ? 0 : 1)} ${units[unitIndex]}`;
}

function isBusyPhase(phase: UpdateStatusState["phase"]): boolean {
  return (
    phase === "checking" ||
    phase === "downloading" ||
    phase === "verifying" ||
    phase === "installing"
  );
}

export function SoftwareUpdatesCard({
  updateState,
  autoCheckUpdates,
  onToggleAutoCheck,
  onCheckForUpdates,
  onOpenUpdateModal
}: {
  updateState: UpdateStatusState;
  autoCheckUpdates: boolean;
  onToggleAutoCheck: (enabled: boolean) => void;
  onCheckForUpdates: () => void;
  onOpenUpdateModal: () => void;
}) {
  const busy = isBusyPhase(updateState.phase);
  const hasRelease = Boolean(updateState.release && updateState.phase !== "up-to-date");

  const statusTitle = (() => {
    switch (updateState.phase) {
      case "checking":
        return "Checking for updates…";
      case "available":
        return `DevDock v${updateState.release?.version} is available`;
      case "up-to-date":
        return "DevDock is up to date";
      case "downloading":
        return "Downloading update…";
      case "verifying":
        return "Verifying SHA-256 checksum…";
      case "installing":
        return "Installing update…";
      case "ready":
        return "Update ready";
      case "error":
        return "Update check failed";
      default:
        return "Check for new releases";
    }
  })();

  const statusSubtitle = (() => {
    if (updateState.phase === "error" && updateState.error) return updateState.error;
    if (updateState.phase === "available" && updateState.release) return updateState.release.name;
    if (updateState.message) return updateState.message;
    if (updateState.lastCheckedAt) {
      return `Last checked ${new Date(updateState.lastCheckedAt).toLocaleString()}`;
    }
    return "Pulls official signed & SHA-256 verified builds from GitHub Releases.";
  })();

  return (
    <div className="card" style={{ borderTop: "3px solid var(--accent)" }}>
      <div className="row-between" style={{ marginBottom: 12 }}>
        <div style={{ display: "flex", alignItems: "center", gap: 8 }}>
          <ArrowDownCircle size={14} color="var(--accent)" />
          <span style={{ fontSize: 16, fontWeight: 600 }}>Software Updates</span>
        </div>
        <span
          style={{
            fontSize: 11,
            fontWeight: 600,
            fontFamily: "monospace",
            padding: "2px 8px",
            borderRadius: 999,
            background: "var(--bg-hover)",
            color: "var(--text-secondary)"
          }}
        >
          v{updateState.currentVersion}
        </span>
      </div>

      <div className="row-between">
        <div style={{ minWidth: 0, paddingRight: 12 }}>
          <div style={{ fontSize: 13.5, fontWeight: 500 }}>{statusTitle}</div>
          <div style={{ fontSize: 11.5, color: "var(--text-secondary)", marginTop: 2 }}>
            {statusSubtitle}
          </div>
        </div>
        {hasRelease ? (
          <button className="btn btn-primary" onClick={onOpenUpdateModal} disabled={busy}>
            <ArrowDownCircle size={13} />
            <span>Install v{updateState.release?.version}</span>
          </button>
        ) : (
          <button className="btn" onClick={onCheckForUpdates} disabled={busy}>
            <RefreshCw size={13} className={busy ? "spin" : undefined} />
            <span>{updateState.phase === "checking" ? "Checking…" : "Check for Updates"}</span>
          </button>
        )}
      </div>

      {updateState.phase === "downloading" && (
        <div style={{ marginTop: 12 }}>
          <div
            style={{
              height: 6,
              borderRadius: 999,
              background: "var(--bg-hover)",
              overflow: "hidden"
            }}
          >
            <div
              style={{
                width: `${Math.round((updateState.progress ?? 0) * 100)}%`,
                height: "100%",
                background: "var(--accent)",
                transition: "width 120ms ease"
              }}
            />
          </div>
          <div
            style={{
              display: "flex",
              justifyContent: "space-between",
              fontSize: 11,
              color: "var(--text-secondary)",
              marginTop: 4,
              fontFamily: "monospace"
            }}
          >
            <span>Downloading…</span>
            <span>
              {formatBytes(updateState.receivedBytes)}
              {updateState.totalBytes ? ` / ${formatBytes(updateState.totalBytes)}` : ""}
            </span>
          </div>
        </div>
      )}

      <div className="divider" />

      <label style={{ display: "flex", alignItems: "center", gap: 8, fontSize: 12.5, cursor: "pointer" }}>
        <input
          type="checkbox"
          checked={autoCheckUpdates}
          onChange={(e) => onToggleAutoCheck(e.target.checked)}
        />
        <span>Automatically check for updates on startup</span>
      </label>
    </div>
  );
}

export function UpdateModal({
  updateState,
  onClose,
  onCheckAgain,
  onInstall,
  onSkipVersion
}: {
  updateState: UpdateStatusState;
  onClose: () => void;
  onCheckAgain: () => void;
  onInstall: () => void;
  onSkipVersion: (version: string) => void;
}) {
  const busy = isBusyPhase(updateState.phase);
  const release = updateState.release;

  const installLabel = (() => {
    if (!release) return "Download & Install";
    if (release.installMode === "appimage" || release.installMode === "win-portable") {
      return "Download & Update";
    }
    if (release.installMode === "win-installer" || release.installMode === "linux-package") {
      return "Download & Install";
    }
    return "Download Update";
  })();

  return (
    <div className="modal-backdrop" onClick={() => !busy && onClose()}>
      <div className="modal-panel" style={{ width: 540 }} onClick={(e) => e.stopPropagation()}>
        <div className="row-between" style={{ marginBottom: 14 }}>
          <div style={{ display: "flex", alignItems: "center", gap: 12 }}>
            <img
              src="./app-icon.png"
              alt="DevDock"
              style={{ width: 48, height: 48, borderRadius: 12, boxShadow: "0 6px 16px rgba(0,0,0,0.22)" }}
            />
            <div>
              <div style={{ display: "flex", alignItems: "center", gap: 8 }}>
                <h3 style={{ margin: 0, fontSize: 18 }}>
                  {release ? "Update Available" : "Software Update"}
                </h3>
                {release && (
                  <span
                    style={{
                      fontSize: 11,
                      fontWeight: 600,
                      fontFamily: "monospace",
                      padding: "2px 8px",
                      borderRadius: 999,
                      background: "rgba(10,132,255,0.14)",
                      color: "var(--accent)"
                    }}
                  >
                    v{updateState.currentVersion} → v{release.version}
                  </span>
                )}
              </div>
              <div style={{ fontSize: 12.5, color: "var(--text-secondary)", marginTop: 2 }}>
                {release ? release.name : `Current version v${updateState.currentVersion}`}
              </div>
            </div>
          </div>
          {!busy && (
            <button
              className="btn btn-compact"
              onClick={onClose}
              title="Close"
            >
              <X size={14} />
            </button>
          )}
        </div>

        {release ? (
          <>
            <div className="card" style={{ padding: 14, marginBottom: 14 }}>
              <div className="row-between" style={{ marginBottom: 10 }}>
                <span style={{ fontSize: 11.5, fontFamily: "monospace", color: "var(--text-secondary)" }}>
                  {release.assetName || release.tagName}
                </span>
                <div style={{ display: "flex", alignItems: "center", gap: 8 }}>
                  {release.assetSizeBytes ? (
                    <span style={{ fontSize: 11.5, color: "var(--text-secondary)" }}>
                      {formatBytes(release.assetSizeBytes)}
                    </span>
                  ) : null}
                  {release.checksumsUrl && (
                    <span
                      style={{
                        display: "inline-flex",
                        alignItems: "center",
                        gap: 4,
                        fontSize: 10.5,
                        fontWeight: 600,
                        padding: "2px 7px",
                        borderRadius: 999,
                        background: "rgba(16,185,129,0.16)",
                        color: "#10b981"
                      }}
                    >
                      <ShieldCheck size={11} />
                      <span>SHA-256</span>
                    </span>
                  )}
                </div>
              </div>

              <div className="divider" />

              <div style={{ fontSize: 11.5, fontWeight: 600, color: "var(--text-secondary)", marginBottom: 6 }}>
                What's New
              </div>
              <div
                style={{
                  maxHeight: 190,
                  overflowY: "auto",
                  fontSize: 12.5,
                  lineHeight: 1.5,
                  whiteSpace: "pre-wrap",
                  color: "var(--text-primary)"
                }}
              >
                {release.releaseNotes || "Bug fixes, refinements, and performance improvements."}
              </div>
            </div>

            {updateState.phase === "downloading" && (
              <div style={{ marginBottom: 14 }}>
                <div className="row-between" style={{ fontSize: 12, marginBottom: 6 }}>
                  <span>Downloading update…</span>
                  <span style={{ fontFamily: "monospace", color: "var(--text-secondary)" }}>
                    {formatBytes(updateState.receivedBytes)}
                    {updateState.totalBytes ? ` / ${formatBytes(updateState.totalBytes)}` : ""}
                  </span>
                </div>
                <div
                  style={{
                    height: 7,
                    borderRadius: 999,
                    background: "var(--bg-hover)",
                    overflow: "hidden"
                  }}
                >
                  <div
                    style={{
                      width: `${Math.round((updateState.progress ?? 0) * 100)}%`,
                      height: "100%",
                      background: "var(--accent)",
                      transition: "width 120ms ease"
                    }}
                  />
                </div>
              </div>
            )}

            {(updateState.phase === "verifying" || updateState.phase === "installing") && (
              <div style={{ fontSize: 12.5, color: "var(--text-secondary)", marginBottom: 14 }}>
                {updateState.phase === "verifying"
                  ? "Verifying SHA-256 checksum…"
                  : "Applying update and preparing relaunch…"}
              </div>
            )}

            {updateState.phase === "ready" && updateState.message && (
              <div
                style={{
                  display: "flex",
                  alignItems: "center",
                  gap: 8,
                  fontSize: 12.5,
                  color: "#10b981",
                  marginBottom: 14
                }}
              >
                <CheckCircle2 size={15} />
                <span>{updateState.message}</span>
              </div>
            )}

            {updateState.phase === "error" && updateState.error && (
              <div style={{ fontSize: 12, color: "#ef4444", marginBottom: 14 }}>
                {updateState.error}
              </div>
            )}

            <div className="row-between" style={{ marginTop: 6 }}>
              <div style={{ display: "flex", gap: 8 }}>
                {!busy && (
                  <button className="btn" onClick={() => onSkipVersion(release.version)}>
                    Skip This Version
                  </button>
                )}
                <button
                  className="btn"
                  onClick={() => void window.devdock.openExternal(release.releaseUrl)}
                >
                  <ExternalLink size={13} />
                  <span>Release Page</span>
                </button>
              </div>
              <div style={{ display: "flex", gap: 8 }}>
                <button className="btn" onClick={onClose} disabled={busy}>
                  Later
                </button>
                {release.assetUrl && (
                  <button className="btn btn-primary" onClick={onInstall} disabled={busy}>
                    <ArrowDownCircle size={13} />
                    <span>{busy ? "Updating…" : installLabel}</span>
                  </button>
                )}
              </div>
            </div>
          </>
        ) : (
          <>
            <div className="card" style={{ padding: 16, marginBottom: 16 }}>
              <div style={{ display: "flex", alignItems: "center", gap: 10 }}>
                {updateState.phase === "up-to-date" && <CheckCircle2 size={18} color="#10b981" />}
                <div>
                  <div style={{ fontSize: 13.5, fontWeight: 600 }}>
                    {updateState.phase === "checking"
                      ? "Checking GitHub Releases…"
                      : updateState.phase === "up-to-date"
                      ? "You're up to date!"
                      : updateState.phase === "error"
                      ? "Could not check for updates"
                      : "Check for new DevDock releases"}
                  </div>
                  <div style={{ fontSize: 12, color: "var(--text-secondary)", marginTop: 2 }}>
                    {updateState.error ||
                      updateState.message ||
                      `DevDock v${updateState.currentVersion} is currently installed.`}
                  </div>
                </div>
              </div>
            </div>
            <div className="row-between" style={{ justifyContent: "flex-end", gap: 8 }}>
              <button className="btn" onClick={onClose} disabled={busy}>
                Close
              </button>
              <button className="btn btn-primary" onClick={onCheckAgain} disabled={busy}>
                <RefreshCw size={13} />
                <span>{updateState.phase === "checking" ? "Checking…" : "Check Again"}</span>
              </button>
            </div>
          </>
        )}
      </div>
    </div>
  );
}
