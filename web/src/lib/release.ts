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
  winPortableSizeLabel: string;
  winMsiUrl: string;
  winZipUrl: string;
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
  checksumsUrl: string;
  allAssets: ReleaseAssetItem[];
}

const FALLBACK_VERSION = "1.0.0";
const FALLBACK_TAG = `v${FALLBACK_VERSION}`;

const FALLBACK_RELEASE: ReleaseInfo = {
  version: FALLBACK_VERSION,
  tag: FALLBACK_TAG,
  publishedAt: "2026-12-15",
  releaseUrl: `https://github.com/sahsisunny/devdock/releases/tag/${FALLBACK_TAG}`,
  dmgUrl: `https://github.com/sahsisunny/devdock/releases/download/${FALLBACK_TAG}/DevDock-${FALLBACK_VERSION}.dmg`,
  dmgSizeLabel: "DMG Installer",
  zipUrl: `https://github.com/sahsisunny/devdock/releases/download/${FALLBACK_TAG}/DevDock-${FALLBACK_VERSION}-macOS.zip`,
  zipSizeLabel: "Portable ZIP",
  winSetupUrl: `https://github.com/sahsisunny/devdock/releases/download/${FALLBACK_TAG}/DevDock-${FALLBACK_VERSION}-win-x64-setup.exe`,
  winSetupArm64Url: `https://github.com/sahsisunny/devdock/releases/download/${FALLBACK_TAG}/DevDock-${FALLBACK_VERSION}-win-arm64-setup.exe`,
  winSetupSizeLabel: "x64 Installer",
  winPortableUrl: `https://github.com/sahsisunny/devdock/releases/download/${FALLBACK_TAG}/DevDock-${FALLBACK_VERSION}-win-x64-portable.exe`,
  winPortableSizeLabel: "Portable .exe",
  winMsiUrl: `https://github.com/sahsisunny/devdock/releases/download/${FALLBACK_TAG}/DevDock-${FALLBACK_VERSION}-win-x64.msi`,
  winZipUrl: `https://github.com/sahsisunny/devdock/releases/download/${FALLBACK_TAG}/DevDock-${FALLBACK_VERSION}-win-x64.zip`,
  linuxAppImageUrl: `https://github.com/sahsisunny/devdock/releases/download/${FALLBACK_TAG}/DevDock-${FALLBACK_VERSION}-linux-x86_64.AppImage`,
  linuxAppImageArm64Url: `https://github.com/sahsisunny/devdock/releases/download/${FALLBACK_TAG}/DevDock-${FALLBACK_VERSION}-linux-arm64.AppImage`,
  linuxAppImageSizeLabel: "Universal",
  linuxDebUrl: `https://github.com/sahsisunny/devdock/releases/download/${FALLBACK_TAG}/DevDock-${FALLBACK_VERSION}-linux-amd64.deb`,
  linuxDebArm64Url: `https://github.com/sahsisunny/devdock/releases/download/${FALLBACK_TAG}/DevDock-${FALLBACK_VERSION}-linux-arm64.deb`,
  linuxDebSizeLabel: "Ubuntu / Debian",
  linuxRpmUrl: `https://github.com/sahsisunny/devdock/releases/download/${FALLBACK_TAG}/DevDock-${FALLBACK_VERSION}-linux-x86_64.rpm`,
  linuxRpmArm64Url: `https://github.com/sahsisunny/devdock/releases/download/${FALLBACK_TAG}/DevDock-${FALLBACK_VERSION}-linux-aarch64.rpm`,
  linuxRpmSizeLabel: "Fedora / RHEL",
  linuxPacmanUrl: `https://github.com/sahsisunny/devdock/releases/download/${FALLBACK_TAG}/DevDock-${FALLBACK_VERSION}-linux-x64.pacman`,
  linuxTarUrl: `https://github.com/sahsisunny/devdock/releases/download/${FALLBACK_TAG}/DevDock-${FALLBACK_VERSION}-linux-x64.tar.gz`,
  checksumsUrl: `https://github.com/sahsisunny/devdock/releases/download/${FALLBACK_TAG}/SHA256SUMS.txt`,
  allAssets: [],
};

function formatMB(bytes?: number): string | null {
  if (!bytes || bytes <= 0) return null;
  return `${(bytes / (1024 * 1024)).toFixed(1)} MB`;
}

export async function getLatestRelease(): Promise<ReleaseInfo> {
  try {
    const res = await fetch("https://api.github.com/repos/sahsisunny/devdock/releases/latest", {
      headers: {
        Accept: "application/vnd.github+json",
        "User-Agent": "DevDock-Web/1.0",
      },
      next: { revalidate: 300 },
    });

    if (!res.ok) {
      return FALLBACK_RELEASE;
    }

    const data = (await res.json()) as {
      tag_name?: string;
      published_at?: string;
      html_url?: string;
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
    const winMsiAsset = findAsset((n) => n.endsWith(".msi"));
    const winZipAsset = findAsset((n) => n.includes("win") && n.endsWith(".zip") && !n.includes("arm64"));
    const appImageAsset = findAsset((n) => n.endsWith(".AppImage") && !n.includes("arm64"));
    const appImageArm64Asset = findAsset((n) => n.endsWith(".AppImage") && n.includes("arm64"));
    const debAsset = findAsset((n) => n.endsWith(".deb") && !n.includes("arm64"));
    const debArm64Asset = findAsset((n) => n.endsWith(".deb") && n.includes("arm64"));
    const rpmAsset = findAsset((n) => n.endsWith(".rpm") && !n.includes("aarch64") && !n.includes("arm64"));
    const rpmArm64Asset = findAsset((n) => n.endsWith(".rpm") && (n.includes("aarch64") || n.includes("arm64")));
    const pacmanAsset = findAsset((n) => n.endsWith(".pacman"));
    const tarAsset = findAsset((n) => n.endsWith(".tar.gz") && !n.includes("arm64"));
    const sumAsset = findAsset((n) => n.includes("SHA256SUMS"));

    return {
      version,
      tag,
      publishedAt: data.published_at ? data.published_at.slice(0, 10) : FALLBACK_RELEASE.publishedAt,
      releaseUrl: fallbackUrl,
      dmgUrl: dmgAsset?.browser_download_url ?? FALLBACK_RELEASE.dmgUrl,
      dmgSizeLabel: formatMB(dmgAsset?.size) ?? FALLBACK_RELEASE.dmgSizeLabel,
      zipUrl: macZipAsset?.browser_download_url ?? FALLBACK_RELEASE.zipUrl,
      zipSizeLabel: formatMB(macZipAsset?.size) ?? FALLBACK_RELEASE.zipSizeLabel,
      winSetupUrl: winSetupAsset?.browser_download_url ?? (tag === FALLBACK_TAG ? FALLBACK_RELEASE.winSetupUrl : fallbackUrl),
      winSetupArm64Url: winSetupArm64Asset?.browser_download_url ?? (tag === FALLBACK_TAG ? FALLBACK_RELEASE.winSetupArm64Url : fallbackUrl),
      winSetupSizeLabel: formatMB(winSetupAsset?.size) ?? FALLBACK_RELEASE.winSetupSizeLabel,
      winPortableUrl: winPortableAsset?.browser_download_url ?? (tag === FALLBACK_TAG ? FALLBACK_RELEASE.winPortableUrl : fallbackUrl),
      winPortableSizeLabel: formatMB(winPortableAsset?.size) ?? FALLBACK_RELEASE.winPortableSizeLabel,
      winMsiUrl: winMsiAsset?.browser_download_url ?? (tag === FALLBACK_TAG ? FALLBACK_RELEASE.winMsiUrl : fallbackUrl),
      winZipUrl: winZipAsset?.browser_download_url ?? (tag === FALLBACK_TAG ? FALLBACK_RELEASE.winZipUrl : fallbackUrl),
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
      checksumsUrl: sumAsset?.browser_download_url ?? FALLBACK_RELEASE.checksumsUrl,
      allAssets: assets.map((a) => ({
        name: a.name,
        url: a.browser_download_url,
        sizeLabel: formatMB(a.size) ?? "Asset",
      })),
    };
  } catch {
    return FALLBACK_RELEASE;
  }
}

export const SITE_URL = process.env.NEXT_PUBLIC_SITE_URL ?? "https://devdock.sunnysahsi.com";

export const REPO_LINKS = {
  github: "https://github.com/sahsisunny/devdock",
  releases: "https://github.com/sahsisunny/devdock/releases",
  issues: "https://github.com/sahsisunny/devdock/issues",
  developerSite: "https://sunnysahsi.com",
  developerGithub: "https://github.com/sahsisunny",
};
