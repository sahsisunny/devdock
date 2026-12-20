import type { Metadata } from "next";
import { SiteFooter, SiteHeader } from "@/components/SiteChrome";
import { getLatestRelease } from "@/lib/release";

export const revalidate = 300;

export const metadata: Metadata = {
  title: "Privacy Policy",
  description:
    "DevDock Privacy Policy: zero telemetry, local-only metadata storage, secure local credential handling, and on-device Apple Intelligence on macOS.",
  alternates: { canonical: "/privacy" },
  openGraph: {
    title: "DevDock Privacy Policy",
    description:
      "Zero telemetry, local-first storage, Keychain-secured credentials, and on-device Apple Intelligence.",
    url: "/privacy",
    images: [{ url: "/og-image.png", width: 1200, height: 630, alt: "DevDock Privacy Policy" }],
  },
  twitter: {
    card: "summary_large_image",
    title: "DevDock Privacy Policy",
    description:
      "Zero telemetry, local-first storage, Keychain-secured credentials, and on-device Apple Intelligence.",
    images: ["/og-image.png"],
  },
};

export default async function PrivacyPage() {
  const release = await getLatestRelease();

  return (
    <>
      <SiteHeader dmgUrl={release.dmgUrl} versionTag={release.tag} />
      <main id="main-content" tabIndex={-1} className="container prose-page">
        <h1>Privacy Policy</h1>
        <p className="lead">
          Last updated December 2026 • DevDock for macOS, Windows &amp; Linux.
        </p>

        <div className="prose-stack">
          <section className="card">
            <h2>1. Local-First Data &amp; Zero Telemetry</h2>
            <p>
              DevDock does not collect usage analytics, crash telemetry, device fingerprints, or
              behavioral tracking data. No third-party tracking SDKs are included. All profiles,
              project metadata, tags, custom IDE configurations, and cached repository summaries are
              stored locally on your machine.
            </p>
          </section>

          <section className="card">
            <h2>2. Non-Destructive Project Indexing</h2>
            <p>
              DevDock indexes folders and <code>.code-workspace</code> files that you explicitly
              add. Removing a project or profile from DevDock only removes its entry from the local
              database—your source code and directories on disk are never modified or deleted.
            </p>
          </section>

          <section className="card">
            <h2>3. Credentials &amp; Keychain Security</h2>
            <p>
              GitHub credentials are stored securely in the macOS Keychain (on macOS) or read via
              your authenticated local <code>gh</code> CLI session. Access tokens are never written
              to plain-text logs or shared outside your device.
            </p>
          </section>

          <section className="card">
            <h2>4. On-Device Intelligence (macOS)</h2>
            <p>
              On macOS, project suggestions and AI briefs run locally using Apple Foundation Models
              when available, or fall back to deterministic on-device heuristics. Your prompts and
              source code are never sent to external AI servers.
            </p>
          </section>

          <section className="card">
            <h2>5. Network Access</h2>
            <p>
              DevDock only makes outbound network requests to GitHub (<code>api.github.com</code>{" "}
              and <code>github.com</code>) when you connect an account, refresh GitHub Actions
              workflows and repository details, or check for and download app updates.
            </p>
          </section>

          <section className="card">
            <h2>6. Your Data Controls</h2>
            <p>
              You have full control over your local data. You can export a portable backup, inspect
              your DevDock data folder, or wipe all DevDock data at any time from Settings.
            </p>
          </section>
        </div>
      </main>
      <SiteFooter />
    </>
  );
}
