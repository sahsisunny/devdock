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
  winSetupSizeLabel: string;
  winPortableUrl: string;
  winPortableSizeLabel: string;
  linuxAppImageUrl: string;
  linuxAppImageSizeLabel: string;
  linuxDebUrl: string;
  linuxDebSizeLabel: string;
  linuxRpmUrl: string;
  linuxRpmSizeLabel: string;
  linuxTarUrl: string;
  checksumsUrl: string;
}

const FALLBACK_VERSION = "1.0.3";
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
  winSetupSizeLabel: "Installer (.exe)",
  winPortableUrl: `https://github.com/sahsisunny/devdock/releases/download/${FALLBACK_TAG}/DevDock-${FALLBACK_VERSION}-win-x64-portable.exe`,
  winPortableSizeLabel: "Portable (.exe)",
  linuxAppImageUrl: `https://github.com/sahsisunny/devdock/releases/download/${FALLBACK_TAG}/DevDock-${FALLBACK_VERSION}-linux-x86_64.AppImage`,
  linuxAppImageSizeLabel: "AppImage",
  linuxDebUrl: `https://github.com/sahsisunny/devdock/releases/download/${FALLBACK_TAG}/DevDock-${FALLBACK_VERSION}-linux-amd64.deb`,
  linuxDebSizeLabel: ".deb (Debian/Ubuntu)",
  linuxRpmUrl: `https://github.com/sahsisunny/devdock/releases/download/${FALLBACK_TAG}/DevDock-${FALLBACK_VERSION}-linux-x86_64.rpm`,
  linuxRpmSizeLabel: ".rpm (Fedora/RHEL)",
  linuxTarUrl: `https://github.com/sahsisunny/devdock/releases/download/${FALLBACK_TAG}/DevDock-${FALLBACK_VERSION}-linux-x64.tar.gz`,
  checksumsUrl: `https://github.com/sahsisunny/devdock/releases/download/${FALLBACK_TAG}/SHA256SUMS.txt`,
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

    const dmgAsset = assets.find((a) => a.name.endsWith(".dmg"));
    const macZipAsset = assets.find((a) => a.name.endsWith("-macOS.zip") || (a.name.endsWith(".zip") && !a.name.includes("win")));
    const winSetupAsset = assets.find((a) => a.name.endsWith("-setup.exe") || (a.name.endsWith(".exe") && !a.name.includes("portable")));
    const winPortableAsset = assets.find((a) => a.name.includes("portable") && a.name.endsWith(".exe"));
    const appImageAsset = assets.find((a) => a.name.endsWith(".AppImage"));
    const debAsset = assets.find((a) => a.name.endsWith(".deb"));
    const rpmAsset = assets.find((a) => a.name.endsWith(".rpm"));
    const tarAsset = assets.find((a) => a.name.endsWith(".tar.gz"));
    const sumAsset = assets.find((a) => a.name.includes("SHA256SUMS"));

    return {
      version,
      tag,
      publishedAt: data.published_at ? data.published_at.slice(0, 10) : FALLBACK_RELEASE.publishedAt,
      releaseUrl: data.html_url ?? FALLBACK_RELEASE.releaseUrl,
      dmgUrl: dmgAsset?.browser_download_url ?? FALLBACK_RELEASE.dmgUrl,
      dmgSizeLabel: formatMB(dmgAsset?.size) ?? FALLBACK_RELEASE.dmgSizeLabel,
      zipUrl: macZipAsset?.browser_download_url ?? FALLBACK_RELEASE.zipUrl,
      zipSizeLabel: formatMB(macZipAsset?.size) ?? FALLBACK_RELEASE.zipSizeLabel,
      winSetupUrl: winSetupAsset?.browser_download_url ?? (tag === FALLBACK_TAG ? FALLBACK_RELEASE.winSetupUrl : (data.html_url ?? REPO_LINKS.releases)),
      winSetupSizeLabel: formatMB(winSetupAsset?.size) ?? ".exe",
      winPortableUrl: winPortableAsset?.browser_download_url ?? (tag === FALLBACK_TAG ? FALLBACK_RELEASE.winPortableUrl : (data.html_url ?? REPO_LINKS.releases)),
      winPortableSizeLabel: formatMB(winPortableAsset?.size) ?? ".exe",
      linuxAppImageUrl: appImageAsset?.browser_download_url ?? (tag === FALLBACK_TAG ? FALLBACK_RELEASE.linuxAppImageUrl : (data.html_url ?? REPO_LINKS.releases)),
      linuxAppImageSizeLabel: formatMB(appImageAsset?.size) ?? "x86_64",
      linuxDebUrl: debAsset?.browser_download_url ?? (tag === FALLBACK_TAG ? FALLBACK_RELEASE.linuxDebUrl : (data.html_url ?? REPO_LINKS.releases)),
      linuxDebSizeLabel: formatMB(debAsset?.size) ?? "Debian/Ubuntu",
      linuxRpmUrl: rpmAsset?.browser_download_url ?? (tag === FALLBACK_TAG ? FALLBACK_RELEASE.linuxRpmUrl : (data.html_url ?? REPO_LINKS.releases)),
      linuxRpmSizeLabel: formatMB(rpmAsset?.size) ?? "Fedora/RHEL",
      linuxTarUrl: tarAsset?.browser_download_url ?? (tag === FALLBACK_TAG ? FALLBACK_RELEASE.linuxTarUrl : (data.html_url ?? REPO_LINKS.releases)),
      checksumsUrl: sumAsset?.browser_download_url ?? FALLBACK_RELEASE.checksumsUrl,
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
