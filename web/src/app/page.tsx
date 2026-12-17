import Link from "next/link";
import {
  Cpu,
  Download,
  FileText,
  FolderKanban,
  GitBranch,
  HardDrive,
  Laptop,
  Layers,
  LayoutGrid,
  ShieldCheck,
  Sparkles,
  Terminal,
} from "lucide-react";
import { SiteFooter, SiteHeader } from "@/components/SiteChrome";
import { SmartDownloadCTA } from "@/components/SmartDownloadCTA";
import { getLatestRelease, REPO_LINKS, SITE_URL } from "@/lib/release";

export const dynamic = "force-dynamic";

const FEATURES = [
  {
    icon: Layers,
    title: "Profiles & .code-workspace Support",
    description:
      "Group projects into Personal, Office, Freelance, or Learning profiles. Import Antigravity, Cursor, or VS Code .code-workspace files with custom icons and categories.",
  },
  {
    icon: FolderKanban,
    title: "Streamlined Project Command Center",
    description:
      "Clean 5-tab workspace for Overview, Notes, Deployments, Links & Resources, and Settings—complete with open-count tracking and quick Folder/Terminal actions.",
  },
  {
    icon: FileText,
    title: "Interactive Multi-Note Workspace",
    description:
      "Create multiple color-coded notes per project with templates, tag filters, pinning, clipboard copy, and interactive checklists that sync with quick-launcher widgets.",
  },
  {
    icon: GitBranch,
    title: "GitHub Actions & Smart Deployments",
    description:
      "View live GitHub Actions workflow runs alongside smart project-aware suggestions for Deployed URLs, Google Play Store, App Store, TestFlight, Netlify, Vercel, and Releases.",
  },
  {
    icon: LayoutGrid,
    title: "Desktop Widget & Quick Launcher",
    description:
      "Add native macOS WidgetKit widgets to your Desktop or launch projects and copy pinned notes from the macOS Menu Bar and Windows/Linux System Tray.",
  },
  {
    icon: Sparkles,
    title: "On-Device Apple Intelligence (macOS)",
    description:
      "On macOS, DevDock uses Apple Foundation Models with local heuristic fallback to suggest titles, descriptions, categories, and briefs—zero cloud AI.",
  },
  {
    icon: Laptop,
    title: "Smart Cross-Platform IDE Launcher",
    description:
      "Auto-detects Antigravity IDE, Cursor, VS Code, Zed, WebStorm, IntelliJ IDEA, Android Studio, Xcode (macOS), and custom editors across macOS, Windows, and Linux.",
  },
  {
    icon: HardDrive,
    title: "Local Folder Organization & Backups",
    description:
      "Organize profile folders under one unified projects root, customize Categories & Statuses, and create or restore portable local backups anytime.",
  },
];

const HOW_IT_WORKS = [
  {
    step: "01",
    title: "Local-First Workspace Indexing",
    detail:
      "DevDock stores your profiles, project metadata, and .code-workspace mappings locally in DevDock Application Data without ever modifying or deleting your source files.",
  },
  {
    step: "02",
    title: "Smart IDE Launching",
    detail:
      "Detects installed editors on macOS, Windows, and Linux automatically and opens any project directory in your preferred IDE with one click.",
  },
  {
    step: "03",
    title: "GitHub Actions & Smart Deployments",
    detail:
      "Maps personal and work GitHub accounts per Profile or project, fetches live GitHub Actions workflow runs, and suggests live deployment and store links.",
  },
  {
    step: "04",
    title: "Native macOS + Cross-Platform Desktop",
    detail:
      "macOS runs the native Swift 6 & SwiftUI app with WidgetKit Desktop Widgets and Apple Intelligence, while Windows and Linux run the matching Electron desktop app with System Tray Quick Launcher.",
  },
];

const FAQS = [
  {
    q: "Does DevDock upload my code or send telemetry?",
    a: "No. DevDock has zero telemetry, zero analytics, and zero third-party tracking SDKs. All workspace metadata is stored locally on your machine.",
  },
  {
    q: "Will deleting a project in DevDock delete my files on disk?",
    a: "Never. Removing a project or profile from DevDock only removes its index entry from the local store. Your source code and folders remain untouched.",
  },
  {
    q: "What is the difference between the macOS and Windows / Linux editions?",
    a: "macOS runs our native Swift 6 & SwiftUI app (with WidgetKit Desktop Widgets, Menu Bar Status Widget, and Apple Foundation Models on-device AI). Windows and Linux run our Electron desktop app with matching Profiles, Categories, Statuses, 5-tab Command Center, Interactive Notes, GitHub Actions, System Tray Quick Launcher, and IDE launching—without Apple-only AI features.",
  },
  {
    q: "Which operating systems and IDEs are supported?",
    a: "DevDock supports macOS 14+ (Apple Silicon & Universal), Windows 10/11 (x64 & arm64), and Linux (AppImage, .deb, .rpm, .pacman, .tar.gz). It auto-detects Antigravity IDE, Cursor, VS Code, Zed, WebStorm, IntelliJ IDEA, Android Studio, Xcode (macOS), and custom editors.",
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
        operatingSystem: "macOS 14.0+, Windows 10+, Linux",
        softwareVersion: release.version,
        url: SITE_URL,
        downloadUrl: release.dmgUrl,
        screenshot: `${SITE_URL}/screenshots/devdock-overview.png`,
        description:
          "Local-first Developer Workspace & Project Command Center for macOS (Swift 6 & SwiftUI), Windows, and Linux.",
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
              <a
                href={release.releaseUrl}
                target="_blank"
                rel="noopener noreferrer"
                className="pill pill-accent"
              >
                <Sparkles size={14} aria-hidden="true" />
                Release {release.tag}
              </a>
              <span className="pill">
                <Cpu size={14} aria-hidden="true" />
                macOS (Swift) · Windows · Linux
              </span>
              <span className="pill">
                <ShieldCheck size={14} aria-hidden="true" />
                100% Local-First · Zero Telemetry
              </span>
            </div>

            <h1>Your Developer Workspace Command Center</h1>
            <p className="hero-sub">
              Organize local projects, <code>.code-workspace</code> files, multi-account GitHub
              repositories, and preferred IDEs into clean Profiles — built natively in Swift for
              macOS, and available across Windows and Linux.
            </p>

            <SmartDownloadCTA release={release} />

            <div className="screenshot-frame">
              <img
                src="/screenshots/devdock-overview.png"
                alt="DevDock workspace showing sidebar profiles, project cards, and command center"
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
                Native AppKit &amp; SwiftUI on macOS with on-device Apple Intelligence, and a
                matching Electron desktop experience on Windows and Linux.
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
                Watch the walkthrough covering Profiles, Project Command Center, IDE launching, and
                local workspace organization.
              </p>
            </div>

            <div className="screenshot-frame">
              <video
                controls
                preload="metadata"
                poster="/screenshots/devdock-overview.png"
                aria-label="DevDock app walkthrough video"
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
              <h2>Install DevDock {release.tag}</h2>
              <p>
                Published {release.publishedAt}. Available natively for macOS and packaged for
                Windows and Linux distributions.
              </p>
            </div>

            <div className="grid-3">
              <article className="card">
                <h3>macOS (Native Swift)</h3>
                <p style={{ marginBottom: "1rem" }}>
                  Apple Silicon &amp; Universal binary with SwiftUI, Keychain, and on-device Apple
                  Intelligence.
                </p>
                <div style={{ display: "flex", flexWrap: "wrap", gap: "0.65rem" }}>
                  <a href={release.dmgUrl} className="btn btn-primary btn-sm">
                    <Download size={15} aria-hidden="true" />
                    <span>DMG ({release.dmgSizeLabel})</span>
                  </a>
                  <a href={release.zipUrl} className="btn btn-secondary btn-sm">
                    <span>Portable ZIP</span>
                  </a>
                </div>
              </article>

              <article className="card">
                <h3>Windows (x64 &amp; arm64)</h3>
                <p style={{ marginBottom: "1rem" }}>
                  NSIS setup installer, MSI package, portable executable, and ZIP archive for Windows
                  10 and 11.
                </p>
                <div style={{ display: "flex", flexWrap: "wrap", gap: "0.65rem" }}>
                  <a href={release.winSetupUrl} className="btn btn-primary btn-sm">
                    <Download size={15} aria-hidden="true" />
                    <span>Setup x64 (.exe)</span>
                  </a>
                  <a href={release.winSetupArm64Url} className="btn btn-secondary btn-sm">
                    <span>Setup ARM64</span>
                  </a>
                  <a href={release.winPortableUrl} className="btn btn-secondary btn-sm">
                    <span>Portable x64</span>
                  </a>
                  <a href={release.winPortableArm64Url} className="btn btn-secondary btn-sm">
                    <span>Portable ARM64</span>
                  </a>
                  <a href={release.winMsiUrl} className="btn btn-secondary btn-sm">
                    <span>.msi</span>
                  </a>
                  <a href={release.winZipUrl} className="btn btn-secondary btn-sm">
                    <span>.zip (x64)</span>
                  </a>
                  <a href={release.winZipArm64Url} className="btn btn-secondary btn-sm">
                    <span>.zip (ARM64)</span>
                  </a>
                </div>
              </article>

              <article className="card">
                <h3>Linux Distributions</h3>
                <p style={{ marginBottom: "1rem" }}>
                  AppImage, Ubuntu/Debian (.deb), Fedora/RHEL (.rpm), Arch/Manjaro (.pacman), and
                  tar.gz archives.
                </p>
                <div style={{ display: "flex", flexWrap: "wrap", gap: "0.65rem" }}>
                  <a href={release.linuxAppImageUrl} className="btn btn-primary btn-sm">
                    <Download size={15} aria-hidden="true" />
                    <span>AppImage (x86_64)</span>
                  </a>
                  <a href={release.linuxAppImageArm64Url} className="btn btn-secondary btn-sm">
                    <span>AppImage (ARM64)</span>
                  </a>
                  <a href={release.linuxDebUrl} className="btn btn-secondary btn-sm">
                    <span>.deb (amd64)</span>
                  </a>
                  <a href={release.linuxDebArm64Url} className="btn btn-secondary btn-sm">
                    <span>.deb (ARM64)</span>
                  </a>
                  <a href={release.linuxRpmUrl} className="btn btn-secondary btn-sm">
                    <span>.rpm (x86_64)</span>
                  </a>
                  <a href={release.linuxRpmArm64Url} className="btn btn-secondary btn-sm">
                    <span>.rpm (aarch64)</span>
                  </a>
                  <a href={release.linuxPacmanUrl} className="btn btn-secondary btn-sm">
                    <span>.pacman</span>
                  </a>
                  <a href={release.linuxTarUrl} className="btn btn-secondary btn-sm">
                    <span>.tar.gz (x64)</span>
                  </a>
                  <a href={release.linuxTarArm64Url} className="btn btn-secondary btn-sm">
                    <span>.tar.gz (ARM64)</span>
                  </a>
                </div>
              </article>
            </div>

            <div
              style={{
                marginTop: "1.5rem",
                display: "flex",
                flexWrap: "wrap",
                justifyContent: "center",
                gap: "0.75rem",
              }}
            >
              <a
                href={release.releaseUrl}
                target="_blank"
                rel="noopener noreferrer"
                className="btn btn-secondary btn-sm"
              >
                <span>GitHub Release {release.tag}</span>
              </a>
              <Link href="/download#all-files" className="btn btn-secondary btn-sm">
                <span>All {release.allAssets.length} Release Files</span>
              </Link>
              <a href={release.checksumsUrl} className="btn btn-secondary btn-sm">
                <span>SHA256SUMS.txt</span>
              </a>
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
