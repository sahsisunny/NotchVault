import { cacheLife, cacheTag } from "next/cache";
import { APP_VERSION, REPO_URL } from "./data";
import {
  FALLBACK_RELEASE,
  type ReleaseAsset,
  type ReleaseInfo,
} from "./release-types";

export const GITHUB_RELEASES_API =
  "https://api.github.com/repos/sahsisunny/NotchVault/releases";

interface GitHubAssetRaw {
  name?: string;
  browser_download_url?: string;
  size?: number;
  download_count?: number;
}

interface GitHubReleaseRaw {
  tag_name?: string;
  name?: string;
  draft?: boolean;
  prerelease?: boolean;
  published_at?: string | null;
  html_url?: string;
  body?: string | null;
  assets?: GitHubAssetRaw[];
}

function parseReleaseNotes(body: string | null | undefined): string[] {
  if (!body) return [];
  return body
    .split(/\r?\n/)
    .map((line) => line.trim())
    .filter((line) => /^[-*]\s+/.test(line))
    .map((line) =>
      line
        .replace(/^[-*]\s+/, "")
        .replace(/\*\*(.*?)\*\*/g, "$1")
        .replace(/`(.*?)`/g, "$1")
        .trim()
    )
    .filter(Boolean)
    .slice(0, 14);
}

function pickPrimaryAsset(assets: ReleaseAsset[]): ReleaseAsset | null {
  return (
    assets.find((a) => a.name.toLowerCase().endsWith(".dmg")) ??
    assets.find((a) => a.name.toLowerCase().endsWith(".zip")) ??
    assets.find((a) => a.name.toLowerCase().endsWith(".pkg")) ??
    null
  );
}

function normalizeRelease(raw: GitHubReleaseRaw): ReleaseInfo {
  const tagName = raw.tag_name?.trim() || `v${APP_VERSION}`;
  const version = tagName.replace(/^v/i, "") || APP_VERSION;
  const assets: ReleaseAsset[] = (raw.assets ?? [])
    .filter((a) => a.name && a.browser_download_url)
    .map((a) => ({
      name: a.name as string,
      downloadUrl: a.browser_download_url as string,
      sizeBytes: typeof a.size === "number" ? a.size : 0,
      downloadCount: typeof a.download_count === "number" ? a.download_count : 0,
    }));

  return {
    isLive: true,
    tagName,
    version,
    title: raw.name?.trim() || `NotchVault ${tagName}`,
    publishedAt: raw.published_at ?? null,
    releaseUrl: raw.html_url || `${REPO_URL}/releases`,
    primaryAsset: pickPrimaryAsset(assets),
    assets,
    notes: parseReleaseNotes(raw.body),
    totalDownloads: assets.reduce((sum, a) => sum + a.downloadCount, 0),
  };
}

function githubHeaders(): HeadersInit {
  const headers: Record<string, string> = {
    Accept: "application/vnd.github+json",
    "User-Agent": "NotchVault-Landing-Page",
  };
  if (process.env.GITHUB_TOKEN) {
    headers.Authorization = `Bearer ${process.env.GITHUB_TOKEN}`;
  }
  return headers;
}

/**
 * Fetches the latest published GitHub release for `sahsisunny/NotchVault`.
 * Uses Next.js 16 Cache Components (`'use cache'` + `cacheLife('hours')`) so
 * new releases appear automatically with zero client waterfall and graceful fallback.
 */
export async function getLatestRelease(): Promise<ReleaseInfo> {
  "use cache";
  cacheLife("hours");
  cacheTag("github-release");

  try {
    const res = await fetch(`${GITHUB_RELEASES_API}/latest`, {
      headers: githubHeaders(),
      signal: AbortSignal.timeout(4000),
    });
    if (!res.ok) return FALLBACK_RELEASE;
    const raw = (await res.json()) as GitHubReleaseRaw;
    if (!raw || raw.draft) return FALLBACK_RELEASE;
    return normalizeRelease(raw);
  } catch {
    return FALLBACK_RELEASE;
  }
}

/**
 * Fetches up to 10 published GitHub releases for `/changelog`.
 */
export async function getAllReleases(): Promise<ReleaseInfo[]> {
  "use cache";
  cacheLife("hours");
  cacheTag("github-release");

  try {
    const res = await fetch(`${GITHUB_RELEASES_API}?per_page=10`, {
      headers: githubHeaders(),
      signal: AbortSignal.timeout(4000),
    });
    if (!res.ok) return [FALLBACK_RELEASE];
    const list = (await res.json()) as GitHubReleaseRaw[];
    if (!Array.isArray(list) || list.length === 0) return [FALLBACK_RELEASE];
    const published = list.filter((r) => !r.draft && !r.prerelease);
    return published.length > 0 ? published.map(normalizeRelease) : [FALLBACK_RELEASE];
  } catch {
    return [FALLBACK_RELEASE];
  }
}
