import { APP_VERSION, RELEASE_DATE, REPO_URL } from "./data";

export interface ReleaseAsset {
  name: string;
  downloadUrl: string;
  sizeBytes: number;
  downloadCount: number;
}

export interface ReleaseInfo {
  isLive: boolean;
  tagName: string;
  version: string;
  title: string;
  publishedAt: string | null;
  releaseUrl: string;
  primaryAsset: ReleaseAsset | null;
  assets: ReleaseAsset[];
  notes: string[];
  totalDownloads: number;
}

export const FALLBACK_NOTES: string[] = [
  "In-app auto-updater in About and the menu bar backed by GitHub Releases with SHA-256 checksum verification, signature checks, readable What's New notes, and automatic relaunch.",
  "Dedicated Animations tab in Settings combining Reduce Animation with optional Copy Capture, Notch Opening, and Deletion animations (all defaulting to None, with sounds off by default).",
  "Full-width Appearance and Keyboard Shortcuts rows with high-contrast individual shortcut keycaps.",
  "Polished Manage Collections, Snippet Editor, and Diff modals with click-outside-to-dismiss support.",
  "Fixed a launch crash in GitHub Actions macOS 15 builds caused by SwiftPM executable resource bundle lookup.",
  "Cleaner Workspace header, Behavior settings, and About page layout.",
];

export const FALLBACK_RELEASE: ReleaseInfo = {
  isLive: false,
  tagName: `v${APP_VERSION}`,
  version: APP_VERSION,
  title: `NotchVault v${APP_VERSION}`,
  publishedAt: `${RELEASE_DATE}T00:00:00Z`,
  releaseUrl: `${REPO_URL}/releases/latest`,
  primaryAsset: null,
  assets: [],
  notes: FALLBACK_NOTES,
  totalDownloads: 0,
};

export function formatBytes(bytes: number): string {
  if (!Number.isFinite(bytes) || bytes <= 0) return "";
  const mb = bytes / (1024 * 1024);
  if (mb >= 1) return `${mb.toFixed(1)} MB`;
  return `${Math.max(1, Math.round(bytes / 1024))} KB`;
}

export function formatReleaseDate(iso: string | null): string {
  if (!iso) return "";
  const parsed = new Date(iso);
  if (Number.isNaN(parsed.getTime())) return "";
  return parsed.toISOString().slice(0, 10);
}
