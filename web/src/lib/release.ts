export interface ReleaseAssetItem {
  name: string;
  url: string;
  sizeLabel: string;
}

export interface ReleaseInfo {
  version: string;
  tag: string;
  publishedAt: string;
  releaseUrl: string;
  dmgUrl: string;
  dmgSizeLabel: string;
  zipUrl: string;
  zipSizeLabel: string;
  winSetupUrl: string;
  winSetupArm64Url: string;
  winSetupSizeLabel: string;
  winPortableUrl: string;
  winPortableArm64Url: string;
  winPortableSizeLabel: string;
  winMsiUrl: string;
  winZipUrl: string;
  winZipArm64Url: string;
  linuxAppImageUrl: string;
  linuxAppImageArm64Url: string;
  linuxAppImageSizeLabel: string;
  linuxDebUrl: string;
  linuxDebArm64Url: string;
  linuxDebSizeLabel: string;
  linuxRpmUrl: string;
  linuxRpmArm64Url: string;
  linuxRpmSizeLabel: string;
  linuxPacmanUrl: string;
  linuxTarUrl: string;
  linuxTarArm64Url: string;
  checksumsUrl: string;
  releaseChanges: string[];
  allAssets: ReleaseAssetItem[];
}

const FALLBACK_VERSION = "1.1.4";
const FALLBACK_TAG = `v${FALLBACK_VERSION}`;

const FALLBACK_ASSET_NAMES = [
  `DevDock-${FALLBACK_VERSION}.dmg`,
  `DevDock-${FALLBACK_VERSION}-macOS.zip`,
  `DevDock-${FALLBACK_VERSION}-win-x64-setup.exe`,
  `DevDock-${FALLBACK_VERSION}-win-arm64-setup.exe`,
  `DevDock-${FALLBACK_VERSION}-win-x64-portable.exe`,
  `DevDock-${FALLBACK_VERSION}-win-arm64-portable.exe`,
  `DevDock-${FALLBACK_VERSION}-win-x64.msi`,
  `DevDock-${FALLBACK_VERSION}-win-x64.zip`,
  `DevDock-${FALLBACK_VERSION}-win-arm64.zip`,
  `DevDock-${FALLBACK_VERSION}-linux-x86_64.AppImage`,
  `DevDock-${FALLBACK_VERSION}-linux-arm64.AppImage`,
  `DevDock-${FALLBACK_VERSION}-linux-amd64.deb`,
  `DevDock-${FALLBACK_VERSION}-linux-arm64.deb`,
  `DevDock-${FALLBACK_VERSION}-linux-x86_64.rpm`,
  `DevDock-${FALLBACK_VERSION}-linux-aarch64.rpm`,
  `DevDock-${FALLBACK_VERSION}-linux-x64.pacman`,
  `DevDock-${FALLBACK_VERSION}-linux-x64.tar.gz`,
  `DevDock-${FALLBACK_VERSION}-linux-arm64.tar.gz`,
  "SHA256SUMS.txt",
];

function fallbackAssetUrl(name: string): string {
  return `https://github.com/sahsisunny/devdock/releases/download/${FALLBACK_TAG}/${name}`;
}

const FALLBACK_CHANGES: string[] = [
  "Replaced Menu Bar Status Widget action buttons with actual IDE icon, adaptive GitHub Octocat mark (link icon for non-GitHub hosts), and Web globe icon",
  "Hardened Electron security: http/https allowlist for external links, navigation guards, sandbox: true, CSP, single-instance lock, safe Windows/Linux terminal & IDE launching, and fail-closed SHA-256 updater verification",
  "Added dedicated 1200x630 OG image, expanded SEO JSON-LD, ISR caching (5m), macOS 15+ Gatekeeper instructions, and OS-aware header download CTA",
  "Fixed SHA-256 filename lookup in generated release notes and prevented duplicate concurrent CI release runs",
  "Aligned repository under MIT License with root LICENSE, CHANGELOG.md, CONTRIBUTING.md, SECURITY.md, and updated README",
];

function extractReleaseChanges(body?: string | null): string[] {
  if (!body) return FALLBACK_CHANGES;
  const bullets: string[] = [];
  let stop = false;
  for (const rawLine of body.replace(/\r\n/g, "\n").split("\n")) {
    const trimmed = rawLine.trim();
    if (trimmed.startsWith("#")) {
      const lower = trimmed.replace(/^#+\s*/, "").toLowerCase();
      if (
        lower.startsWith("downloads") ||
        lower.startsWith("installing") ||
        lower.startsWith("why this warning") ||
        lower.startsWith("verify")
      ) {
        stop = true;
      }
      continue;
    }
    if (stop) break;
    if (trimmed.startsWith("- ") || trimmed.startsWith("* ")) {
      const cleaned = trimmed
        .slice(2)
        .replace(/\s*\([0-9a-f]{7,40}\)$/i, "")
        .replace(/\*\*([^*]+)\*\*/g, "$1")
        .replace(/`([^`]+)`/g, "$1")
        .trim();
      if (cleaned) bullets.push(cleaned);
    }
  }
  return bullets.length > 0 ? bullets : FALLBACK_CHANGES;
}

const FALLBACK_RELEASE: ReleaseInfo = {
  version: FALLBACK_VERSION,
  tag: FALLBACK_TAG,
  publishedAt: "2026-12-20",
  releaseUrl: `https://github.com/sahsisunny/devdock/releases/tag/${FALLBACK_TAG}`,
  dmgUrl: fallbackAssetUrl(`DevDock-${FALLBACK_VERSION}.dmg`),
  dmgSizeLabel: "DMG Installer",
  zipUrl: fallbackAssetUrl(`DevDock-${FALLBACK_VERSION}-macOS.zip`),
  zipSizeLabel: "Portable ZIP",
  winSetupUrl: fallbackAssetUrl(`DevDock-${FALLBACK_VERSION}-win-x64-setup.exe`),
  winSetupArm64Url: fallbackAssetUrl(`DevDock-${FALLBACK_VERSION}-win-arm64-setup.exe`),
  winSetupSizeLabel: "x64 Installer",
  winPortableUrl: fallbackAssetUrl(`DevDock-${FALLBACK_VERSION}-win-x64-portable.exe`),
  winPortableArm64Url: fallbackAssetUrl(`DevDock-${FALLBACK_VERSION}-win-arm64-portable.exe`),
  winPortableSizeLabel: "Portable .exe",
  winMsiUrl: fallbackAssetUrl(`DevDock-${FALLBACK_VERSION}-win-x64.msi`),
  winZipUrl: fallbackAssetUrl(`DevDock-${FALLBACK_VERSION}-win-x64.zip`),
  winZipArm64Url: fallbackAssetUrl(`DevDock-${FALLBACK_VERSION}-win-arm64.zip`),
  linuxAppImageUrl: fallbackAssetUrl(`DevDock-${FALLBACK_VERSION}-linux-x86_64.AppImage`),
  linuxAppImageArm64Url: fallbackAssetUrl(`DevDock-${FALLBACK_VERSION}-linux-arm64.AppImage`),
  linuxAppImageSizeLabel: "Universal",
  linuxDebUrl: fallbackAssetUrl(`DevDock-${FALLBACK_VERSION}-linux-amd64.deb`),
  linuxDebArm64Url: fallbackAssetUrl(`DevDock-${FALLBACK_VERSION}-linux-arm64.deb`),
  linuxDebSizeLabel: "Ubuntu / Debian",
  linuxRpmUrl: fallbackAssetUrl(`DevDock-${FALLBACK_VERSION}-linux-x86_64.rpm`),
  linuxRpmArm64Url: fallbackAssetUrl(`DevDock-${FALLBACK_VERSION}-linux-aarch64.rpm`),
  linuxRpmSizeLabel: "Fedora / RHEL",
  linuxPacmanUrl: fallbackAssetUrl(`DevDock-${FALLBACK_VERSION}-linux-x64.pacman`),
  linuxTarUrl: fallbackAssetUrl(`DevDock-${FALLBACK_VERSION}-linux-x64.tar.gz`),
  linuxTarArm64Url: fallbackAssetUrl(`DevDock-${FALLBACK_VERSION}-linux-arm64.tar.gz`),
  checksumsUrl: fallbackAssetUrl("SHA256SUMS.txt"),
  releaseChanges: FALLBACK_CHANGES,
  allAssets: FALLBACK_ASSET_NAMES.map((name) => ({
    name,
    url: fallbackAssetUrl(name),
    sizeLabel: "Release asset",
  })),
};

function formatMB(bytes?: number): string | null {
  if (!bytes || bytes <= 0) return null;
  return `${(bytes / (1024 * 1024)).toFixed(1)} MB`;
}

export async function getLatestRelease(): Promise<ReleaseInfo> {
  try {
    const headers: Record<string, string> = {
      Accept: "application/vnd.github+json",
      "User-Agent": `DevDock-Web/${FALLBACK_VERSION}`,
    };
    const token = process.env.GITHUB_TOKEN?.trim();
    if (token) {
      headers.Authorization = `Bearer ${token}`;
    }

    const res = await fetch("https://api.github.com/repos/sahsisunny/devdock/releases/latest", {
      headers,
      next: { revalidate: 300 },
      signal: AbortSignal.timeout(5000),
    });

    if (!res.ok) {
      return FALLBACK_RELEASE;
    }

    const data = (await res.json()) as {
      tag_name?: string;
      published_at?: string;
      html_url?: string;
      body?: string;
      assets?: Array<{ name: string; browser_download_url: string; size?: number }>;
    };

    const tag = data.tag_name ?? FALLBACK_RELEASE.tag;
    const version = tag.replace(/^v/, "");
    const assets = data.assets ?? [];
    const fallbackUrl = data.html_url ?? REPO_LINKS.releases;

    const findAsset = (pred: (name: string) => boolean) => assets.find((a) => pred(a.name));

    const dmgAsset = findAsset((n) => n.endsWith(".dmg"));
    const macZipAsset = findAsset((n) => n.endsWith("-macOS.zip") || (n.endsWith(".zip") && !n.includes("win")));
    const winSetupAsset = findAsset((n) => n.endsWith("-x64-setup.exe") || (n.endsWith("-setup.exe") && !n.includes("arm64")));
    const winSetupArm64Asset = findAsset((n) => n.endsWith("-arm64-setup.exe"));
    const winPortableAsset = findAsset((n) => n.endsWith("-x64-portable.exe") || (n.includes("portable") && n.endsWith(".exe") && !n.includes("arm64")));
    const winPortableArm64Asset = findAsset((n) => n.endsWith("-arm64-portable.exe"));
    const winMsiAsset = findAsset((n) => n.endsWith(".msi"));
    const winZipAsset = findAsset((n) => n.includes("win") && n.endsWith(".zip") && !n.includes("arm64"));
    const winZipArm64Asset = findAsset((n) => n.includes("win") && n.endsWith(".zip") && n.includes("arm64"));
    const appImageAsset = findAsset((n) => n.endsWith(".AppImage") && !n.includes("arm64") && !n.includes("aarch64"));
    const appImageArm64Asset = findAsset((n) => n.endsWith(".AppImage") && (n.includes("arm64") || n.includes("aarch64")));
    const debAsset = findAsset((n) => n.endsWith(".deb") && !n.includes("arm64") && !n.includes("aarch64"));
    const debArm64Asset = findAsset((n) => n.endsWith(".deb") && (n.includes("arm64") || n.includes("aarch64")));
    const rpmAsset = findAsset((n) => n.endsWith(".rpm") && !n.includes("aarch64") && !n.includes("arm64"));
    const rpmArm64Asset = findAsset((n) => n.endsWith(".rpm") && (n.includes("aarch64") || n.includes("arm64")));
    const pacmanAsset = findAsset((n) => n.endsWith(".pacman"));
    const tarAsset = findAsset((n) => n.endsWith(".tar.gz") && !n.includes("arm64") && !n.includes("aarch64"));
    const tarArm64Asset = findAsset((n) => n.endsWith(".tar.gz") && (n.includes("arm64") || n.includes("aarch64")));
    const sumAsset = findAsset((n) => n.includes("SHA256SUMS"));

    return {
      version,
      tag,
      publishedAt: data.published_at ? data.published_at.slice(0, 10) : FALLBACK_RELEASE.publishedAt,
      releaseUrl: fallbackUrl,
      dmgUrl: dmgAsset?.browser_download_url ?? (tag === FALLBACK_TAG ? FALLBACK_RELEASE.dmgUrl : fallbackUrl),
      dmgSizeLabel: formatMB(dmgAsset?.size) ?? FALLBACK_RELEASE.dmgSizeLabel,
      zipUrl: macZipAsset?.browser_download_url ?? (tag === FALLBACK_TAG ? FALLBACK_RELEASE.zipUrl : fallbackUrl),
      zipSizeLabel: formatMB(macZipAsset?.size) ?? FALLBACK_RELEASE.zipSizeLabel,
      winSetupUrl: winSetupAsset?.browser_download_url ?? (tag === FALLBACK_TAG ? FALLBACK_RELEASE.winSetupUrl : fallbackUrl),
      winSetupArm64Url: winSetupArm64Asset?.browser_download_url ?? (tag === FALLBACK_TAG ? FALLBACK_RELEASE.winSetupArm64Url : fallbackUrl),
      winSetupSizeLabel: formatMB(winSetupAsset?.size) ?? FALLBACK_RELEASE.winSetupSizeLabel,
      winPortableUrl: winPortableAsset?.browser_download_url ?? (tag === FALLBACK_TAG ? FALLBACK_RELEASE.winPortableUrl : fallbackUrl),
      winPortableArm64Url: winPortableArm64Asset?.browser_download_url ?? (tag === FALLBACK_TAG ? FALLBACK_RELEASE.winPortableArm64Url : fallbackUrl),
      winPortableSizeLabel: formatMB(winPortableAsset?.size) ?? FALLBACK_RELEASE.winPortableSizeLabel,
      winMsiUrl: winMsiAsset?.browser_download_url ?? (tag === FALLBACK_TAG ? FALLBACK_RELEASE.winMsiUrl : fallbackUrl),
      winZipUrl: winZipAsset?.browser_download_url ?? (tag === FALLBACK_TAG ? FALLBACK_RELEASE.winZipUrl : fallbackUrl),
      winZipArm64Url: winZipArm64Asset?.browser_download_url ?? (tag === FALLBACK_TAG ? FALLBACK_RELEASE.winZipArm64Url : fallbackUrl),
      linuxAppImageUrl: appImageAsset?.browser_download_url ?? (tag === FALLBACK_TAG ? FALLBACK_RELEASE.linuxAppImageUrl : fallbackUrl),
      linuxAppImageArm64Url: appImageArm64Asset?.browser_download_url ?? (tag === FALLBACK_TAG ? FALLBACK_RELEASE.linuxAppImageArm64Url : fallbackUrl),
      linuxAppImageSizeLabel: formatMB(appImageAsset?.size) ?? FALLBACK_RELEASE.linuxAppImageSizeLabel,
      linuxDebUrl: debAsset?.browser_download_url ?? (tag === FALLBACK_TAG ? FALLBACK_RELEASE.linuxDebUrl : fallbackUrl),
      linuxDebArm64Url: debArm64Asset?.browser_download_url ?? (tag === FALLBACK_TAG ? FALLBACK_RELEASE.linuxDebArm64Url : fallbackUrl),
      linuxDebSizeLabel: formatMB(debAsset?.size) ?? FALLBACK_RELEASE.linuxDebSizeLabel,
      linuxRpmUrl: rpmAsset?.browser_download_url ?? (tag === FALLBACK_TAG ? FALLBACK_RELEASE.linuxRpmUrl : fallbackUrl),
      linuxRpmArm64Url: rpmArm64Asset?.browser_download_url ?? (tag === FALLBACK_TAG ? FALLBACK_RELEASE.linuxRpmArm64Url : fallbackUrl),
      linuxRpmSizeLabel: formatMB(rpmAsset?.size) ?? FALLBACK_RELEASE.linuxRpmSizeLabel,
      linuxPacmanUrl: pacmanAsset?.browser_download_url ?? (tag === FALLBACK_TAG ? FALLBACK_RELEASE.linuxPacmanUrl : fallbackUrl),
      linuxTarUrl: tarAsset?.browser_download_url ?? (tag === FALLBACK_TAG ? FALLBACK_RELEASE.linuxTarUrl : fallbackUrl),
      linuxTarArm64Url: tarArm64Asset?.browser_download_url ?? (tag === FALLBACK_TAG ? FALLBACK_RELEASE.linuxTarArm64Url : fallbackUrl),
      checksumsUrl: sumAsset?.browser_download_url ?? (tag === FALLBACK_TAG ? FALLBACK_RELEASE.checksumsUrl : fallbackUrl),
      releaseChanges: extractReleaseChanges(data.body),
      allAssets: assets.length > 0
        ? assets.map((a) => ({
            name: a.name,
            url: a.browser_download_url,
            sizeLabel: formatMB(a.size) ?? "Asset",
          }))
        : FALLBACK_RELEASE.allAssets,
    };
  } catch {
    return FALLBACK_RELEASE;
  }
}

const rawSiteUrl = process.env.NEXT_PUBLIC_SITE_URL?.trim();
export const SITE_URL = (rawSiteUrl && rawSiteUrl.length > 0 ? rawSiteUrl : "https://devdock.sunnysahsi.com").replace(/\/+$/, "");

export const REPO_LINKS = {
  github: "https://github.com/sahsisunny/devdock",
  releases: "https://github.com/sahsisunny/devdock/releases",
  issues: "https://github.com/sahsisunny/devdock/issues",
  developerSite: "https://sunnysahsi.com",
  developerGithub: "https://github.com/sahsisunny",
};
