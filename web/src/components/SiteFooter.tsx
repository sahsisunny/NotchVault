import Link from "next/link";
import Image from "next/image";
import { ArrowUpRight, ShieldCheck } from "lucide-react";
import { CREATOR_NAME, CREATOR_URL, REPO_URL } from "@/lib/data";
import { getLatestRelease } from "@/lib/github-release";
import { FooterWordmark } from "./FooterWordmark";

export async function SiteFooter() {
  const release = await getLatestRelease();

  const productLinks = [
    { href: "/#videos", label: "Demos" },
    { href: "/#motion", label: "Notch FX" },
    { href: "/#vault", label: "Vault" },
    { href: "/#inspector", label: "Inspector" },
    { href: "/#workspace", label: "Workspace" },
    { href: "/#download", label: "Download" },
  ];

  const resourceLinks = [
    { href: "/security", label: "Security" },
    { href: "/privacy", label: "Privacy Policy" },
    { href: "/terms", label: "Terms & License" },
    { href: "/changelog", label: "Changelog" },
    { href: "/#contact", label: "Contact" },
  ];

  const projectLinks = [
    { href: REPO_URL, label: "GitHub" },
    { href: `${REPO_URL}/releases`, label: "Releases" },
    { href: `${REPO_URL}/blob/main/LICENSE`, label: "MIT License" },
    { href: CREATOR_URL, label: CREATOR_NAME },
  ];

  return (
    <footer className="relative overflow-hidden border-t border-slate-200/90 bg-white text-slate-600">
      {/* Subtle royal-blue top glow matching Porcelain aesthetic */}
      <div
        aria-hidden="true"
        className="pointer-events-none absolute inset-x-0 top-0 h-px bg-gradient-to-r from-transparent via-[#2563EB]/30 to-transparent"
      />
      <div
        aria-hidden="true"
        className="pointer-events-none absolute -top-28 left-1/2 h-56 w-full max-w-[760px] -translate-x-1/2 rounded-full bg-[#2563EB]/[0.05] blur-3xl"
      />

      <div className="relative mx-auto max-w-6xl px-4 pt-14 sm:px-6 lg:px-8 lg:pt-16">
        {/* Top Brand + Multi-Column Navigation Grid */}
        <div className="grid gap-10 lg:grid-cols-12 lg:gap-8">
          <div className="lg:col-span-5">
            <Link href="/" className="inline-flex items-center gap-3.5 group">
              <Image
                src="/images/notchvault-icon-256.webp"
                alt=""
                width={46}
                height={46}
                className="h-11 w-11 rounded-xl shadow-sm transition-transform duration-200 group-hover:scale-105"
              />
              <div>
                <div className="flex items-center gap-2 text-lg font-extrabold tracking-tight text-slate-900">
                  <span>NotchVault</span>
                  <span className="rounded-full border border-slate-200/80 bg-slate-100 px-2 py-0.5 font-mono text-[10.5px] font-semibold text-slate-600">
                    {release.tagName}
                  </span>
                </div>
                <p className="text-xs font-medium text-slate-500">
                  Built by {CREATOR_NAME}
                </p>
              </div>
            </Link>

            <p className="mt-4 max-w-sm text-sm leading-relaxed text-slate-600">
              Local-first macOS clipboard manager and AES-256-GCM encrypted secrets
              vault built natively around the MacBook notch.
            </p>

            <div className="mt-5 flex flex-wrap items-center gap-2 text-[11px] font-semibold">
              <span className="inline-flex items-center gap-1.5 rounded-full border border-[#10B981]/25 bg-[#10B981]/10 px-2.5 py-1 text-[#047857]">
                <ShieldCheck size={12} aria-hidden="true" />
                100% Local · Zero Tracking
              </span>
            </div>
          </div>

          <div className="grid grid-cols-2 gap-8 sm:grid-cols-3 lg:col-span-7">
            <nav aria-label="Product">
              <h3 className="text-[11px] font-bold uppercase tracking-[0.12em] text-slate-900">
                Product
              </h3>
              <ul className="mt-3.5 space-y-2.5 text-[13.5px] font-medium">
                {productLinks.map((link) => (
                  <li key={link.href}>
                    <Link
                      href={link.href}
                      className="text-slate-600 transition-colors hover:text-[#2563EB]"
                    >
                      {link.label}
                    </Link>
                  </li>
                ))}
              </ul>
            </nav>

            <nav aria-label="Resources">
              <h3 className="text-[11px] font-bold uppercase tracking-[0.12em] text-slate-900">
                Resources
              </h3>
              <ul className="mt-3.5 space-y-2.5 text-[13.5px] font-medium">
                {resourceLinks.map((link) => (
                  <li key={link.href}>
                    <Link
                      href={link.href}
                      className="text-slate-600 transition-colors hover:text-[#2563EB]"
                    >
                      {link.label}
                    </Link>
                  </li>
                ))}
              </ul>
            </nav>

            <nav aria-label="Project" className="col-span-2 sm:col-span-1">
              <h3 className="text-[11px] font-bold uppercase tracking-[0.12em] text-slate-900">
                Project
              </h3>
              <ul className="mt-3.5 space-y-2.5 text-[13.5px] font-medium">
                {projectLinks.map((link) => (
                  <li key={link.href}>
                    <a
                      href={link.href}
                      target="_blank"
                      rel="noopener noreferrer"
                      className="inline-flex items-center gap-1 text-slate-600 transition-colors hover:text-[#2563EB]"
                    >
                      <span>{link.label}</span>
                      <ArrowUpRight size={12} className="text-slate-400" aria-hidden="true" />
                    </a>
                  </li>
                ))}
              </ul>
            </nav>
          </div>
        </div>

        {/* Bottom Metadata Row */}
        <div className="mt-12 flex flex-col gap-3 border-t border-slate-200/80 pt-6 text-xs text-slate-500 sm:flex-row sm:items-center sm:justify-between">
          <p>
            © 2026{" "}
            <a
              href={CREATOR_URL}
              target="_blank"
              rel="noopener noreferrer"
              className="font-semibold text-slate-700 transition-colors hover:text-[#2563EB]"
            >
              {CREATOR_NAME}
            </a>
            . Open source under the MIT License.
          </p>
          <p className="inline-flex items-center gap-2 font-mono text-[11px] text-slate-500">
            <span className="h-1.5 w-1.5 rounded-full bg-[#10B981]" aria-hidden="true" />
            <span>Your clipboard stays on your Mac</span>
          </p>
        </div>
      </div>

      {/* Oversized Architectural Display Wordmark with Shimmer, Scroll Rise & Hover Wave */}
      <FooterWordmark />
    </footer>
  );
}
