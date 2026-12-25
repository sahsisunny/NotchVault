import type { Metadata } from "next";
import Link from "next/link";
import { ArrowLeft, CheckCircle2, Download, ExternalLink } from "lucide-react";
import { REPO_URL } from "@/lib/data";
import { getAllReleases } from "@/lib/github-release";
import { formatBytes, formatReleaseDate } from "@/lib/release-types";

export const metadata: Metadata = {
  title: "Changelog",
  description:
    "Live GitHub release notes for NotchVault — native macOS 14+ clipboard manager, MacBook notch shelf, and AES-256-GCM encrypted secrets vault.",
  alternates: { canonical: "/changelog" },
};

export default async function ChangelogPage() {
  const releases = await getAllReleases();
  const latest = releases[0];

  return (
    <div className="bg-porcelain-grid min-h-[calc(100vh-120px)] px-4 pb-20 pt-24 sm:px-6 lg:px-8">
      <div className="mx-auto max-w-4xl">
        <Link
          href="/"
          className="mb-6 inline-flex items-center gap-1.5 text-sm font-medium text-slate-600 hover:text-[#2563EB]"
        >
          <ArrowLeft size={15} aria-hidden="true" />
          Back to NotchVault
        </Link>

        <div className="flex flex-wrap items-baseline justify-between gap-3">
          <div className="flex flex-wrap items-baseline gap-3">
            <h1 className="text-4xl font-extrabold tracking-[-0.04em] text-slate-900 sm:text-5xl">
              Changelog
            </h1>
            <span className="rounded-full bg-[#2563EB]/12 px-3 py-1 font-mono text-xs font-bold text-[#2563EB]">
              {latest.tagName}
              {latest.publishedAt ? ` · ${formatReleaseDate(latest.publishedAt)}` : ""}
            </span>
          </div>

          <a
            href={`${REPO_URL}/releases`}
            target="_blank"
            rel="noopener noreferrer"
            className="inline-flex items-center gap-1.5 text-xs font-semibold text-slate-700 hover:text-[#2563EB]"
          >
            <span>All GitHub Releases</span>
            <ExternalLink size={12} aria-hidden="true" />
          </a>
        </div>

        <p className="mt-2 text-sm text-slate-600">
          {latest.isLive
            ? "Synced automatically from GitHub Releases every hour."
            : "Showing v1.0.0 notes — live GitHub releases sync automatically once published."}
        </p>

        <div className="mt-8 space-y-5">
          {releases.map((rel) => (
            <article
              key={rel.tagName}
              className="nv-card-light rounded-[24px] p-6 sm:p-8"
            >
              <div className="flex flex-wrap items-center justify-between gap-3">
                <div>
                  <h2 className="text-lg font-bold text-slate-900">{rel.title}</h2>
                  {rel.publishedAt && (
                    <p className="mt-0.5 font-mono text-xs text-slate-500">
                      Released {formatReleaseDate(rel.publishedAt)}
                      {rel.totalDownloads > 0
                        ? ` · ${rel.totalDownloads.toLocaleString()} downloads`
                        : ""}
                    </p>
                  )}
                </div>

                {rel.primaryAsset ? (
                  <a
                    href={rel.primaryAsset.downloadUrl}
                    target="_blank"
                    rel="noopener noreferrer"
                    className="inline-flex items-center gap-1.5 rounded-full bg-[#2563EB] px-4 py-1.5 text-xs font-semibold text-white hover:bg-[#1D4ED8]"
                  >
                    <Download size={13} aria-hidden="true" />
                    <span>
                      {rel.primaryAsset.name}{" "}
                      {formatBytes(rel.primaryAsset.sizeBytes) &&
                        `(${formatBytes(rel.primaryAsset.sizeBytes)})`}
                    </span>
                  </a>
                ) : (
                  <a
                    href={rel.releaseUrl}
                    target="_blank"
                    rel="noopener noreferrer"
                    className="inline-flex items-center gap-1.5 rounded-full border border-slate-300 bg-white px-3.5 py-1.5 text-xs font-semibold text-slate-700 hover:border-[#2563EB]/40 hover:text-[#2563EB]"
                  >
                    <span>View Release</span>
                    <ExternalLink size={12} aria-hidden="true" />
                  </a>
                )}
              </div>

              {rel.notes.length > 0 && (
                <ul className="mt-5 space-y-3">
                  {rel.notes.map((entry) => (
                    <li
                      key={entry}
                      className="flex items-start gap-3 text-sm leading-relaxed text-slate-700"
                    >
                      <CheckCircle2
                        size={16}
                        className="mt-0.5 shrink-0 text-[#10B981]"
                        aria-hidden="true"
                      />
                      <span>{entry}</span>
                    </li>
                  ))}
                </ul>
              )}
            </article>
          ))}
        </div>
      </div>
    </div>
  );
}
