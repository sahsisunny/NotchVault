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

function stripInlineMarkdown(text: string): string {
  return text
    .replace(/\[([^\]]+)\]\([^)]+\)/g, "$1")
    .replace(/\*\*(.*?)\*\*/g, "$1")
    .replace(/`(.*?)`/g, "$1")
    .trim();
}

function parseReleaseNotes(body: string | null | undefined): string[] {
  if (!body) return [];

  let inCodeBlock = false;
  const notes: string[] = [];
  const seen = new Set<string>();

  for (const rawLine of body.split(/\r?\n/)) {
    const line = rawLine.trim();

    if (line.startsWith("```") || line.startsWith("~~~")) {
      inCodeBlock = !inCodeBlock;
      continue;
    }
    if (inCodeBlock || !line) continue;

    const lower = line.toLowerCase();
    if (lower.includes("full changelog:")) break;

    if (line.startsWith("#")) {
      const heading = line.replace(/^#+\s*/, "").toLowerCase();
      if (
        heading.includes("download") ||
        heading.includes("checksum") ||
        heading.includes("installation") ||
        heading.includes("install ")
      ) {
        break;
      }
      continue;
    }

    if (!/^[-*]\s+/.test(line)) continue;

    if (
      lower.includes("sha-256:") ||
      lower.includes("sha256sums.txt") ||
      lower.includes("xattr -dr") ||
      lower.includes("com.apple.quarantine")
    ) {
      continue;
    }

    const cleaned = stripInlineMarkdown(line.replace(/^[-*]\s+/, ""));
    if (!cleaned) continue;

    const dedupeKey = cleaned.toLowerCase();
    if (seen.has(dedupeKey)) continue;
    seen.add(dedupeKey);

    notes.push(cleaned);
    if (notes.length >= 20) break;
  }

  return notes;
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
 * Fetches up to 20 published GitHub releases for `/changelog`, homepage, and footer
 * from a single cached request so all routes stay consistent and stay well under
 * GitHub's unauthenticated rate limit (max ~20 req/hr).
 *
 * Uses a short 3-minute revalidate on success (instead of 1 hour) so new releases
 * show up promptly, and a shorter 1-minute retry window on transient failures.
 */
export async function getAllReleases(): Promise<ReleaseInfo[]> {
  "use cache";
  cacheTag("github-release");

  try {
    const res = await fetch(`${GITHUB_RELEASES_API}?per_page=20`, {
      headers: githubHeaders(),
      signal: AbortSignal.timeout(4000),
    });
    if (!res.ok) {
      cacheLife({ stale: 60, revalidate: 60, expire: 360 });
      return [FALLBACK_RELEASE];
    }
    const list = (await res.json()) as GitHubReleaseRaw[];
    if (!Array.isArray(list) || list.length === 0) {
      cacheLife({ stale: 60, revalidate: 60, expire: 360 });
      return [FALLBACK_RELEASE];
    }
    const published = list
      .filter((r) => !r.draft && !r.prerelease)
      .sort((a, b) => {
        const ta = a.published_at ? Date.parse(a.published_at) : 0;
        const tb = b.published_at ? Date.parse(b.published_at) : 0;
        return tb - ta;
      });
    if (published.length === 0) {
      cacheLife({ stale: 60, revalidate: 60, expire: 360 });
      return [FALLBACK_RELEASE];
    }
    cacheLife({ stale: 60, revalidate: 180, expire: 3600 });
    return published.map(normalizeRelease);
  } catch {
    cacheLife({ stale: 60, revalidate: 60, expire: 360 });
    return [FALLBACK_RELEASE];
  }
}

/**
 * Returns the latest published GitHub release for `sahsisunny/NotchVault`,
 * sharing the same cached fetch as `/changelog` so versions never drift.
 */
export async function getLatestRelease(): Promise<ReleaseInfo> {
  const releases = await getAllReleases();
  return releases[0] ?? FALLBACK_RELEASE;
}
