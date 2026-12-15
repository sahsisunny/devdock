import Link from "next/link";
import {
  Cpu,
  Download,
  FolderKanban,
  GitBranch,
  HardDrive,
  Laptop,
  Layers,
  ShieldCheck,
  Sparkles,
  Terminal,
} from "lucide-react";
import { SiteFooter, SiteHeader } from "@/components/SiteChrome";
import { getLatestRelease, REPO_LINKS, SITE_URL } from "@/lib/release";

export const dynamic = "force-dynamic";

const FEATURES = [
  {
    icon: Layers,
    title: "Profiles & .code-workspace Support",
    description:
      "Group projects into Personal, Office, or Freelance profiles. Attach Antigravity, Cursor, or VS Code .code-workspace files with custom icons and folder counts.",
  },
  {
    icon: FolderKanban,
    title: "Project Command Center",
    description:
      "Per-project workspace with configurable tabs for Overview, Repositories, Pull Requests, Issues, Commits, Deployments, Links, and quick Finder/Terminal actions.",
  },
  {
    icon: Sparkles,
    title: "On-Device Apple Intelligence",
    description:
      "Suggests descriptions, categories, tags, and domain icons locally using Apple Foundation Models with deterministic heuristic fallback — zero cloud AI.",
  },
  {
    icon: GitBranch,
    title: "Multi-Account Git & GitHub",
    description:
      "Detects multiple local GitHub accounts, maps defaults per Profile or project, and switches active `gh` CLI context automatically when launching.",
  },
  {
    icon: Laptop,
    title: "Smart IDE Launcher & Shortcuts",
    description:
      "Auto-detects Antigravity, Cursor, VS Code, Xcode, Android Studio, and custom editors, and builds portable .app shortcuts for your Dock or Desktop.",
  },
  {
    icon: HardDrive,
    title: "Local Folder Organization & Backups",
    description:
      "Optionally organize profile folders into one root directory, customize Categories & Statuses, and export or restore full SQLite database backups.",
  },
];

const HOW_IT_WORKS = [
  {
    step: "01",
    title: "Local-First Workspace Indexing",
    detail:
      "DevDock indexes your local project directories and .code-workspace manifests inside SQLite at ~/Library/Application Support/DevDock without modifying or deleting your code.",
  },
  {
    step: "02",
    title: "Smart IDE & Shortcut Launching",
    detail:
      "Detects installed editors automatically and launches any project or workspace in your preferred IDE — or generates standalone .app shortcuts.",
  },
  {
    step: "03",
    title: "Multi-Account Git & GitHub Sync",
    detail:
      "Maps personal and work GitHub accounts per Profile or project, switches `gh` CLI credentials on launch, and fetches PRs, issues, and commits on demand.",
  },
  {
    step: "04",
    title: "On-Device Apple Intelligence",
    detail:
      "Runs Apple Foundation Models locally on macOS 26+ (or local heuristics on macOS 14+) so your code, prompts, and metadata never leave your Mac.",
  },
];

const FAQS = [
  {
    q: "Does DevDock upload my code or send telemetry?",
    a: "No. DevDock has zero telemetry, zero analytics, and zero third-party tracking SDKs. All workspace metadata is stored locally in SQLite, and AI suggestions run on-device.",
  },
  {
    q: "Will deleting a project in DevDock delete my files on disk?",
    a: "Never. Removing a project or profile from DevDock only removes its index entry from the local SQLite database. Your source code and folders remain untouched.",
  },
  {
    q: "Why does macOS Gatekeeper show a prompt on first launch?",
    a: "Community releases are ad-hoc signed rather than Apple-notarized. Right-click DevDock.app → Open, use System Settings → Privacy & Security → Open Anyway, or run `xattr -cr /Applications/DevDock.app`.",
  },
  {
    q: "Which macOS versions and IDEs are supported?",
    a: "DevDock requires macOS 14+ (Apple Silicon & Universal; macOS 26+ recommended for on-device Apple Intelligence). It auto-detects Antigravity, Cursor, VS Code, Xcode, Android Studio, and custom editors.",
  },
];

export default async function HomePage() {
  const release = await getLatestRelease();

  const jsonLd = {
    "@context": "https://schema.org",
    "@graph": [
      {
        "@type": "SoftwareApplication",
        name: "DevDock",
        applicationCategory: "DeveloperApplication",
        operatingSystem: "macOS 14.0+",
        softwareVersion: release.version,
        url: SITE_URL,
        downloadUrl: release.dmgUrl,
        screenshot: `${SITE_URL}/screenshots/devdock-overview.png`,
        description:
          "Native macOS Developer Workspace & Project Command Center built with Swift 6, SwiftUI, SQLite, and on-device Apple Intelligence.",
        offers: {
          "@type": "Offer",
          price: "0",
          priceCurrency: "USD",
        },
        author: {
          "@type": "Person",
          name: "Sunny Sahsi",
          url: REPO_LINKS.developerSite,
          sameAs: [REPO_LINKS.developerGithub],
        },
      },
      {
        "@type": "FAQPage",
        mainEntity: FAQS.map((item) => ({
          "@type": "Question",
          name: item.q,
          acceptedAnswer: {
            "@type": "Answer",
            text: item.a,
          },
        })),
      },
    ],
  };

  return (
    <>
      <script
        type="application/ld+json"
        dangerouslySetInnerHTML={{ __html: JSON.stringify(jsonLd) }}
      />

      <SiteHeader dmgUrl={release.dmgUrl} />

      <main>
        {/* Hero */}
        <section className="hero">
          <div className="container">
            <div className="pill-row">
              <span className="pill pill-accent">
                <Sparkles size={14} aria-hidden="true" />
                Release {release.tag}
              </span>
              <span className="pill">
                <Cpu size={14} aria-hidden="true" />
                Swift 6 · SwiftUI · Apple Intelligence
              </span>
              <span className="pill">
                <ShieldCheck size={14} aria-hidden="true" />
                100% Local-First · Zero Telemetry
              </span>
            </div>

            <h1>Your macOS Developer Command Center</h1>
            <p className="hero-sub">
              Organize local projects, <code>.code-workspace</code> files, multi-account GitHub
              repositories, and preferred IDEs into clean Profiles — without ever touching or
              deleting your code.
            </p>

            <div className="hero-cta">
              <a href={release.dmgUrl} className="btn btn-primary">
                <Download size={17} aria-hidden="true" />
                <span>Download DMG ({release.tag})</span>
              </a>
              <a href={release.zipUrl} className="btn btn-secondary">
                <span>Portable ZIP</span>
              </a>
              <a
                href={REPO_LINKS.github}
                target="_blank"
                rel="noopener noreferrer"
                className="btn btn-secondary"
              >
                <span>View on GitHub</span>
              </a>
            </div>

            <p className="hero-meta">
              macOS 14+ (Apple Silicon &amp; Universal) · {release.dmgSizeLabel} ·{" "}
              <a href={release.checksumsUrl} style={{ textDecoration: "underline" }}>
                SHA256 Checksums
              </a>{" "}
              · Gatekeeper: <code>xattr -cr /Applications/DevDock.app</code>
            </p>

            <div className="screenshot-frame">
              <img
                src="/screenshots/devdock-overview.png"
                alt="DevDock macOS workspace showing sidebar profiles, project cards, and command center"
                width={1440}
                height={900}
                fetchPriority="high"
              />
            </div>
          </div>
        </section>

        {/* Features */}
        <section id="features" className="section">
          <div className="container">
            <div className="section-header">
              <span className="section-kicker">Features</span>
              <h2>Built for multi-project, multi-account workflows</h2>
              <p>
                Everything you need to switch contexts cleanly between personal side projects,
                client work, and office repositories.
              </p>
            </div>

            <div className="grid-3">
              {FEATURES.map((feature) => {
                const Icon = feature.icon;
                return (
                  <article key={feature.title} className="card">
                    <div className="card-icon">
                      <Icon size={20} aria-hidden="true" />
                    </div>
                    <h3>{feature.title}</h3>
                    <p>{feature.description}</p>
                  </article>
                );
              })}
            </div>
          </div>
        </section>

        {/* How It Works */}
        <section id="how-it-works" className="section">
          <div className="container">
            <div className="section-header">
              <span className="section-kicker">Architecture</span>
              <h2>How DevDock works under the hood</h2>
              <p>
                Native AppKit &amp; SwiftUI performance backed by local SQLite, macOS Keychain, and
                on-device Apple Foundation Models.
              </p>
            </div>

            <div className="grid-2">
              {HOW_IT_WORKS.map((item) => (
                <article key={item.step} className="card">
                  <span
                    style={{
                      display: "inline-block",
                      fontFamily: "var(--font-mono), monospace",
                      fontSize: "0.78rem",
                      fontWeight: 700,
                      color: "var(--accent)",
                      marginBottom: "0.4rem",
                    }}
                  >
                    STEP {item.step}
                  </span>
                  <h3>{item.title}</h3>
                  <p>{item.detail}</p>
                </article>
              ))}
            </div>
          </div>
        </section>

        {/* Demo Video */}
        <section id="demo" className="section">
          <div className="container">
            <div className="section-header">
              <span className="section-kicker">Walkthrough</span>
              <h2>See DevDock in action</h2>
              <p>
                Watch the AI-narrated walkthrough covering Profiles, Project Command Center, IDE
                shortcuts, and on-device Apple Intelligence.
              </p>
            </div>

            <div className="screenshot-frame">
              <video
                controls
                preload="metadata"
                poster="/screenshots/devdock-overview.png"
                aria-label="DevDock macOS app walkthrough video"
              >
                <source src="/demo/devdock-demo.mp4" type="video/mp4" />
              </video>
            </div>
          </div>
        </section>

        {/* Download & Build */}
        <section id="download" className="section">
          <div className="container">
            <div className="section-header">
              <span className="section-kicker">Download</span>
              <h2>Install DevDock {release.tag} on macOS</h2>
              <p>
                Published {release.publishedAt}. Grab the styled Retina DMG, portable ZIP archive, or
                build directly from source with Swift 6.
              </p>
            </div>

            <div className="grid-2">
              <article className="card">
                <h3>Prebuilt macOS Release ({release.tag})</h3>
                <p style={{ marginBottom: "1rem" }}>
                  Includes native Apple Silicon &amp; Universal binary with on-device Apple
                  Intelligence support on macOS 26+ and heuristic fallback on macOS 14+.
                </p>
                <div style={{ display: "flex", flexWrap: "wrap", gap: "0.65rem" }}>
                  <a href={release.dmgUrl} className="btn btn-primary btn-sm">
                    <Download size={15} aria-hidden="true" />
                    <span>DevDock-{release.version}.dmg</span>
                  </a>
                  <a href={release.zipUrl} className="btn btn-secondary btn-sm">
                    <span>DevDock-{release.version}-macOS.zip</span>
                  </a>
                  <a href={release.checksumsUrl} className="btn btn-secondary btn-sm">
                    <span>SHA256SUMS.txt</span>
                  </a>
                  <Link href="/download" className="btn btn-secondary btn-sm">
                    <span>Install Guide</span>
                  </Link>
                </div>
              </article>

              <article className="card">
                <div style={{ display: "flex", alignItems: "center", gap: "0.5rem", marginBottom: "0.45rem" }}>
                  <Terminal size={18} aria-hidden="true" style={{ color: "var(--accent)" }} />
                  <h3 style={{ margin: 0 }}>Build from Source</h3>
                </div>
                <p>Requires macOS 14+ and Swift 6 / Xcode 16+.</p>
                <pre className="code-box">
                  <code>{`git clone https://github.com/sahsisunny/devdock.git\ncd devdock\nswift build && swift test\n./scripts/build-app.sh release ${release.version} 1`}</code>
                </pre>
              </article>
            </div>
          </div>
        </section>

        {/* FAQ */}
        <section id="faq" className="section">
          <div className="container">
            <div className="section-header">
              <span className="section-kicker">FAQ</span>
              <h2>Frequently asked questions</h2>
            </div>

            <div className="faq-list">
              {FAQS.map((item) => (
                <details key={item.q} className="faq-item">
                  <summary>{item.q}</summary>
                  <p>{item.a}</p>
                </details>
              ))}
            </div>
          </div>
        </section>
      </main>

      <SiteFooter />
    </>
  );
}
