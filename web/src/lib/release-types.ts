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
  "Native macOS 14+ clipboard manager and MacBook notch shelf with 5 presets, independent Light/Dark themes, 4 copy capture animations, 5 opening physics, and customizable row quick actions.",
  "AES-256-GCM encrypted Secrets Vault backed by macOS Keychain with masked previews, Touch ID reveal, 30s auto-clear copy, inline title editing, and 40+ brand provider icons.",
  "Type-aware inspector for URLs, code/snippets, JSON trees & TS/Swift model generation, JWT decoding (with unsigned warning), Base64, UUID, Unix timestamps, shell commands, images (Vision OCR), PDFs, files, colors (WCAG contrast), and plain text.",
  "On-device categorization, smart tagging, 18 local AI actions, and multi-profile collection catalog that hides empty collections.",
  "Customizable global shortcuts with interactive recorders and duplicate/macOS system conflict detection.",
  "Multi-select history actions, bulk delete with GPU-rendered particle vanish animation, and incremental pagination.",
  "Versioned atomic JSON storage (schemaVersion = 2) with corrupt-file backup recovery and error banners.",
  "Lifecycle resilience across display changes, Spaces, full-screen apps, and wake-from-sleep.",
  "Optional type-based macOS sound cues (off by default) across 10 clip categories.",
  "Zero third-party dependencies, release packaging script (scripts/package-app.sh), entitlements, MIT license, and documentation.",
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
