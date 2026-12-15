import type { Metadata } from "next";
import Link from "next/link";
import { Download, ShieldCheck, Terminal } from "lucide-react";
import { SiteFooter, SiteHeader } from "@/components/SiteChrome";
import { getLatestRelease, REPO_LINKS } from "@/lib/release";

export const dynamic = "force-dynamic";

export const metadata: Metadata = {
  title: "Download DevDock for macOS",
  description:
    "Download DevDock DMG or portable ZIP for macOS 14+, verify SHA256 checksums, or build from source with Swift 6.",
  alternates: { canonical: "/download" },
};

export default async function DownloadPage() {
  const release = await getLatestRelease();

  return (
    <>
      <SiteHeader dmgUrl={release.dmgUrl} />
      <main className="container prose-page">
        <h1>Download DevDock {release.tag}</h1>
        <p className="lead">
          Native macOS 14+ (Apple Silicon &amp; Universal) build. Published {release.publishedAt}.
        </p>

        <div className="prose-stack">
          <section className="card">
            <h2>Official Release Artifacts</h2>
            <p style={{ marginBottom: "1rem" }}>
              Drag <strong>DevDock.app</strong> from the DMG into <strong>Applications</strong>, or
              extract the portable ZIP archive.
            </p>
            <div style={{ display: "flex", flexWrap: "wrap", gap: "0.75rem" }}>
              <a href={release.dmgUrl} className="btn btn-primary">
                <Download size={16} aria-hidden="true" />
                <span>Download DevDock-{release.version}.dmg ({release.dmgSizeLabel})</span>
              </a>
              <a href={release.zipUrl} className="btn btn-secondary">
                <span>Portable ZIP ({release.zipSizeLabel})</span>
              </a>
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
              <ShieldCheck size={18} aria-hidden="true" style={{ color: "var(--green)" }} />
              <h2 style={{ margin: 0 }}>macOS Gatekeeper Note</h2>
            </div>
            <p>
              Community builds are ad-hoc signed rather than Apple-notarized. On first launch,
              right-click <strong>DevDock.app → Open</strong>, open{" "}
              <strong>System Settings → Privacy &amp; Security → Open Anyway</strong>, or run:
            </p>
            <pre className="code-box">
              <code>xattr -cr /Applications/DevDock.app</code>
            </pre>
          </section>

          <section className="card">
            <div style={{ display: "flex", alignItems: "center", gap: "0.5rem", marginBottom: "0.5rem" }}>
              <Terminal size={18} aria-hidden="true" style={{ color: "var(--accent)" }} />
              <h2 style={{ margin: 0 }}>Build &amp; Package Locally</h2>
            </div>
            <p>Requires macOS 14+ and Swift 6 / Xcode 16+.</p>
            <pre className="code-box">
              <code>{`git clone ${REPO_LINKS.github}.git\ncd devdock\nswift build && swift test\n./scripts/build-app.sh release ${release.version} 1\n./scripts/package-dmg.sh ${release.version}`}</code>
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
