import type { Metadata } from "next";
import Link from "next/link";
import { Download, Laptop, ShieldCheck, Terminal } from "lucide-react";
import { SiteFooter, SiteHeader } from "@/components/SiteChrome";
import { SmartDownloadCTA } from "@/components/SmartDownloadCTA";
import { getLatestRelease, REPO_LINKS } from "@/lib/release";

export const revalidate = 300;

export const metadata: Metadata = {
  title: "Download DevDock for macOS, Windows & Linux",
  description:
    "Download DevDock for macOS (native Swift 6 DMG/ZIP), Windows (.exe installer, portable, MSI & ZIP), and Linux (AppImage, .deb, .rpm, .pacman, .tar.gz).",
  alternates: { canonical: "/download" },
  openGraph: {
    title: "Download DevDock for macOS, Windows & Linux",
    description:
      "Install DevDock natively on macOS (Swift 6) or download cross-platform Windows and Linux builds with SHA-256 verification.",
    url: "/download",
    images: [{ url: "/og-image.png", width: 1200, height: 630, alt: "Download DevDock" }],
  },
  twitter: {
    card: "summary_large_image",
    title: "Download DevDock for macOS, Windows & Linux",
    description:
      "Install DevDock natively on macOS (Swift 6) or download cross-platform Windows and Linux builds.",
    images: ["/og-image.png"],
  },
};

export default async function DownloadPage() {
  const release = await getLatestRelease();

  return (
    <>
      <SiteHeader dmgUrl={release.dmgUrl} versionTag={release.tag} />
      <main id="main-content" tabIndex={-1} className="container prose-page">
        <h1>Download DevDock {release.tag}</h1>
        <p className="lead">
          Native Swift 6 app for macOS 14+ and cross-platform desktop builds for Windows &amp; Linux.
          Published {release.publishedAt}.
        </p>

        <div style={{ marginBottom: "1.5rem" }}>
          <SmartDownloadCTA release={release} />
        </div>

        <section className="card" style={{ marginBottom: "2rem" }}>
          <div style={{ display: "flex", justifyContent: "space-between", alignItems: "center", flexWrap: "wrap", gap: "0.5rem", marginBottom: "0.75rem" }}>
            <h2 style={{ margin: 0 }}>What&apos;s New in {release.tag}</h2>
            <a href={release.releaseUrl} target="_blank" rel="noopener noreferrer" style={{ fontSize: "0.85rem", fontWeight: 600, color: "var(--accent)" }}>
              View on GitHub →
            </a>
          </div>
          <ul className="pillar-list" style={{ margin: 0 }}>
            {release.releaseChanges.map((item) => (
              <li key={item}>
                <span style={{ color: "var(--accent)", fontWeight: 700 }} aria-hidden="true">•</span>
                <span>{item}</span>
              </li>
            ))}
          </ul>
        </section>

        <div className="prose-stack">
          <section className="card">
            <div style={{ display: "flex", alignItems: "center", gap: "0.5rem", marginBottom: "0.5rem" }}>
              <Laptop size={18} aria-hidden="true" style={{ color: "var(--accent)" }} />
              <h2 style={{ margin: 0 }}>macOS (Native Swift 6 — Apple Silicon)</h2>
            </div>
            <p style={{ marginBottom: "1rem" }}>
              Drag <strong>DevDock.app</strong> from the DMG into <strong>Applications</strong>, or
              extract the portable ZIP archive. Includes native macOS Keychain integration, Menu Bar
              Status Widget, and on-device Apple Intelligence.
            </p>
            <div style={{ display: "flex", flexWrap: "wrap", gap: "0.75rem" }}>
              <a href={release.dmgUrl} className="btn btn-primary">
                <Download size={16} aria-hidden="true" />
                <span>Download DevDock-{release.version}.dmg ({release.dmgSizeLabel})</span>
              </a>
              <a href={release.zipUrl} className="btn btn-secondary">
                <span>Portable ZIP ({release.zipSizeLabel})</span>
              </a>
            </div>
          </section>

          <section className="card">
            <h2>Windows (10 &amp; 11 — x64 / arm64)</h2>
            <p style={{ marginBottom: "1rem" }}>
              Install with the Windows setup wizard, MSI installer, portable executable, or ZIP archive.
            </p>
            <div style={{ display: "flex", flexWrap: "wrap", gap: "0.75rem" }}>
              <a href={release.winSetupUrl} className="btn btn-primary">
                <Download size={16} aria-hidden="true" />
                <span>Installer x64 ({release.winSetupSizeLabel})</span>
              </a>
              <a href={release.winSetupArm64Url} className="btn btn-secondary">
                <span>Installer ARM64 (.exe)</span>
              </a>
              <a href={release.winPortableUrl} className="btn btn-secondary">
                <span>Portable x64 ({release.winPortableSizeLabel})</span>
              </a>
              <a href={release.winPortableArm64Url} className="btn btn-secondary">
                <span>Portable ARM64 (.exe)</span>
              </a>
              <a href={release.winMsiUrl} className="btn btn-secondary">
                <span>MSI (.msi)</span>
              </a>
              <a href={release.winZipUrl} className="btn btn-secondary">
                <span>ZIP x64 (.zip)</span>
              </a>
              <a href={release.winZipArm64Url} className="btn btn-secondary">
                <span>ZIP ARM64 (.zip)</span>
              </a>
            </div>
          </section>

          <section className="card">
            <h2>Linux Distributions (x64 &amp; arm64)</h2>
            <p style={{ marginBottom: "1rem" }}>
              Choose a universal AppImage, Ubuntu/Debian <code>.deb</code>, Fedora/RHEL/openSUSE{" "}
              <code>.rpm</code>, Arch/Manjaro <code>.pacman</code>, or <code>.tar.gz</code> archive.
            </p>
            <div style={{ display: "flex", flexWrap: "wrap", gap: "0.75rem" }}>
              <a href={release.linuxAppImageUrl} className="btn btn-primary">
                <Download size={16} aria-hidden="true" />
                <span>AppImage x64 ({release.linuxAppImageSizeLabel})</span>
              </a>
              <a href={release.linuxAppImageArm64Url} className="btn btn-secondary">
                <span>AppImage ARM64</span>
              </a>
              <a href={release.linuxDebUrl} className="btn btn-secondary">
                <span>.deb x64 ({release.linuxDebSizeLabel})</span>
              </a>
              <a href={release.linuxDebArm64Url} className="btn btn-secondary">
                <span>.deb ARM64</span>
              </a>
              <a href={release.linuxRpmUrl} className="btn btn-secondary">
                <span>.rpm x64 ({release.linuxRpmSizeLabel})</span>
              </a>
              <a href={release.linuxRpmArm64Url} className="btn btn-secondary">
                <span>.rpm ARM64</span>
              </a>
              <a href={release.linuxPacmanUrl} className="btn btn-secondary">
                <span>.pacman (Arch / Manjaro)</span>
              </a>
              <a href={release.linuxTarUrl} className="btn btn-secondary">
                <span>.tar.gz x64</span>
              </a>
              <a href={release.linuxTarArm64Url} className="btn btn-secondary">
                <span>.tar.gz ARM64</span>
              </a>
            </div>
          </section>

          <section id="all-files" className="card">
            <h2>All Release Files ({release.tag})</h2>
            {release.allAssets.length > 0 ? (
              <div style={{ display: "flex", flexDirection: "column", gap: "0.5rem", marginBottom: "1rem" }}>
                {release.allAssets.map((asset) => (
                  <a
                    key={asset.name}
                    href={asset.url}
                    style={{
                      display: "flex",
                      justifyContent: "space-between",
                      alignItems: "center",
                      padding: "0.5rem 0.75rem",
                      borderRadius: "8px",
                      border: "1px solid var(--border)",
                      fontSize: "0.86rem",
                    }}
                  >
                    <span style={{ fontFamily: "var(--font-mono), monospace" }}>{asset.name}</span>
                    <span style={{ color: "var(--text-muted)", fontSize: "0.8rem" }}>{asset.sizeLabel}</span>
                  </a>
                ))}
              </div>
            ) : (
              <p style={{ marginBottom: "1rem" }}>
                Full binary list will appear once the release finishes publishing.
              </p>
            )}
            <div style={{ display: "flex", flexWrap: "wrap", gap: "0.75rem" }}>
              <a href={release.checksumsUrl} className="btn btn-secondary">
                <span>SHA256SUMS.txt</span>
              </a>
              <a
                href={release.releaseUrl}
                target="_blank"
                rel="noopener noreferrer"
                className="btn btn-secondary"
              >
                <span>GitHub Release Notes</span>
              </a>
            </div>
          </section>

          <section className="card">
            <div style={{ display: "flex", alignItems: "center", gap: "0.5rem", marginBottom: "0.5rem" }}>
              <ShieldCheck size={18} aria-hidden="true" style={{ color: "var(--emerald)" }} />
              <h2 style={{ margin: 0 }}>macOS Gatekeeper Note</h2>
            </div>
            <p style={{ marginBottom: "0.75rem" }}>
              DevDock is open source and not notarized (Apple notarization requires a paid Developer
              membership). macOS Gatekeeper stays fully enabled — complete this one-time step on
              first launch:
            </p>
            <ol style={{ margin: "0 0 0.85rem 1.25rem", display: "grid", gap: "0.35rem", fontSize: "0.92rem" }}>
              <li>
                Open the DMG and drag <strong>DevDock.app</strong> into{" "}
                <strong>Applications</strong>.
              </li>
              <li>
                Open <strong>DevDock</strong>. When macOS says it can&apos;t verify the app, click{" "}
                <strong>Done</strong> (not Move to Bin).
              </li>
              <li>
                Go to <strong>System Settings → Privacy &amp; Security</strong>, scroll to{" "}
                <strong>Security</strong>, and click <strong>Open Anyway</strong>.
              </li>
              <li>
                Confirm with Touch ID or your password, then click <strong>Open</strong>.
              </li>
            </ol>
            <p style={{ fontSize: "0.86rem", color: "var(--text-muted)", marginBottom: "0.5rem" }}>
              Note: <strong>Open Anyway</strong> appears for about an hour after a blocked launch.
              Alternative Terminal command (after moving to Applications):
            </p>
            <pre className="code-box">
              <code>xattr -dr com.apple.quarantine /Applications/DevDock.app</code>
            </pre>
          </section>

          <section className="card">
            <div style={{ display: "flex", alignItems: "center", gap: "0.5rem", marginBottom: "0.5rem" }}>
              <Terminal size={18} aria-hidden="true" style={{ color: "var(--accent)" }} />
              <h2 style={{ margin: 0 }}>Build &amp; Package Locally</h2>
            </div>
            <p>macOS native (Swift 6 / Xcode 16+):</p>
            <pre className="code-box">
              <code>{`git clone ${REPO_LINKS.github}.git\ncd devdock\nswift build && swift test\n./scripts/build-app.sh release ${release.version} 1\n./scripts/package-dmg.sh ${release.version}`}</code>
            </pre>
            <p style={{ marginTop: "1rem" }}>Windows &amp; Linux (Node.js 22+):</p>
            <pre className="code-box">
              <code>{`cd devdock/electron\nnpm ci\nnpm run dist:linux   # or npm run dist:win`}</code>
            </pre>
          </section>

          <p style={{ fontSize: "0.9rem", color: "var(--text-muted)" }}>
            Review our <Link href="/privacy" style={{ textDecoration: "underline" }}>Privacy Policy</Link>{" "}
            and <Link href="/terms" style={{ textDecoration: "underline" }}>Terms &amp; Licenses</Link>.
          </p>
        </div>
      </main>
      <SiteFooter />
    </>
  );
}
