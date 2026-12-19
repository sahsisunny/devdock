import Link from "next/link";
import {
  ArrowRight,
  Check,
  CheckCircle2,
  Cpu,
  Download,
  FileText,
  FolderKanban,
  GitBranch,
  HardDrive,
  Laptop,
  Layers,
  LayoutGrid,
  Lock,
  ShieldCheck,
  Sparkles,
} from "lucide-react";
import { FaqAccordion } from "@/components/FaqAccordion";
import { InteractiveWorkbench } from "@/components/InteractiveWorkbench";
import { SiteFooter, SiteHeader } from "@/components/SiteChrome";
import { SmartDownloadCTA } from "@/components/SmartDownloadCTA";
import { getLatestRelease, REPO_LINKS, SITE_URL } from "@/lib/release";

export const dynamic = "force-dynamic";

const TRUST_STRIP = [
  { label: "100% Local-First", icon: HardDrive },
  { label: "Zero Telemetry", icon: Lock },
  { label: "On-Device AI (macOS)", icon: Cpu },
  { label: "macOS · Windows · Linux", icon: Laptop },
];

const HERO_HIGHLIGHTS = [
  { label: "Command Center", value: "5 Focused Tabs", note: "Overview · Notes · Deployments · Links · Settings" },
  { label: "Project Notes", value: "Interactive Checklists", note: "Templates, tags, colors & pinning" },
  { label: "Deployments", value: "GitHub Actions + Stores", note: "Smart Play Store, App Store & URL hints" },
  { label: "Quick Launchers", value: "Menu Bar & System Tray", note: "macOS Menu Bar Widget + OS System Tray" },
] as const;

const PILLARS = [
  {
    icon: Layers,
    title: "Profiles & .code-workspace",
    points: [
      "Separate Personal, Office, Freelance & Learning contexts",
      "Import .code-workspace manifests with folder counts",
      "Optional unified projects root organization",
    ],
    href: "#workbench",
    linkLabel: "Preview profiles",
  },
  {
    icon: FileText,
    title: "Interactive Notes Tab",
    points: [
      "Multiple color-coded notes per project",
      "Clickable `- [ ]` checklists, tags & templates",
      "Pin notes straight to Menu Bar & Tray widgets",
    ],
    href: "#workbench",
    linkLabel: "Try interactive notes",
  },
  {
    icon: GitBranch,
    title: "Actions & Smart Deployments",
    points: [
      "Live GitHub Actions workflow runs per repository",
      "Auto-suggests Deployed URLs, Play Store & App Store",
      "Multi-account GitHub CLI & PAT identity routing",
    ],
    href: "#workbench",
    linkLabel: "Explore deployments",
  },
  {
    icon: LayoutGrid,
    title: "Menu Bar & Tray Widgets",
    points: [
      "macOS Menu Bar Status Widget with deduplicated sections",
      "Windows & Linux OS System Tray quick launcher",
      "One-click IDE icon, GitHub repo & Web landing page actions",
    ],
    href: "#download",
    linkLabel: "Download v1.1.3",
  },
];

const PLATFORM_COMPARISON = [
  {
    feature: "Local Profiles & .code-workspace",
    macos: "Native SQLite + SwiftUI",
    electron: "Local JSON + Electron",
    manual: "Scattered folders",
  },
  {
    feature: "Project Command Center",
    macos: "5 tabs + Usage & Activity",
    electron: "5 tabs + Usage & Activity",
    manual: "None",
  },
  {
    feature: "Interactive Multi-Note Checklists",
    macos: "Included (pin & color tags)",
    electron: "Included (pin & color tags)",
    manual: "Separate markdown files",
  },
  {
    feature: "GitHub Actions & Smart Deployments",
    macos: "Live runs + Store/URL detection",
    electron: "Live runs + Store/URL detection",
    manual: "Manual browser tabs",
  },
  {
    feature: "Quick Launcher & Status Widget",
    macos: "Menu Bar Status Widget",
    electron: "OS System Tray Launcher",
    manual: "Dock / Taskbar clutter",
  },
  {
    feature: "On-Device AI Suggestions & Briefs",
    macos: "Apple Foundation Models + Heuristics",
    electron: "Smart local heuristics",
    manual: "Manual entry",
  },
  {
    feature: "Standalone .app Shortcuts",
    macos: "One-click desktop launcher apps",
    electron: "OS System Tray Launcher",
    manual: "Manual scripts",
  },
  {
    feature: "Telemetry & Cloud Lock-In",
    macos: "Zero telemetry · $0",
    electron: "Zero telemetry · $0",
    manual: "Varies",
  },
] as const;

const FEATURES = [
  {
    icon: FolderKanban,
    title: "Streamlined 5-Tab Command Center",
    description:
      "Clean Overview, Notes, Deployments, Links & Resources, and Settings tabs—with Group by Category, Default/Compact/List card layouts, and dedicated IDE, GitHub, and Web quick actions.",
  },
  {
    icon: Sparkles,
    title: "On-Device Apple Intelligence (macOS)",
    description:
      "On macOS, DevDock uses Apple Foundation Models with local heuristic fallback to suggest titles, descriptions, categories, and project briefs—zero cloud AI.",
  },
  {
    icon: Laptop,
    title: "Smart Cross-Platform IDE Launcher",
    description:
      "Auto-detects Antigravity IDE, Cursor, VS Code, Zed, WebStorm, IntelliJ IDEA, Android Studio, Xcode (macOS), and custom editors. On macOS, create standalone .app shortcuts for any project.",
  },
  {
    icon: HardDrive,
    title: "Unified Organization & Portable Backups",
    description:
      "Keep profile folders tidy under one root directory, customize Categories & Lifecycle Statuses with preset packs, and export or restore full local backups anytime.",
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
    q: "How do the macOS Menu Bar Status Widget and System Tray launchers work?",
    a: "On macOS, DevDock places an interactive Status Widget in your top-right Menu Bar with deduplicated Selected Projects, Most Opened, Favorites, Recently Opened, Pinned Notes, and three direct icon actions per project: your actual IDE icon, GitHub repository icon, and Web landing page icon. On Windows and Linux, DevDock creates a matching System Tray launcher.",
  },
  {
    q: "What is the difference between the macOS and Windows / Linux editions?",
    a: "macOS runs our native Swift 6 & SwiftUI app (with Menu Bar Status Widget and Apple Foundation Models on-device AI). Windows and Linux run our Electron desktop app with matching Profiles, Categories, Statuses, 5-tab Command Center, Interactive Notes, GitHub Actions, System Tray Quick Launcher, and IDE launching—without Apple-only AI features.",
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
        "@type": "WebSite",
        name: "DevDock",
        url: SITE_URL,
        description:
          "Developer Workspace & Project Command Center for macOS, Windows, and Linux.",
      },
      {
        "@type": "SoftwareApplication",
        name: "DevDock",
        applicationCategory: "DeveloperApplication",
        operatingSystem: "macOS 14.0+, Windows 10+, Linux",
        softwareVersion: release.version,
        url: SITE_URL,
        downloadUrl: release.dmgUrl,
        image: `${SITE_URL}/og-image.png`,
        screenshot: `${SITE_URL}/screenshots/devdock-overview.png`,
        description:
          "Local-first Developer Workspace & Project Command Center for macOS (Swift 6 & SwiftUI), Windows, and Linux.",
        featureList: [
          "Profiles & .code-workspace manifest support",
          "5-tab Project Command Center with Group by Category and layout modes",
          "Interactive multi-note workspace with clickable checklists and pinning",
          "Live GitHub Actions workflow runs and smart deployment store suggestions",
          "Menu Bar Status Widget (macOS) & System Tray quick launcher (Windows/Linux)",
          "Multi-account GitHub switching via PAT or gh CLI",
          "Smart cross-platform IDE launcher and macOS standalone .app shortcuts",
          "On-device Apple Intelligence suggestions and briefs (macOS)",
        ],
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

      <SiteHeader dmgUrl={release.dmgUrl} versionTag={release.tag} />

      <main id="main-content" tabIndex={-1}>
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
                <Sparkles size={13} aria-hidden="true" />
                Release {release.tag} · All Platforms
              </a>
              <span className="pill">
                <Cpu size={13} aria-hidden="true" />
                macOS Swift 6 · Windows · Linux
              </span>
              <span className="pill">
                <ShieldCheck size={13} aria-hidden="true" />
                100% Local-First · Zero Telemetry
              </span>
            </div>

            <h1>Organize every repo. Launch cleanly, anywhere.</h1>
            <p className="hero-sub">
              Group local projects, <code>.code-workspace</code> manifests, interactive notes,
              GitHub Actions, and preferred IDEs into clean Profiles — native Swift 6 on macOS with
              a Menu Bar Status Widget, and matching Electron builds on Windows &amp; Linux.
            </p>

            <SmartDownloadCTA release={release} />

            <ul className="trust-strip">
              {TRUST_STRIP.map((item) => {
                const Icon = item.icon;
                return (
                  <li key={item.label}>
                    <Icon size={14} style={{ color: "var(--accent)" }} aria-hidden="true" />
                    <span>{item.label}</span>
                  </li>
                );
              })}
            </ul>

            <div className="hero-highlights">
              {HERO_HIGHLIGHTS.map((item) => (
                <div key={item.label} className="highlight-card">
                  <div className="highlight-kicker">{item.label}</div>
                  <div className="highlight-value">{item.value}</div>
                  <div className="highlight-note">{item.note}</div>
                </div>
              ))}
            </div>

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

        {/* Interactive Preview */}
        <section id="workbench" className="section">
          <div className="container">
            <div className="section-head-row">
              <div className="section-header">
                <span className="section-kicker">Interactive Preview</span>
                <h2>Explore the {release.tag} Command Center</h2>
                <p>
                  Switch profiles, inspect live Git &amp; Actions state, toggle interactive checklist
                  notes, or preview Menu Bar &amp; System Tray widgets.
                </p>
              </div>
            </div>

            <InteractiveWorkbench />
          </div>
        </section>

        {/* 4 Core Pillars */}
        <section id="features" className="section section-banded">
          <div className="container">
            <div className="section-head-row">
              <div className="section-header">
                <span className="section-kicker">Capabilities</span>
                <h2>Built for clarity, speed, and zero clutter</h2>
                <p>
                  Everything stays local on your machine with shared data semantics across macOS,
                  Windows, and Linux.
                </p>
              </div>
              <Link
                href="/download"
                style={{
                  display: "inline-flex",
                  alignItems: "center",
                  gap: "0.4rem",
                  fontSize: "0.88rem",
                  fontWeight: 600,
                  color: "var(--accent)",
                }}
              >
                Get DevDock {release.tag}
                <ArrowRight size={15} aria-hidden="true" />
              </Link>
            </div>

            <div className="grid-4" style={{ marginBottom: "1.4rem" }}>
              {PILLARS.map((pillar) => {
                const Icon = pillar.icon;
                return (
                  <article key={pillar.title} className="pillar-card">
                    <div>
                      <div className="card-icon">
                        <Icon size={18} aria-hidden="true" />
                      </div>
                      <h3>{pillar.title}</h3>
                      <ul className="pillar-list">
                        {pillar.points.map((pt) => (
                          <li key={pt}>
                            <Check
                              size={14}
                              style={{ color: "var(--emerald)", flexShrink: 0, marginTop: "0.18rem" }}
                              aria-hidden="true"
                            />
                            <span>{pt}</span>
                          </li>
                        ))}
                      </ul>
                    </div>
                    <a href={pillar.href} className="pillar-footer">
                      <span>{pillar.href === "#download" ? `Download ${release.tag}` : pillar.linkLabel}</span>
                      <ArrowRight size={13} aria-hidden="true" />
                    </a>
                  </article>
                );
              })}
            </div>

            <div className="grid-2">
              {FEATURES.map((feature) => {
                const Icon = feature.icon;
                return (
                  <article key={feature.title} className="card">
                    <div style={{ display: "flex", alignItems: "flex-start", gap: "1rem" }}>
                      <div className="card-icon" style={{ marginBottom: 0, flexShrink: 0 }}>
                        <Icon size={18} aria-hidden="true" />
                      </div>
                      <div>
                        <h3>{feature.title}</h3>
                        <p>{feature.description}</p>
                      </div>
                    </div>
                  </article>
                );
              })}
            </div>
          </div>
        </section>

        {/* Cross-Platform Comparison Matrix */}
        <section id="compare" className="section">
          <div className="container">
            <div className="section-head-row">
              <div className="section-header">
                <span className="section-kicker">Cross-Platform Parity</span>
                <h2>Aligned across every OS distribution</h2>
                <p>
                  Native Swift 6 on macOS and Electron on Windows &amp; Linux ship together in every{" "}
                  {release.tag} release.
                </p>
              </div>
            </div>

            <div tabIndex={0} role="region" aria-label="Platform feature comparison" className="table-wrap">
              <table className="compare-table">
                <caption className="visually-hidden">
                  Feature comparison across DevDock macOS (Swift 6), DevDock Windows &amp; Linux
                  (Electron), and manual folder workflows
                </caption>
                <thead>
                  <tr>
                    <th scope="col">Capability</th>
                    <th scope="col" className="col-featured">
                      DevDock macOS (Swift 6)
                    </th>
                    <th scope="col">DevDock Windows &amp; Linux</th>
                    <th scope="col">Manual Folders / Bookmarks</th>
                  </tr>
                </thead>
                <tbody>
                  {PLATFORM_COMPARISON.map((row) => (
                    <tr key={row.feature}>
                      <th scope="row" style={{ fontWeight: 600 }}>
                        {row.feature}
                      </th>
                      <td className="col-featured">
                        <span style={{ display: "inline-flex", alignItems: "center", gap: "0.4rem" }}>
                          <CheckCircle2 size={15} aria-hidden="true" />
                          <span>{row.macos}</span>
                        </span>
                      </td>
                      <td style={{ color: "var(--text)" }}>{row.electron}</td>
                      <td style={{ color: "var(--text-muted)" }}>{row.manual}</td>
                    </tr>
                  ))}
                </tbody>
              </table>
            </div>
          </div>
        </section>

        {/* Demo Video */}
        <section id="demo" className="section section-banded">
          <div className="container">
            <div className="section-head-row">
              <div className="section-header">
                <span className="section-kicker">Walkthrough</span>
                <h2>See DevDock in action</h2>
                <p>
                  Watch the walkthrough covering Profiles, Project Command Center, IDE launching,
                  and local workspace organization.
                </p>
              </div>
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
            <div className="section-head-row">
              <div className="section-header">
                <span className="section-kicker">Download</span>
                <h2>Install DevDock {release.tag}</h2>
                <p>
                  Published {release.publishedAt}. Built natively for macOS and packaged for every
                  major Windows and Linux distribution.
                </p>
              </div>
            </div>

            <div
              className="card"
              style={{ marginBottom: "1.4rem", padding: "1.2rem 1.35rem" }}
            >
              <div
                style={{
                  display: "flex",
                  justifyContent: "space-between",
                  alignItems: "center",
                  flexWrap: "wrap",
                  gap: "0.5rem",
                  marginBottom: "0.75rem",
                }}
              >
                <strong style={{ fontSize: "0.95rem" }}>What&apos;s New in {release.tag}</strong>
                <a
                  href={release.releaseUrl}
                  target="_blank"
                  rel="noopener noreferrer"
                  style={{ fontSize: "0.82rem", fontWeight: 600, color: "var(--accent)" }}
                >
                  Full changelog →
                </a>
              </div>
              <ul className="pillar-list" style={{ margin: 0 }}>
                {release.releaseChanges.slice(0, 5).map((item) => (
                  <li key={item}>
                    <Check
                      size={14}
                      style={{ color: "var(--emerald)", flexShrink: 0, marginTop: "0.18rem" }}
                      aria-hidden="true"
                    />
                    <span>{item}</span>
                  </li>
                ))}
              </ul>
            </div>

            <div className="grid-3">
              <article className="card">
                <h3>macOS (Native Swift 6)</h3>
                <p style={{ marginBottom: "1rem" }}>
                  Apple Silicon native binary with SwiftUI, Keychain, Menu Bar Status Widget, and
                  on-device Apple Intelligence.
                </p>
                <div style={{ display: "flex", flexWrap: "wrap", gap: "0.6rem" }}>
                  <a href={release.dmgUrl} className="btn btn-primary btn-sm">
                    <Download size={14} aria-hidden="true" />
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
                  NSIS setup installer, MSI package, portable executable, and ZIP archive with
                  System Tray Quick Launcher for Windows 10 &amp; 11.
                </p>
                <div style={{ display: "flex", flexWrap: "wrap", gap: "0.6rem" }}>
                  <a href={release.winSetupUrl} className="btn btn-primary btn-sm">
                    <Download size={14} aria-hidden="true" />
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
                  tar.gz archives with System Tray Quick Launcher.
                </p>
                <div style={{ display: "flex", flexWrap: "wrap", gap: "0.6rem" }}>
                  <a href={release.linuxAppImageUrl} className="btn btn-primary btn-sm">
                    <Download size={14} aria-hidden="true" />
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
        <section id="faq" className="section section-banded">
          <div className="container" style={{ maxWidth: "820px" }}>
            <div className="section-head-row">
              <div className="section-header">
                <span className="section-kicker">FAQ</span>
                <h2>Frequently asked questions</h2>
              </div>
            </div>

            <FaqAccordion items={FAQS} />
          </div>
        </section>
      </main>

      <SiteFooter />
    </>
  );
}
