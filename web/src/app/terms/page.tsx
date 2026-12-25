import type { Metadata } from "next";
import Link from "next/link";
import { ArrowLeft, Scale, ShieldCheck, Laptop, FileCode2 } from "lucide-react";
import { REPO_URL, CREATOR_NAME, CREATOR_URL } from "@/lib/data";

export const metadata: Metadata = {
  title: "Terms & License",
  description:
    "Terms of use and MIT open-source license for NotchVault, a local-first macOS clipboard manager and encrypted secrets vault.",
  alternates: { canonical: "/terms" },
};

export default function TermsPage() {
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
          Terms &amp; License
        </h1>
        <p className="mt-3 max-w-2xl text-base text-slate-600">
          NotchVault is free, open-source macOS software released under the MIT License.
        </p>

        <div className="mt-10 grid gap-4 sm:grid-cols-2">
          <article className="nv-card-light rounded-2xl p-6">
            <span className="mb-4 inline-flex h-10 w-10 items-center justify-center rounded-xl bg-[#2563EB]/12 text-[#2563EB]">
              <Scale size={20} aria-hidden="true" />
            </span>
            <h2 className="text-base font-bold text-slate-900">MIT License</h2>
            <p className="mt-2 text-sm leading-relaxed text-slate-600">
              You may use, copy, modify, merge, publish, and distribute NotchVault under the{" "}
              <a
                href={`${REPO_URL}/blob/main/LICENSE`}
                target="_blank"
                rel="noopener noreferrer"
                className="font-semibold text-[#2563EB] hover:underline"
              >
                MIT License
              </a>
              , provided the copyright notice and permission notice remain included.
            </p>
          </article>

          <article className="nv-card-light rounded-2xl p-6">
            <span className="mb-4 inline-flex h-10 w-10 items-center justify-center rounded-xl bg-[#10B981]/14 text-[#059669]">
              <ShieldCheck size={20} aria-hidden="true" />
            </span>
            <h2 className="text-base font-bold text-slate-900">Local Responsibility &amp; Privacy</h2>
            <p className="mt-2 text-sm leading-relaxed text-slate-600">
              All clipboard history and encrypted secrets stay on your Mac under your user account.
              See the{" "}
              <Link href="/privacy" className="font-semibold text-[#2563EB] hover:underline">
                Privacy Policy
              </Link>{" "}
              for storage and exclusion details.
            </p>
          </article>

          <article className="nv-card-light rounded-2xl p-6">
            <span className="mb-4 inline-flex h-10 w-10 items-center justify-center rounded-xl bg-amber-500/14 text-amber-600">
              <Laptop size={20} aria-hidden="true" />
            </span>
            <h2 className="text-base font-bold text-slate-900">As-Is &amp; Ad-Hoc Distribution</h2>
            <p className="mt-2 text-sm leading-relaxed text-slate-600">
              Software is provided &ldquo;as is&rdquo;, without warranty of any kind. Prebuilt DMG
              and ZIP releases are ad-hoc signed rather than Apple-notarized; verify SHA-256
              checksums on{" "}
              <a
                href={`${REPO_URL}/releases`}
                target="_blank"
                rel="noopener noreferrer"
                className="font-semibold text-[#2563EB] hover:underline"
              >
                GitHub Releases
              </a>{" "}
              before installing.
            </p>
          </article>

          <article className="nv-card-light rounded-2xl p-6">
            <span className="mb-4 inline-flex h-10 w-10 items-center justify-center rounded-xl bg-[#7C3AED]/14 text-[#6D28D9]">
              <FileCode2 size={20} aria-hidden="true" />
            </span>
            <h2 className="text-base font-bold text-slate-900">Frameworks &amp; Trademarks</h2>
            <p className="mt-2 text-sm leading-relaxed text-slate-600">
              Built strictly on Apple system frameworks with zero third-party packages. Provider
              names and marks shown in the Vault belong to their respective owners and are used only
              for local visual identification.
            </p>
          </article>
        </div>

        <section className="nv-card-light mt-6 rounded-2xl p-6">
          <h2 className="text-base font-bold text-slate-900">MIT License Text</h2>
          <pre className="mt-3 overflow-x-auto whitespace-pre-wrap break-words rounded-xl border border-slate-200 bg-[#F8FAFE] p-4 font-mono text-xs leading-relaxed text-slate-700">
{`Copyright (c) 2026 ${CREATOR_NAME} (${CREATOR_URL})

Permission is hereby granted, free of charge, to any person obtaining a copy of this software and associated documentation files (the "Software"), to deal in the Software without restriction, including without limitation the rights to use, copy, modify, merge, publish, distribute, sublicense, and/or sell copies of the Software, and to permit persons to whom the Software is furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY, FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM, OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE SOFTWARE.`}
          </pre>
        </section>
      </div>
    </div>
  );
}
