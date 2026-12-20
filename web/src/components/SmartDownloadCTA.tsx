"use client";

import { useEffect, useState } from "react";
import Link from "next/link";
import { Check, Download, Laptop, Monitor, Terminal } from "lucide-react";
import type { ReleaseInfo } from "@/lib/release";
import { REPO_LINKS } from "@/lib/release";

type OSKind = "macos" | "windows" | "linux";
type ArchKind = "x64" | "arm64";
type LinuxDistroHint = "appimage" | "deb" | "rpm" | "pacman";

interface DetectedSystem {
  os: OSKind;
  arch: ArchKind;
  linuxHint: LinuxDistroHint;
}

function detectClientSystem(): DetectedSystem {
  if (typeof navigator === "undefined") {
    return { os: "macos", arch: "arm64", linuxHint: "appimage" };
  }

  const ua = (navigator.userAgent || "").toLowerCase();
  const platform = (
    (navigator as Navigator & { userAgentData?: { platform?: string } }).userAgentData?.platform ||
    navigator.platform ||
    ""
  ).toLowerCase();

  let os: OSKind = "macos";
  if (platform.includes("win") || ua.includes("windows")) {
    os = "windows";
  } else if (platform.includes("linux") || ua.includes("linux") || ua.includes("x11")) {
    os = "linux";
  } else {
    os = "macos";
  }

  const arch: ArchKind =
    ua.includes("arm64") || ua.includes("aarch64") || platform.includes("arm") ? "arm64" : "x64";

  let linuxHint: LinuxDistroHint = "appimage";
  if (ua.includes("ubuntu") || ua.includes("debian") || ua.includes("mint") || ua.includes("pop")) {
    linuxHint = "deb";
  } else if (
    ua.includes("fedora") ||
    ua.includes("red hat") ||
    ua.includes("rhel") ||
    ua.includes("centos") ||
    ua.includes("suse")
  ) {
    linuxHint = "rpm";
  } else if (ua.includes("arch") || ua.includes("manjaro")) {
    linuxHint = "pacman";
  }

  return { os, arch, linuxHint };
}

export function SmartDownloadCTA({ release }: { release: ReleaseInfo }) {
  const [detected, setDetected] = useState<DetectedSystem | null>(null);
  const [selectedOS, setSelectedOS] = useState<OSKind>("macos");

  useEffect(() => {
    const sys = detectClientSystem();
    setDetected(sys);
    setSelectedOS(sys.os);
  }, []);

  const currentArch = detected?.arch ?? "x64";

  const primaryCTA = (() => {
    if (selectedOS === "windows") {
      return {
        label: `Download for Windows (${currentArch === "arm64" ? "ARM64" : "x64"} .exe)`,
        href: currentArch === "arm64" ? release.winSetupArm64Url : release.winSetupUrl,
        subLabel: "Windows 10 & 11 • Native Installer",
      };
    }
    if (selectedOS === "linux") {
      const hint = detected?.linuxHint ?? "appimage";
      if (hint === "deb") {
        return {
          label: `Download .deb for Ubuntu / Debian (${currentArch})`,
          href: currentArch === "arm64" ? release.linuxDebArm64Url : release.linuxDebUrl,
          subLabel: "Debian, Ubuntu, Mint, Pop!_OS",
        };
      }
      if (hint === "rpm") {
        return {
          label: `Download .rpm for Fedora / RHEL (${currentArch})`,
          href: currentArch === "arm64" ? release.linuxRpmArm64Url : release.linuxRpmUrl,
          subLabel: "Fedora, RHEL, CentOS, openSUSE",
        };
      }
      if (hint === "pacman") {
        return {
          label: "Download .pacman for Arch / Manjaro",
          href: release.linuxPacmanUrl,
          subLabel: "Arch Linux, Manjaro, EndeavourOS",
        };
      }
      return {
        label: `Download AppImage for Linux (${currentArch})`,
        href: currentArch === "arm64" ? release.linuxAppImageArm64Url : release.linuxAppImageUrl,
        subLabel: "Universal Linux AppImage",
      };
    }
    return {
      label: `Download for macOS (${release.tag})`,
      href: release.dmgUrl,
      subLabel: "Native Swift 6 • Apple Silicon",
    };
  })();

  return (
    <div style={{ marginBottom: "1.75rem" }}>
      {/* Primary Auto-Detected Download CTA */}
      <div className="hero-cta">
        <a href={primaryCTA.href} className="btn btn-primary">
          <Download size={17} aria-hidden="true" />
          <span>{primaryCTA.label}</span>
        </a>
        <Link href="/download" className="btn btn-secondary">
          <span>All Platforms &amp; Distros</span>
        </Link>
        <a
          href={release.releaseUrl}
          target="_blank"
          rel="noopener noreferrer"
          className="btn btn-secondary"
        >
          <span>Release {release.tag}</span>
        </a>
        <a
          href={REPO_LINKS.github}
          target="_blank"
          rel="noopener noreferrer"
          className="btn btn-secondary"
        >
          <span>GitHub</span>
        </a>
      </div>

      <p
        style={{
          margin: "0.75rem 0 0",
          fontSize: "0.82rem",
          color: "var(--text-muted)",
          textAlign: "center",
        }}
      >
        {primaryCTA.subLabel}
      </p>

      {/* Platform Switcher + Other Distro Quick Links */}
      <div
        style={{
          marginTop: "1rem",
          display: "flex",
          flexDirection: "column",
          alignItems: "center",
          gap: "0.65rem",
        }}
      >
        <div
          style={{
            display: "inline-flex",
            flexWrap: "wrap",
            justifyContent: "center",
            gap: "0.45rem",
          }}
        >
          {(
            [
              { id: "macos", label: "macOS", icon: Laptop },
              { id: "windows", label: "Windows", icon: Monitor },
              { id: "linux", label: "Linux", icon: Terminal },
            ] as const
          ).map(({ id, label, icon: Icon }) => {
            const isSelected = selectedOS === id;
            const isDetected = detected?.os === id;
            return (
              <button
                key={id}
                type="button"
                aria-pressed={isSelected}
                onClick={() => setSelectedOS(id)}
                className={`btn btn-sm ${isSelected ? "btn-primary" : "btn-secondary"}`}
                style={{ fontSize: "0.8rem", padding: "0.35rem 0.75rem" }}
              >
                <Icon size={13} aria-hidden="true" />
                <span>{label}</span>
                {isDetected && (
                  <span
                    style={{
                      display: "inline-flex",
                      alignItems: "center",
                      gap: "2px",
                      fontSize: "0.7rem",
                      opacity: 0.9,
                    }}
                  >
                    <Check size={11} aria-hidden="true" />
                    <span>{" "}Detected</span>
                  </span>
                )}
              </button>
            );
          })}
        </div>

        {/* Distro / Package Options for Selected OS */}
        <div
          style={{
            display: "flex",
            flexWrap: "wrap",
            justifyContent: "center",
            gap: "0.65rem",
            fontSize: "0.82rem",
            color: "var(--text-muted)",
          }}
        >
          {selectedOS === "macos" && (
            <>
              <a href={release.dmgUrl} style={{ textDecoration: "underline" }}>
                DMG ({release.dmgSizeLabel})
              </a>
              <span>·</span>
              <a href={release.zipUrl} style={{ textDecoration: "underline" }}>
                Portable ZIP ({release.zipSizeLabel})
              </a>
            </>
          )}

          {selectedOS === "windows" && (
            <>
              <a href={release.winSetupUrl} style={{ textDecoration: "underline" }}>
                Setup x64 (.exe)
              </a>
              <span>·</span>
              <a href={release.winSetupArm64Url} style={{ textDecoration: "underline" }}>
                Setup ARM64 (.exe)
              </a>
              <span>·</span>
              <a href={release.winPortableUrl} style={{ textDecoration: "underline" }}>
                Portable x64 (.exe)
              </a>
              <span>·</span>
              <a href={release.winPortableArm64Url} style={{ textDecoration: "underline" }}>
                Portable ARM64 (.exe)
              </a>
              <span>·</span>
              <a href={release.winMsiUrl} style={{ textDecoration: "underline" }}>
                MSI (.msi)
              </a>
              <span>·</span>
              <a href={release.winZipUrl} style={{ textDecoration: "underline" }}>
                ZIP x64 (.zip)
              </a>
              <span>·</span>
              <a href={release.winZipArm64Url} style={{ textDecoration: "underline" }}>
                ZIP ARM64 (.zip)
              </a>
            </>
          )}

          {selectedOS === "linux" && (
            <>
              <a href={release.linuxAppImageUrl} style={{ textDecoration: "underline" }}>
                AppImage (x86_64)
              </a>
              <span>·</span>
              <a href={release.linuxAppImageArm64Url} style={{ textDecoration: "underline" }}>
                AppImage (ARM64)
              </a>
              <span>·</span>
              <a href={release.linuxDebUrl} style={{ textDecoration: "underline" }}>
                Ubuntu / Debian .deb (amd64)
              </a>
              <span>·</span>
              <a href={release.linuxDebArm64Url} style={{ textDecoration: "underline" }}>
                .deb (ARM64)
              </a>
              <span>·</span>
              <a href={release.linuxRpmUrl} style={{ textDecoration: "underline" }}>
                Fedora / RHEL .rpm (x86_64)
              </a>
              <span>·</span>
              <a href={release.linuxRpmArm64Url} style={{ textDecoration: "underline" }}>
                .rpm (aarch64)
              </a>
              <span>·</span>
              <a href={release.linuxPacmanUrl} style={{ textDecoration: "underline" }}>
                Arch / Manjaro (.pacman)
              </a>
              <span>·</span>
              <a href={release.linuxTarUrl} style={{ textDecoration: "underline" }}>
                tar.gz (x64)
              </a>
              <span>·</span>
              <a href={release.linuxTarArm64Url} style={{ textDecoration: "underline" }}>
                tar.gz (ARM64)
              </a>
            </>
          )}

          <span>·</span>
          <a href={release.checksumsUrl} style={{ textDecoration: "underline" }}>
            SHA256SUMS.txt
          </a>
        </div>
      </div>
    </div>
  );
}
