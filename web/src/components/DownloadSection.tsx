"use client";

import { useState } from "react";
import { Check, Copy, Download, ExternalLink, ShieldAlert, Terminal } from "lucide-react";
import { REPO_URL } from "@/lib/data";
import {
  FALLBACK_RELEASE,
  formatBytes,
  formatReleaseDate,
  type ReleaseInfo,
} from "@/lib/release-types";

const BUILD_CMD =
  "git clone https://github.com/sahsisunny/NotchVault.git && cd NotchVault && ./scripts/package-app.sh";
const GATEKEEPER_CMD =
  "xattr -dr com.apple.quarantine /Applications/NotchVault.app";

export function DownloadSection({
  release = FALLBACK_RELEASE,
}: {
  release?: ReleaseInfo;
}) {
  const [copied, setCopied] = useState(false);
  const [copiedGatekeeper, setCopiedGatekeeper] = useState(false);

  const hasDirectAsset = Boolean(release.primaryAsset?.downloadUrl);
  const primaryHref = release.primaryAsset?.downloadUrl ?? release.releaseUrl;
  const assetSize = release.primaryAsset
    ? formatBytes(release.primaryAsset.sizeBytes)
    : "";
  const published = formatReleaseDate(release.publishedAt);

  const handleCopy = () => {
    navigator.clipboard?.writeText(BUILD_CMD).catch(() => {});
    setCopied(true);
    window.setTimeout(() => setCopied(false), 1600);
  };

  const handleCopyGatekeeper = () => {
    navigator.clipboard?.writeText(GATEKEEPER_CMD).catch(() => {});
    setCopiedGatekeeper(true);
    window.setTimeout(() => setCopiedGatekeeper(false), 1600);
  };

  return (
    <section
      id="download"
      className="bg-porcelain-grid scroll-mt-14 overflow-x-clip px-4 py-20 sm:px-6 lg:px-8 lg:py-24"
    >
      <div className="nv-card-light relative mx-auto max-w-4xl overflow-hidden rounded-[32px] p-8 text-center sm:p-12">
        <div
          aria-hidden="true"
          className="pointer-events-none absolute -top-24 left-1/2 h-48 w-96 -translate-x-1/2 rounded-full bg-[#2563EB]/16 blur-3xl"
        />

        <div className="relative flex flex-col items-center">
          <picture>
            <source srcSet="/images/notchvault-icon-256.webp" type="image/webp" />
            <img
              src="/images/notchvault-icon-256.png"
              alt="NotchVault macOS app icon"
              width={76}
              height={76}
              loading="lazy"
              className="mb-5 h-[76px] w-[76px] drop-shadow-[0_14px_24px_rgba(37,99,235,0.28)]"
            />
          </picture>

          {release.isLive && (
            <div className="mb-3 inline-flex items-center gap-2 rounded-full border border-[#10B981]/30 bg-[#10B981]/10 px-3 py-1 font-mono text-[11px] font-semibold text-[#059669]">
              <span className="h-1.5 w-1.5 rounded-full bg-[#10B981]" aria-hidden="true" />
              <span>
                Latest Release · {release.tagName}
                {published ? ` · ${published}` : ""}
                {release.totalDownloads > 0
                  ? ` · ${release.totalDownloads.toLocaleString()} downloads`
                  : ""}
              </span>
            </div>
          )}

          <h2 className="text-[clamp(2rem,4.5vw,3.1rem)] font-extrabold leading-[1.06] tracking-[-0.038em] text-[#0F172A]">
            Own your clipboard.
          </h2>
          <p className="mt-3 max-w-md text-sm text-slate-600 sm:text-base">
            macOS 14.0+ · Swift 6 · 0 third-party dependencies · MIT License
          </p>

          <div className="mt-7 flex flex-wrap items-center justify-center gap-3">
            <a
              href={primaryHref}
              {...(hasDirectAsset
                ? { download: release.primaryAsset?.name }
                : { target: "_blank", rel: "noopener noreferrer" })}
              className="inline-flex h-12 items-center gap-2 rounded-full bg-[#2563EB] px-7 text-sm font-semibold text-white shadow-[0_10px_28px_-8px_rgba(37,99,235,0.6)] transition-all hover:-translate-y-0.5 hover:bg-[#1D4ED8]"
            >
              {release.primaryAsset ? (
                <>
                  <Download size={16} aria-hidden="true" />
                  <span>
                    Download {release.tagName}
                    {assetSize ? ` (${assetSize})` : ""}
                  </span>
                </>
              ) : (
                <>
                  <span>Get NotchVault {release.tagName}</span>
                  <ExternalLink size={15} aria-hidden="true" />
                </>
              )}
            </a>

            <a
              href={REPO_URL}
              target="_blank"
              rel="noopener noreferrer"
              className="inline-flex h-12 items-center gap-2 rounded-full border border-slate-300/90 bg-white px-6 text-sm font-semibold text-slate-800 shadow-sm transition-all hover:-translate-y-0.5 hover:border-[#2563EB]/40 hover:text-[#2563EB]"
            >
              <span>View Source</span>
              <ExternalLink size={14} aria-hidden="true" />
            </a>
          </div>

          {/* macOS Gatekeeper First-Launch Guide */}
          <div className="mt-7 w-full max-w-2xl rounded-2xl border border-slate-200/90 bg-[#F8FAFE] p-4 text-left sm:p-5">
            <div className="flex flex-wrap items-center justify-between gap-2">
              <div className="flex items-center gap-2">
                <span className="inline-flex h-7 w-7 shrink-0 items-center justify-center rounded-lg bg-amber-500/15 text-amber-600">
                  <ShieldAlert size={14} aria-hidden="true" />
                </span>
                <h3 className="text-xs font-bold text-slate-900 sm:text-[13px]">
                  First Launch · macOS Gatekeeper
                </h3>
              </div>
              <span className="rounded-full border border-slate-200 bg-white px-2.5 py-0.5 font-mono text-[10px] font-semibold text-slate-600">
                Ad-hoc signed
              </span>
            </div>

            <p className="mt-2.5 text-xs leading-relaxed text-slate-600 sm:text-[13px]">
              This build isn&apos;t notarized with Apple. After dragging{" "}
              <code className="rounded bg-white px-1.5 py-0.5 font-mono text-[11px] font-semibold text-slate-800 ring-1 ring-slate-200/80">
                NotchVault.app
              </code>{" "}
              into <strong className="font-semibold text-slate-800">Applications</strong>, right-click
              the app and choose <strong className="font-semibold text-slate-800">Open</strong> (or
              allow it under{" "}
              <strong className="font-semibold text-slate-800">
                System Settings → Privacy &amp; Security → Open Anyway
              </strong>
              ), or run:
            </p>

            <div className="mt-3 flex min-w-0 items-center justify-between gap-2 rounded-xl border border-slate-200 bg-[#0F172A] px-3.5 py-2.5 text-white">
              <code className="min-w-0 truncate font-mono text-[11.5px] text-slate-100">
                {GATEKEEPER_CMD}
              </code>
              <button
                type="button"
                onClick={handleCopyGatekeeper}
                aria-label="Copy Gatekeeper Terminal command"
                className="inline-flex h-7 w-7 shrink-0 items-center justify-center rounded-lg bg-white/10 text-slate-200 transition-colors hover:bg-white/20"
              >
                {copiedGatekeeper ? (
                  <Check size={13} className="text-[#34D399]" />
                ) : (
                  <Copy size={13} />
                )}
              </button>
            </div>
          </div>

          {/* Copyable Build Command */}
          <div className="mt-4 flex w-full max-w-2xl items-center justify-between gap-2 rounded-2xl border border-slate-200 bg-[#0F172A] px-4 py-3 text-left text-white shadow-inner">
            <div className="flex min-w-0 items-center gap-2.5">
              <Terminal size={14} className="shrink-0 text-[#10B981]" aria-hidden="true" />
              <code className="truncate font-mono text-xs text-slate-100">{BUILD_CMD}</code>
            </div>
            <button
              type="button"
              onClick={handleCopy}
              aria-label="Copy build command"
              className="inline-flex h-7 w-7 shrink-0 items-center justify-center rounded-lg bg-white/10 text-slate-200 transition-colors hover:bg-white/20"
            >
              {copied ? <Check size={13} className="text-[#34D399]" /> : <Copy size={13} />}
            </button>
          </div>
          <p className="mt-2 font-mono text-[11px] text-slate-500">
            Outputs ad-hoc signed dist/NotchVault.app
          </p>
        </div>
      </div>
    </section>
  );
}
