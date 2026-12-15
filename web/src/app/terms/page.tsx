import type { Metadata } from "next";
import { SiteFooter, SiteHeader } from "@/components/SiteChrome";
import { getLatestRelease } from "@/lib/release";

export const dynamic = "force-dynamic";

export const metadata: Metadata = {
  title: "Terms & Licenses",
  description:
    "DevDock Terms of Use, open-source acknowledgments, and macOS system permissions disclosure.",
  alternates: { canonical: "/terms" },
};

export default async function TermsPage() {
  const release = await getLatestRelease();

  return (
    <>
      <SiteHeader dmgUrl={release.dmgUrl} />
      <main className="container prose-page">
        <h1>Terms &amp; Licenses</h1>
        <p className="lead">
          Terms of use, third-party acknowledgments, and macOS permissions.
        </p>

        <div className="prose-stack">
          <section className="card">
            <h2>Terms of Use &amp; Copyright</h2>
            <p>
              Copyright © 2026 Sunny Sahsi (@sahsisunny). DevDock is provided &ldquo;as is&rdquo;,
              without warranty of any kind, express or implied. You retain 100% ownership and
              responsibility for all local repositories, <code>.code-workspace</code> files,
              credentials, and deployments managed through the application.
            </p>
          </section>

          <section className="card">
            <h2>Open Source &amp; System Frameworks</h2>
            <p>
              Built with Swift 6, SwiftUI, AppKit, Security, UniformTypeIdentifiers, and Apple
              FoundationModels (Apple Inc.). Uses SQLite3 (Public Domain) via macOS system{" "}
              <code>libsqlite3</code> and optional integration with locally installed{" "}
              <code>git</code> (GPLv2) and GitHub CLI <code>gh</code> (MIT License).
            </p>
          </section>

          <section className="card">
            <h2>macOS Permissions &amp; Access</h2>
            <p>
              File system access is used strictly to scan user-selected project folders, read{" "}
              <code>.code-workspace</code> manifests, inspect <code>.git</code> status, and launch
              your configured IDEs. Keychain access is used to securely store and retrieve personal
              access tokens for GitHub account switching.
            </p>
          </section>
        </div>
      </main>
      <SiteFooter />
    </>
  );
}
