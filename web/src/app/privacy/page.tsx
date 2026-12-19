import type { Metadata } from "next";
import { SiteFooter, SiteHeader } from "@/components/SiteChrome";
import { getLatestRelease } from "@/lib/release";

export const dynamic = "force-dynamic";

export const metadata: Metadata = {
  title: "Privacy Policy",
  description:
    "DevDock Privacy Policy: zero telemetry, local-only metadata storage, secure local credential handling, and on-device Apple Intelligence on macOS.",
  alternates: { canonical: "/privacy" },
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
              DevDock itself does not collect usage analytics, crash telemetry, device fingerprints,
              or behavioral tracking data. No third-party tracking SDKs are included. All profiles,
              project metadata, tags, custom IDE configurations, and cached repository summaries are
              stored locally on your machine. Note that this guarantee applies to DevDock itself—if
              you opt in to connecting an external AI app (see section 5), that app is governed by
              its own privacy policy.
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
            <h2>5. AI Apps (MCP, Optional — macOS)</h2>
            <p>
              DevDock includes an optional, read-only local MCP helper (<code>devdock-mcp</code>)
              that is <strong>off by default</strong>. When you explicitly enable{" "}
              <em>Allow AI apps to read DevDock data</em> in <strong>Settings &gt; AI Apps (MCP)</strong>,
              the helper runs locally as a stdio subprocess and makes no network connections.
              DevDock sends nothing anywhere.
            </p>
            <p>
              Connected AI apps can read your project names, paths, notes, checklist items, links,
              deployment URLs, and safe read-only local git status. Tokens, Keychain items, and
              GitHub account credentials are never queried or returned, and common secret formats
              are redacted. However, cloud AI apps (such as Claude, ChatGPT, or Cursor) may send
              any results they request to their own servers. To keep everything on your Mac, use a
              local model such as LM Studio.
            </p>
            <p>
              You can turn MCP access off at any time in Settings; it takes effect on the next
              request. A separate opt-in switch (<em>Allow AI apps to make changes</em>, also off by
              default) enables three non-destructive write tools—opening a project in your IDE,
              adding a note, and toggling a checklist item—routed through the running DevDock app
              over a local same-user Unix socket (permissions <code>0600</code>). Delete tools are
              never exposed. Tool calls are recorded locally in{" "}
              <code>~/Library/Application Support/DevDock/mcp-activity.log</code> (permissions{" "}
              <code>0600</code>) with timestamp, client name, tool name, outcome, and result count
              only—never note content, search queries, or paths—and can be cleared anytime with{" "}
              <em>Clear activity</em>.
            </p>
          </section>

          <section className="card">
            <h2>6. Network Access</h2>
            <p>
              DevDock only makes outbound network requests to GitHub (<code>api.github.com</code>{" "}
              and <code>github.com</code>) when you connect an account or explicitly refresh
              GitHub Actions workflows and repository details, and to check GitHub Releases for app
              updates when enabled. The bundled <code>devdock-mcp</code> helper makes no network
              requests.
            </p>
          </section>

          <section className="card">
            <h2>7. Your Data Controls</h2>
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
