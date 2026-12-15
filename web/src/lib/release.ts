export interface ReleaseInfo {
  version: string;
  tag: string;
  publishedAt: string;
  releaseUrl: string;
  dmgUrl: string;
  dmgSizeLabel: string;
  zipUrl: string;
  zipSizeLabel: string;
  checksumsUrl: string;
}

const FALLBACK_RELEASE: ReleaseInfo = {
  version: "1.0.0",
  tag: "v1.0.0",
  publishedAt: "2026-12-15",
  releaseUrl: "https://github.com/sahsisunny/devdock/releases/tag/v1.0.0",
  dmgUrl: "https://github.com/sahsisunny/devdock/releases/download/v1.0.0/DevDock-1.0.0.dmg",
  dmgSizeLabel: "DMG Installer",
  zipUrl: "https://github.com/sahsisunny/devdock/releases/download/v1.0.0/DevDock-1.0.0-macOS.zip",
  zipSizeLabel: "Portable ZIP",
  checksumsUrl: "https://github.com/sahsisunny/devdock/releases/download/v1.0.0/SHA256SUMS.txt",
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
    const zipAsset = assets.find((a) => a.name.endsWith(".zip"));
    const sumAsset = assets.find((a) => a.name.includes("SHA256SUMS"));

    return {
      version,
      tag,
      publishedAt: data.published_at ? data.published_at.slice(0, 10) : FALLBACK_RELEASE.publishedAt,
      releaseUrl: data.html_url ?? FALLBACK_RELEASE.releaseUrl,
      dmgUrl: dmgAsset?.browser_download_url ?? FALLBACK_RELEASE.dmgUrl,
      dmgSizeLabel: formatMB(dmgAsset?.size) ?? FALLBACK_RELEASE.dmgSizeLabel,
      zipUrl: zipAsset?.browser_download_url ?? FALLBACK_RELEASE.zipUrl,
      zipSizeLabel: formatMB(zipAsset?.size) ?? FALLBACK_RELEASE.zipSizeLabel,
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
