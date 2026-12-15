import Link from "next/link";
import { Download } from "lucide-react";
import { REPO_LINKS } from "@/lib/release";

export function SiteHeader({ dmgUrl }: { dmgUrl: string }) {
  return (
    <header className="site-header">
      <div className="container header-inner">
        <Link href="/" className="brand" aria-label="DevDock Home">
          <img src="/icon.png" alt="" width={28} height={28} />
          <span>DevDock</span>
        </Link>

        <nav aria-label="Primary">
          <ul className="nav-links">
            <li><Link href="/#features">Features</Link></li>
            <li><Link href="/#how-it-works">How It Works</Link></li>
            <li><Link href="/#demo">Demo</Link></li>
            <li><Link href="/download">Download</Link></li>
            <li><Link href="/privacy">Privacy</Link></li>
            <li><Link href="/terms">Terms</Link></li>
          </ul>
        </nav>

        <div className="header-actions">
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
            <span>Download</span>
          </Link>
        </div>
      </div>
    </header>
  );
}

export function SiteFooter() {
  return (
    <footer className="site-footer">
      <div className="container footer-grid">
        <div>
          <div className="brand" style={{ marginBottom: "0.4rem" }}>
            <img src="/icon.png" alt="" width={24} height={24} />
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
            ).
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
