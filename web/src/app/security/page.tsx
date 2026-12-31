import type { Metadata } from "next";
import Link from "next/link";
import { ArrowLeft, KeyRound, Lock, ShieldCheck, AlertTriangle } from "lucide-react";
import { CREATOR_URL, REPO_URL } from "@/lib/data";
import { getLatestRelease } from "@/lib/github-release";

export const metadata: Metadata = {
  title: "Security Architecture",
  description:
    "How NotchVault protects API keys, tokens, and passwords with AES-256-GCM encryption, macOS Keychain storage, Touch ID reveal, and SHA-256 verified updates.",
  alternates: { canonical: "/security" },
};

const SPECS = [
  {
    title: "AES-256-GCM Encryption",
    body: "Detected secrets and manually saved credentials are encrypted locally using Apple CryptoKit AES-256-GCM before hitting disk.",
    icon: Lock,
  },
  {
    title: "Device-Only Keychain Key",
    body: "A 256-bit symmetric key lives in macOS Keychain under service com.notchvault.clipboard.vault with kSecAttrAccessibleWhenUnlockedThisDeviceOnly.",
    icon: KeyRound,
  },
  {
    title: "Touch ID Reveal & 30s Auto-Clear",
    body: "Vault previews stay masked by default. Revealing requires device authentication (auto-hides in 15s) and copying schedules a 30s clipboard clear.",
    icon: ShieldCheck,
  },
  {
    title: "JWT Decoding Notice",
    body: "JWT inspection decodes Base64URL header and payload locally for readability only. It does not verify cryptographic signatures.",
    icon: AlertTriangle,
  },
];

export default async function SecurityPage() {
  const release = await getLatestRelease();
  const [major, minor] = release.version.split(".");
  const supportedSeries = major && minor ? `${major}.${minor}.x` : `${release.version}`;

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
          Security Architecture
        </h1>
        <p className="mt-3 max-w-2xl text-base text-slate-600">
          Encrypted locally. Zero clipboard uploads.
        </p>

        <div className="mt-10 grid gap-4 sm:grid-cols-2">
          {SPECS.map((spec) => {
            const Icon = spec.icon;
            return (
              <article key={spec.title} className="nv-card-light rounded-2xl p-6">
                <span className="mb-4 inline-flex h-10 w-10 items-center justify-center rounded-xl bg-[#10B981]/14 text-[#059669]">
                  <Icon size={20} aria-hidden="true" />
                </span>
                <h2 className="text-base font-bold text-slate-900">{spec.title}</h2>
                <p className="mt-2 text-sm leading-relaxed text-slate-600 [overflow-wrap:anywhere]">{spec.body}</p>
              </article>
            );
          })}
        </div>

        <section className="nv-card-light mt-6 rounded-2xl p-6">
          <h2 className="text-base font-bold text-slate-900">Zero AI Processing on Vault Items</h2>
          <p className="mt-2 text-sm leading-relaxed text-slate-600">
            Encrypted Vault items and sensitive text are strictly excluded from on-device
            Text Polish, tagging, categorization, smart titles, and inspection helpers.
          </p>

          <h2 className="mt-6 text-base font-bold text-slate-900">Zero Accessibility Permissions</h2>
          <p className="mt-2 text-sm leading-relaxed text-slate-600">
            Global shortcuts (including{" "}
            <code className="rounded bg-slate-100 px-1.5 py-0.5 font-mono text-xs">⌘⇧P</code> for
            Text Polish) use Carbon{" "}
            <code className="rounded bg-slate-100 px-1.5 py-0.5 font-mono text-xs">RegisterEventHotKey</code>{" "}
            only. NotchVault does not request Accessibility, Input Monitoring, or synthetic keystroke permissions.
          </p>

          <h2 className="mt-6 text-base font-bold text-slate-900">Verified In-App Updates</h2>
          <p className="mt-2 text-sm leading-relaxed text-slate-600">
            Optional update checks use HTTPS read-only requests restricted to official GitHub
            Release hosts (toggleable in About). Before installing, NotchVault verifies the
            archive&apos;s SHA-256 checksum against{" "}
            <code className="rounded bg-slate-100 px-1.5 py-0.5 font-mono text-xs">
              SHA256SUMS.txt
            </code>
            , checks bundle identifier and version, and validates the code signature.
          </p>

          <h2 className="mt-6 text-base font-bold text-slate-900">Supported Versions</h2>
          <p className="mt-1 font-mono text-sm text-slate-700">{supportedSeries} — Actively Supported</p>

          <h2 className="mt-6 text-base font-bold text-slate-900">Reporting a Vulnerability</h2>
          <p className="mt-2 text-sm leading-relaxed text-slate-600">
            Please avoid opening public issues with exploit details. Contact the maintainer
            privately via the{" "}
            <Link href="/#contact" className="font-semibold text-[#2563EB] hover:underline">
              contact form
            </Link>
            ,{" "}
            <a href={CREATOR_URL} target="_blank" rel="noopener noreferrer" className="font-semibold text-[#2563EB] hover:underline">
              sunnysahsi.com
            </a>{" "}
            or{" "}
            <a href={REPO_URL} target="_blank" rel="noopener noreferrer" className="font-semibold text-[#2563EB] hover:underline">
              GitHub Repository
            </a>
            .
          </p>
        </section>
      </div>
    </div>
  );
}
