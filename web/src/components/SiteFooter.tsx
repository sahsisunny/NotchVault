import Link from "next/link";
import Image from "next/image";
import { CREATOR_NAME, CREATOR_URL, REPO_URL } from "@/lib/data";
import { getLatestRelease } from "@/lib/github-release";

export async function SiteFooter() {
  const release = await getLatestRelease();
  return (
    <footer className="border-t border-slate-200/90 bg-white px-4 py-10 text-sm text-slate-600 sm:px-6 lg:px-8">
      <div className="mx-auto flex max-w-6xl flex-col gap-8 md:flex-row md:items-center md:justify-between">
        <div className="flex items-center gap-3.5">
          <Image
            src="/images/notchvault-icon-256.webp"
            alt=""
            width={40}
            height={40}
            className="h-10 w-10 rounded-xl shadow-sm"
          />
          <div>
            <div className="flex items-center gap-2 font-bold text-slate-900">
              <span>NotchVault</span>
              <span className="rounded-full bg-slate-100 px-2 py-0.5 font-mono text-[10.5px] font-semibold text-slate-600">
                {release.tagName}
              </span>
            </div>
            <p className="text-xs text-slate-500">
              Built by{" "}
              <a
                href={CREATOR_URL}
                target="_blank"
                rel="noopener noreferrer"
                className="font-semibold text-slate-700 hover:text-[#2563EB]"
              >
                {CREATOR_NAME}
              </a>{" "}
              · MIT License · Zero tracking
            </p>
          </div>
        </div>

        <nav aria-label="Footer" className="flex flex-wrap items-center gap-x-6 gap-y-2 text-[13px] font-medium">
          <Link href="/#videos" className="hover:text-[#2563EB]">
            Demos
          </Link>
          <Link href="/#motion" className="hover:text-[#2563EB]">
            Notch FX
          </Link>
          <Link href="/#vault" className="hover:text-[#2563EB]">
            Vault
          </Link>
          <Link href="/#inspector" className="hover:text-[#2563EB]">
            Inspector
          </Link>
          <Link href="/security" className="hover:text-[#2563EB]">
            Security
          </Link>
          <Link href="/privacy" className="hover:text-[#2563EB]">
            Privacy
          </Link>
          <Link href="/terms" className="hover:text-[#2563EB]">
            Terms
          </Link>
          <Link href="/changelog" className="hover:text-[#2563EB]">
            Changelog
          </Link>
          <a
            href={REPO_URL}
            target="_blank"
            rel="noopener noreferrer"
            className="font-semibold text-slate-900 hover:text-[#2563EB]"
          >
            GitHub
          </a>
        </nav>
      </div>
    </footer>
  );
}
