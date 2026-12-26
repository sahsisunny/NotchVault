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
  "On-Device Text Polish (⌘⇧P) powered by Apple Intelligence: rewrites plain text from any app into polite, formal, human-sounding prose with proper capitalisation, zero em-dashes, and zero added emojis.",
  "Suggest on Copy non-destructive Notch banner with live loading spinner, cancel button, Use & Copy action, Undo restoration, and row-level Polish / Undo pills.",
  "Custom Communication Language dropdown suggesting your macOS system language first, plus 19 Apple Intelligence-supported languages and Hindi & Hinglish (Beta).",
  "Global ⌘⇧P shortcut recorder with 3-way conflict detection, Clip Inspector Polish action, and optional Polish Notch quick action — all without Accessibility permissions.",
  "Native macOS application main menu bar synced live with Text Polish, Monitoring, Notch Shelf, and Appearance settings.",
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
