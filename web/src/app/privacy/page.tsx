import type { Metadata } from "next";
import Link from "next/link";
import { ArrowLeft, HardDrive, ShieldOff, EyeOff, RotateCcw } from "lucide-react";
import { EXCLUDED_PASSWORD_MANAGERS } from "@/lib/data";

export const metadata: Metadata = {
  title: "Privacy",
  description:
    "NotchVault stores clipboard history strictly on your Mac with zero clipboard uploads, zero analytics, optional GitHub Releases update checks, and automatic password-manager exclusions.",
  alternates: { canonical: "/privacy" },
};

export default function PrivacyPage() {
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

        <h1 className="text-4xl font-extrabold tracking-[-0.04em] text-slate-900 sm:text-5xl">
          Privacy Policy
        </h1>
        <p className="mt-3 max-w-2xl text-base text-slate-600">
          Your clipboard never leaves your Mac.
        </p>

        <div className="mt-10 grid gap-4 sm:grid-cols-2">
          <article className="nv-card-light rounded-2xl p-6">
            <span className="mb-4 inline-flex h-10 w-10 items-center justify-center rounded-xl bg-[#2563EB]/12 text-[#2563EB]">
              <HardDrive size={20} aria-hidden="true" />
            </span>
            <h2 className="text-base font-bold text-slate-900">Local-Only Storage</h2>
            <p className="mt-2 text-sm leading-relaxed text-slate-600">
              History, collections, settings, and images are written atomically to{" "}
              <code className="rounded bg-slate-100 px-1.5 py-0.5 font-mono text-xs [overflow-wrap:anywhere]">
                ~/Library/Application Support/NotchVault
              </code>
              .
            </p>
          </article>

          <article className="nv-card-light rounded-2xl p-6">
            <span className="mb-4 inline-flex h-10 w-10 items-center justify-center rounded-xl bg-[#10B981]/14 text-[#059669]">
              <ShieldOff size={20} aria-hidden="true" />
            </span>
            <h2 className="text-base font-bold text-slate-900">Zero Telemetry &amp; Cloud Uploads</h2>
            <p className="mt-2 text-sm leading-relaxed text-slate-600">
              No analytics, no crash trackers, no ads, no accounts, and zero clipboard uploads.
              On-Device Text Polish runs locally through Apple Intelligence with zero Accessibility
              permissions. Optional update checks contact GitHub Releases over HTTPS only and can
              be turned off in About.
            </p>
          </article>

          <article className="nv-card-light rounded-2xl p-6">
            <span className="mb-4 inline-flex h-10 w-10 items-center justify-center rounded-xl bg-[#7C3AED]/14 text-[#6D28D9]">
              <EyeOff size={20} aria-hidden="true" />
            </span>
            <h2 className="text-base font-bold text-slate-900">Screen-Share Protection</h2>
            <p className="mt-2 text-sm leading-relaxed text-slate-600">
              Option to hide NotchVault panels during screen sharing and pause monitoring anytime
              from the notch, menu bar, or sidebar.
            </p>
          </article>

          <article className="nv-card-light rounded-2xl p-6">
            <span className="mb-4 inline-flex h-10 w-10 items-center justify-center rounded-xl bg-amber-500/14 text-amber-600">
              <RotateCcw size={20} aria-hidden="true" />
            </span>
            <h2 className="text-base font-bold text-slate-900">Recovery &amp; Retention</h2>
            <p className="mt-2 text-sm leading-relaxed text-slate-600">
              Versioned storage (<code className="font-mono text-xs">schemaVersion = 2</code>) with
              automatic migration, corrupt-file backup recovery, retention policies, and one-click clear.
            </p>
          </article>
        </div>

        <section className="nv-card-light mt-6 rounded-2xl p-6">
          <h2 className="text-base font-bold text-slate-900">Default App Exclusions</h2>
          <p className="mt-2 text-sm text-slate-600">
            Sensitive password managers are excluded automatically out of the box (customizable in Settings):
          </p>
          <ul className="mt-4 flex flex-wrap gap-2">
            {EXCLUDED_PASSWORD_MANAGERS.map((name) => (
              <li
                key={name}
                className="rounded-full border border-slate-200 bg-[#F8FAFE] px-3.5 py-1 text-xs font-semibold text-slate-800"
              >
                {name}
              </li>
            ))}
          </ul>
        </section>
      </div>
    </div>
  );
}
