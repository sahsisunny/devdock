"use client";

import { useEffect, useState } from "react";
import Link from "next/link";
import { usePathname } from "next/navigation";
import { Download, Menu, ShieldCheck, X } from "lucide-react";
import { REPO_LINKS } from "@/lib/release";

const NAV_LINKS = [
  { href: "/#workbench", label: "Preview" },
  { href: "/#features", label: "Features" },
  { href: "/#compare", label: "Platforms" },
  { href: "/#demo", label: "Demo" },
  { href: "/download", label: "Download" },
] as const;

export function SiteHeader({
  dmgUrl,
  versionTag = "v1.1.4",
}: {
  dmgUrl: string;
  versionTag?: string;
}) {
  const pathname = usePathname();
  const [mobileOpen, setMobileOpen] = useState(false);

  useEffect(() => {
    if (!mobileOpen) return;
    const onKeyDown = (event: KeyboardEvent) => {
      if (event.key === "Escape") setMobileOpen(false);
    };
    window.addEventListener("keydown", onKeyDown);
    return () => window.removeEventListener("keydown", onKeyDown);
  }, [mobileOpen]);

  return (
    <header className="site-header">
      <div className="container header-inner">
        <Link
          href="/"
          className="brand"
          aria-label="DevDock Home"
          onClick={() => setMobileOpen(false)}
        >
          <img src="/favicon-32x32.png" alt="" width={30} height={30} />
          <span>DevDock</span>
          <span className="version-pill">{versionTag}</span>
        </Link>

        <nav aria-label="Primary">
          <ul className="nav-links">
            {NAV_LINKS.map((link) => {
              const active = link.href === "/download" && pathname === "/download";
              return (
                <li key={link.href}>
                  <Link href={link.href} aria-current={active ? "page" : undefined}>
                    {link.label}
                  </Link>
                </li>
              );
            })}
          </ul>
        </nav>

        <div className="header-actions">
          <span className="local-badge">
            <ShieldCheck size={14} aria-hidden="true" />
            100% Local
          </span>
          <a
            href={REPO_LINKS.github}
            target="_blank"
            rel="noopener noreferrer"
            className="btn btn-secondary btn-sm"
          >
            GitHub
          </a>
          <Link href="/download" className="btn btn-primary btn-sm">
            <Download size={15} aria-hidden="true" />
            <span>Get DevDock</span>
          </Link>
        </div>

        <button
          type="button"
          className="mobile-menu-btn"
          aria-expanded={mobileOpen}
          aria-controls="mobile-navigation"
          aria-label={mobileOpen ? "Close navigation menu" : "Open navigation menu"}
          onClick={() => setMobileOpen((prev) => !prev)}
        >
          {mobileOpen ? <X size={19} aria-hidden="true" /> : <Menu size={19} aria-hidden="true" />}
        </button>
      </div>

      {mobileOpen && (
        <nav id="mobile-navigation" aria-label="Mobile" className="mobile-drawer">
          {NAV_LINKS.map((link) => (
            <Link key={link.href} href={link.href} onClick={() => setMobileOpen(false)}>
              {link.label}
            </Link>
          ))}
          <Link href="/privacy" onClick={() => setMobileOpen(false)}>
            Privacy Policy
          </Link>
          <Link href="/terms" onClick={() => setMobileOpen(false)}>
            Terms &amp; Licenses
          </Link>
          <Link
            href="/download"
            onClick={() => setMobileOpen(false)}
            className="btn btn-primary btn-sm"
            style={{ marginTop: "0.4rem" }}
          >
            <Download size={15} aria-hidden="true" />
            <span>Download {versionTag}</span>
          </Link>
        </nav>
      )}
    </header>
  );
}

export function SiteFooter() {
  return (
    <footer className="site-footer">
      <div className="container footer-grid">
        <div>
          <div className="brand" style={{ marginBottom: "0.45rem" }}>
            <img src="/favicon-32x32.png" alt="" width={24} height={24} />
            <span>DevDock</span>
          </div>
          <p style={{ margin: 0, fontSize: "0.88rem", color: "var(--text-muted)" }}>
            Developer Workspace &amp; Project Command Center for macOS, Windows &amp; Linux.
            <br />
            Built by{" "}
            <a
              href={REPO_LINKS.developerSite}
              target="_blank"
              rel="noopener noreferrer"
              style={{ textDecoration: "underline", fontWeight: 600 }}
            >
              Sunny Sahsi
            </a>{" "}
            (
            <a
              href={REPO_LINKS.developerGithub}
              target="_blank"
              rel="noopener noreferrer"
              style={{ textDecoration: "underline" }}
            >
              @sahsisunny
            </a>
            ). · © 2026 MIT License.
          </p>
        </div>

        <nav aria-label="Footer">
          <div className="footer-links">
            <Link href="/download">Download</Link>
            <Link href="/privacy">Privacy Policy</Link>
            <Link href="/terms">Terms &amp; Licenses</Link>
            <a href={REPO_LINKS.github} target="_blank" rel="noopener noreferrer">
              Source on GitHub
            </a>
            <a href={REPO_LINKS.releases} target="_blank" rel="noopener noreferrer">
              Releases
            </a>
            <a href={REPO_LINKS.issues} target="_blank" rel="noopener noreferrer">
              Report Issue
            </a>
            <a href={REPO_LINKS.developerSite} target="_blank" rel="noopener noreferrer">
              sunnysahsi.com
            </a>
          </div>
        </nav>
      </div>
    </footer>
  );
}
