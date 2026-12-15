import type { Metadata } from "next";
import { SiteFooter, SiteHeader } from "@/components/SiteChrome";
import { getLatestRelease } from "@/lib/release";

export const dynamic = "force-dynamic";

export const metadata: Metadata = {
  title: "Privacy Policy",
  description:
    "DevDock Privacy Policy: zero telemetry, local-only SQLite storage, macOS Keychain security, and on-device Apple Intelligence.",
  alternates: { canonical: "/privacy" },
};

export default async function PrivacyPage() {
  const release = await getLatestRelease();

  return (
    <>
      <SiteHeader dmgUrl={release.dmgUrl} />
      <main className="container prose-page">
        <h1>Privacy Policy</h1>
        <p className="lead">
          How DevDock handles your local code, credentials, on-device AI, and network access.
        </p>

        <div className="prose-stack">
          <section className="card">
            <h2>Zero Telemetry &amp; Zero Analytics</h2>
            <p>
              DevDock does not collect usage analytics, crash telemetry, device fingerprints, or
              behavioral tracking data. No third-party tracking SDKs are included in the app.
            </p>
          </section>

          <section className="card">
            <h2>Local-Only Metadata Storage</h2>
            <p>
              All profiles, project metadata, tags, custom IDE configurations, and cached repository
              summaries are stored locally on your Mac in SQLite at{" "}
              <code>~/Library/Application Support/DevDock/devdock.sqlite</code>.
            </p>
          </section>

          <section className="card">
            <h2>Non-Destructive Project Management</h2>
            <p>
              Removing a project or profile from DevDock only removes its index entry from the local
              database. Your source code and folders on disk are never deleted.
            </p>
          </section>

          <section className="card">
            <h2>macOS Keychain &amp; On-Device Apple Intelligence</h2>
            <p>
              GitHub credentials are stored securely in the macOS Keychain or read via your
              authenticated local <code>gh</code> CLI session. Project suggestions and AI briefs run
              locally using Apple Foundation Models (or deterministic heuristics)—your prompts and
              code are never sent to external AI servers.
            </p>
          </section>

          <section className="card">
            <h2>User-Initiated Network Connections Only</h2>
            <p>
              DevDock only makes outbound network requests to GitHub (<code>api.github.com</code> /{" "}
              <code>github.com</code>) when you explicitly connect an account or refresh repository
              pull requests, issues, and commits.
            </p>
          </section>
        </div>
      </main>
      <SiteFooter />
    </>
  );
}
