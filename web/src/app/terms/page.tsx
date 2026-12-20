import type { Metadata } from "next";
import { SiteFooter, SiteHeader } from "@/components/SiteChrome";
import { getLatestRelease } from "@/lib/release";

export const revalidate = 300;

export const metadata: Metadata = {
  title: "Terms & Licenses",
  description:
    "DevDock Terms of Use, open-source acknowledgments, and system permissions disclosure.",
  alternates: { canonical: "/terms" },
  openGraph: {
    title: "DevDock Terms & Licenses",
    description:
      "Terms of use, system permissions disclosure, and open-source acknowledgments for DevDock.",
    url: "/terms",
    images: [{ url: "/og-image.png", width: 1200, height: 630, alt: "DevDock Terms & Licenses" }],
  },
  twitter: {
    card: "summary_large_image",
    title: "DevDock Terms & Licenses",
    description:
      "Terms of use, system permissions disclosure, and open-source acknowledgments for DevDock.",
    images: ["/og-image.png"],
  },
};

export default async function TermsPage() {
  const release = await getLatestRelease();

  return (
    <>
      <SiteHeader dmgUrl={release.dmgUrl} versionTag={release.tag} />
      <main id="main-content" tabIndex={-1} className="container prose-page">
        <h1>Terms &amp; Licenses</h1>
        <p className="lead">
          Terms of use, copyright, and third-party acknowledgments.
        </p>

        <div className="prose-stack">
          <section className="card">
            <h2>1. Terms of Use &amp; Ownership</h2>
            <p>
              Copyright © 2026 Sunny Sahsi (@sahsisunny). Released under the{" "}
              <a
                href="https://github.com/sahsisunny/devdock/blob/main/LICENSE"
                target="_blank"
                rel="noopener noreferrer"
                style={{ textDecoration: "underline" }}
              >
                MIT License
              </a>
              . DevDock is provided &ldquo;as is&rdquo;, without warranty of any kind, express or
              implied. You retain 100% ownership and responsibility for all local repositories,{" "}
              <code>.code-workspace</code> files, credentials, and deployments managed through the
              application.
            </p>
          </section>

          <section className="card">
            <h2>2. System Permissions</h2>
            <p>
              File System access is used strictly to scan user-selected project folders, read{" "}
              <code>.code-workspace</code> manifests, inspect <code>.git</code> status, and launch
              your configured IDEs. On macOS, Keychain access is used solely to store and retrieve
              personal access tokens for GitHub account switching and repository syncing.
            </p>
          </section>

          <section className="card">
            <h2>3. Native &amp; Cross-Platform Frameworks</h2>
            <p>
              The macOS edition is built with Swift 6, SwiftUI, AppKit, Security,
              UniformTypeIdentifiers, SQLite3 (Public Domain), and Apple FoundationModels (Apple
              Inc.). The Windows and Linux desktop editions are built with Electron (MIT), React
              (MIT), TypeScript (Apache-2.0), and Lucide Icons (ISC).
            </p>
          </section>

          <section className="card">
            <h2>4. Open Source Integrations</h2>
            <p>
              Optional integration with locally installed <code>git</code> (GPLv2) and GitHub CLI{" "}
              <code>gh</code> (MIT License) executables on your machine.
            </p>
          </section>
        </div>
      </main>
      <SiteFooter />
    </>
  );
}
