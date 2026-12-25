"use client";

import { useEffect, useState } from "react";
import { AnimatePresence, motion } from "framer-motion";
import {
  Check,
  Copy,
  EyeOff,
  Fingerprint,
  KeyRound,
  Lock,
  Pause,
  Play,
  ShieldCheck,
} from "lucide-react";
import {
  DEMO_VAULT_SECRETS,
  VAULT_BRANDS,
  detectVaultBrand,
} from "@/lib/data";
import { ProviderBadge } from "./ProviderBadge";

export function VaultSection() {
  const [selectedId, setSelectedId] = useState(DEMO_VAULT_SECRETS[0].id);
  const [authenticating, setAuthenticating] = useState(false);
  const [revealed, setRevealed] = useState(false);
  const [revealSeconds, setRevealSeconds] = useState(15);
  const [copyCountdown, setCopyCountdown] = useState<number | null>(null);
  const [customTitle, setCustomTitle] = useState("Anthropic Production Key");
  const [marqueePlaying, setMarqueePlaying] = useState(true);

  const selected =
    DEMO_VAULT_SECRETS.find((s) => s.id === selectedId) ?? DEMO_VAULT_SECRETS[0];
  const liveBrand = detectVaultBrand(customTitle);

  const handleSelectSecret = (id: string) => {
    setSelectedId(id);
    setRevealed(false);
    setAuthenticating(false);
    setRevealSeconds(15);
  };

  useEffect(() => {
    if (!revealed) return;
    const t = window.setInterval(() => {
      setRevealSeconds((s) => {
        if (s <= 1) {
          setRevealed(false);
          return 15;
        }
        return s - 1;
      });
    }, 1000);
    return () => window.clearInterval(t);
  }, [revealed]);

  useEffect(() => {
    if (copyCountdown === null) return;
    const t = window.setInterval(() => {
      setCopyCountdown((s) => {
        if (s === null || s <= 1) return null;
        return s - 1;
      });
    }, 1000);
    return () => window.clearInterval(t);
  }, [copyCountdown]);

  const handleTouchIDReveal = () => {
    if (revealed) {
      setRevealed(false);
      setRevealSeconds(15);
      return;
    }
    setAuthenticating(true);
    window.setTimeout(() => {
      setAuthenticating(false);
      setRevealed(true);
      setRevealSeconds(15);
    }, 780);
  };

  const handleCopy30s = () => {
    navigator.clipboard?.writeText(selected.plaintext).catch(() => {});
    setCopyCountdown(30);
  };

  const rowA = VAULT_BRANDS.slice(0, 20);
  const rowB = VAULT_BRANDS.slice(20);

  return (
    <section
      id="vault"
      className="bg-obsidian-stage scroll-mt-14 overflow-x-clip px-4 py-20 text-white sm:px-6 lg:px-8 lg:py-28"
    >
      <div className="mx-auto max-w-6xl">
        {/* Tight Section Heading */}
        <div className="scroll-reveal-band mx-auto mb-12 max-w-2xl text-center">
          <p className="mb-3 font-mono text-[11.5px] font-semibold uppercase tracking-[0.16em] text-[#34D399]">
            Secrets Vault
          </p>
          <h2 className="text-[clamp(2rem,4.4vw,3.3rem)] font-extrabold leading-[1.05] tracking-[-0.038em] text-white">
            Keys lock themselves.
          </h2>
          <p className="mt-3 text-base text-slate-400">
            Auto-detected. AES-256-GCM. Keychain-backed. Zero AI access.
          </p>

          <div className="mt-5 flex flex-wrap items-center justify-center gap-2">
            {[
              "AES-256-GCM",
              "kSecAttrAccessibleWhenUnlockedThisDeviceOnly",
              "Touch ID reveal",
              "30s auto-clear",
            ].map((pill) => (
              <span
                key={pill}
                className="rounded-full border border-[#10B981]/30 bg-[#10B981]/10 px-3 py-1 font-mono text-[10.5px] font-medium text-[#6EE7B7]"
              >
                {pill}
              </span>
            ))}
          </div>
        </div>

        {/* Interactive Vault Workspace Replica */}
        <div className="nv-card-dark mx-auto grid max-w-5xl grid-cols-1 overflow-hidden rounded-[26px] lg:grid-cols-[310px_minmax(0,1fr)]">
          {/* Left Secret List */}
          <div className="min-w-0 border-b border-white/10 bg-[#101520] p-4 lg:border-b-0 lg:border-r">
            <div className="mb-3 flex items-center justify-between px-1">
              <span className="inline-flex items-center gap-1.5 text-xs font-bold text-white">
                <Lock size={12} className="text-[#10B981]" aria-hidden="true" />
                Encrypted Vault
              </span>
              <span className="rounded-full bg-white/10 px-2 py-0.5 font-mono text-[10px] text-slate-300">
                {DEMO_VAULT_SECRETS.length}
              </span>
            </div>

            <div className="space-y-1.5">
              {DEMO_VAULT_SECRETS.map((sec) => {
                const active = sec.id === selected.id;
                return (
                  <button
                    key={sec.id}
                    type="button"
                    onClick={() => handleSelectSecret(sec.id)}
                    className={`flex w-full items-center gap-3 rounded-xl border p-2.5 text-left transition-all ${
                      active
                        ? "border-[#10B981]/50 bg-[#10B981]/12 shadow-inner"
                        : "border-transparent bg-white/[0.03] hover:border-white/10 hover:bg-white/[0.06]"
                    }`}
                  >
                    <ProviderBadge query={sec.title} size={34} />
                    <div className="min-w-0 flex-1">
                      <div className="truncate text-[12px] font-semibold text-white">
                        {sec.title}
                      </div>
                      <div className="truncate font-mono text-[10px] text-[#34D399]">
                        {sec.masked}
                      </div>
                    </div>
                  </button>
                );
              })}
            </div>
          </div>

          {/* Right Vault Inspector */}
          <div className="flex flex-col justify-between gap-6 p-5 sm:p-7">
            <div>
              {/* Header */}
              <div className="flex flex-wrap items-start justify-between gap-4">
                <div className="flex items-center gap-3.5">
                  <ProviderBadge query={selected.title} size={46} />
                  <div>
                    <h3 className="text-lg font-bold text-white">{selected.title}</h3>
                    <p className="text-xs text-slate-400">
                      {selected.app} · {selected.time} · {selected.tag}
                    </p>
                  </div>
                </div>

                {/* Action Toolbar */}
                <div className="flex flex-wrap items-center gap-2">
                  <button
                    type="button"
                    onClick={handleCopy30s}
                    className="inline-flex h-9 items-center gap-1.5 rounded-lg bg-[#2563EB] px-3.5 text-xs font-semibold text-white shadow-sm shadow-blue-600/30 transition-colors hover:bg-[#1D4ED8]"
                  >
                    {copyCountdown !== null ? (
                      <>
                        <Check size={13} aria-hidden="true" />
                        <span>Auto-clear {copyCountdown}s</span>
                      </>
                    ) : (
                      <>
                        <Copy size={13} aria-hidden="true" />
                        <span>Copy (30s)</span>
                      </>
                    )}
                  </button>

                  <button
                    type="button"
                    onClick={handleTouchIDReveal}
                    className={`inline-flex h-9 items-center gap-1.5 rounded-lg border px-3.5 text-xs font-semibold transition-colors ${
                      revealed
                        ? "border-[#10B981]/60 bg-[#10B981]/15 text-[#6EE7B7]"
                        : "border-white/15 bg-white/[0.06] text-white hover:border-white/30"
                    }`}
                  >
                    {revealed ? (
                      <>
                        <EyeOff size={13} aria-hidden="true" />
                        <span>Hide ({revealSeconds}s)</span>
                      </>
                    ) : (
                      <>
                        <Fingerprint size={14} aria-hidden="true" />
                        <span>Reveal (Touch ID)</span>
                      </>
                    )}
                  </button>
                </div>
              </div>

              {/* Masked / Revealed Secret Card */}
              <div className="mt-5 overflow-hidden rounded-2xl border border-white/10 bg-[#0A0E17] p-5">
                <div className="mb-3 flex flex-wrap items-center gap-2">
                  <span className="inline-flex items-center gap-1 rounded-full bg-[#10B981]/15 px-2.5 py-0.5 text-[10.5px] font-semibold text-[#34D399]">
                    <KeyRound size={10} aria-hidden="true" />
                    {selected.tag}
                  </span>
                  <span className="inline-flex items-center gap-1 rounded-full bg-white/[0.07] px-2.5 py-0.5 text-[10.5px] font-medium text-slate-300">
                    <ShieldCheck size={10} aria-hidden="true" />
                    AES-256-GCM · Keychain
                  </span>
                </div>

                <div className="relative flex min-h-[54px] items-center rounded-xl border border-white/10 bg-black/40 px-4 py-3 font-mono text-sm sm:text-[15px]">
                  <AnimatePresence mode="wait">
                    {authenticating ? (
                      <motion.div
                        key="auth"
                        initial={{ opacity: 0 }}
                        animate={{ opacity: 1 }}
                        exit={{ opacity: 0 }}
                        className="flex items-center gap-3 text-[#34D399]"
                      >
                        <span className="relative inline-flex h-7 w-7 items-center justify-center">
                          <span className="touch-pulse-ring absolute inset-0 rounded-full border border-[#10B981]" />
                          <Fingerprint size={18} aria-hidden="true" />
                        </span>
                        <span className="text-xs font-semibold">
                          Verifying Touch ID…
                        </span>
                      </motion.div>
                    ) : revealed ? (
                      <motion.span
                        key="plain"
                        initial={{ opacity: 0, filter: "blur(6px)" }}
                        animate={{ opacity: 1, filter: "blur(0px)" }}
                        exit={{ opacity: 0, filter: "blur(6px)" }}
                        className="break-all text-white"
                      >
                        {selected.plaintext}
                      </motion.span>
                    ) : (
                      <motion.span
                        key="masked"
                        initial={{ opacity: 0 }}
                        animate={{ opacity: 1 }}
                        exit={{ opacity: 0 }}
                        className="tracking-wider text-slate-400"
                      >
                        {selected.masked}
                      </motion.span>
                    )}
                  </AnimatePresence>
                </div>

                {/* Live 15s auto-hide bar */}
                {revealed && (
                  <div className="mt-3 h-1 overflow-hidden rounded-full bg-white/10">
                    <motion.div
                      initial={{ scaleX: 1 }}
                      animate={{ scaleX: 0 }}
                      transition={{ duration: 15, ease: "linear" }}
                      style={{ transformOrigin: "left center" }}
                      className="h-full bg-[#10B981]"
                    />
                  </div>
                )}

                <p className="mt-2.5 text-[11px] text-slate-500">
                  {revealed
                    ? `Demo key revealed — auto-masks in ${revealSeconds}s.`
                    : "Excluded from AI tagging, categorization, and external requests."}
                </p>
              </div>
            </div>

            {/* Live Provider Brand Icon Auto-Detector */}
            <div className="rounded-2xl border border-white/10 bg-white/[0.03] p-4">
              <div className="flex flex-col gap-3 sm:flex-row sm:items-center">
                <motion.div
                  key={liveBrand.name}
                  initial={{ scale: 0.72, rotate: -8 }}
                  animate={{ scale: 1, rotate: 0 }}
                  transition={{ type: "spring", stiffness: 360, damping: 20 }}
                >
                  <ProviderBadge brand={liveBrand} size={44} />
                </motion.div>
                <div className="flex-1">
                  <label
                    htmlFor="vault-provider-input"
                    className="mb-1 block text-[10.5px] font-semibold uppercase tracking-[0.1em] text-slate-400"
                  >
                    Try live brand detection · Detected: <span className="text-[#34D399]">{liveBrand.name}</span>
                  </label>
                  <input
                    id="vault-provider-input"
                    type="text"
                    value={customTitle}
                    onChange={(e) => setCustomTitle(e.target.value)}
                    placeholder="Type Stripe, OpenAI, AWS, Supabase, GitHub…"
                    className="w-full rounded-lg border border-white/15 bg-[#0A0E17] px-3 py-2 text-xs font-medium text-white placeholder:text-slate-500 focus:border-[#10B981]"
                  />
                </div>
              </div>
              <div className="mt-2.5 flex flex-wrap gap-1.5">
                {["Stripe Prod Key", "OpenAI sk-proj", "Supabase DB", "AWS AKIA", "Vercel Token", "Slack xoxb"].map(
                  (preset) => (
                    <button
                      key={preset}
                      type="button"
                      onClick={() => setCustomTitle(preset)}
                      className="rounded-full border border-white/10 bg-white/[0.04] px-2.5 py-0.5 text-[10.5px] text-slate-300 transition-colors hover:border-[#10B981]/50 hover:text-white"
                    >
                      {preset}
                    </button>
                  )
                )}
              </div>
            </div>
          </div>
        </div>

        {/* 40+ Auto-Detected Brand Icons Dual Marquee */}
        <div className="mt-14">
          <div className="mb-4 flex items-center justify-between px-1">
            <span className="font-mono text-[11px] font-semibold uppercase tracking-[0.14em] text-slate-400">
              40+ Recognized Provider Icons
            </span>
            <button
              type="button"
              onClick={() => setMarqueePlaying((v) => !v)}
              className="inline-flex items-center gap-1.5 rounded-full border border-white/15 bg-white/5 px-3 py-1 text-[11px] font-medium text-slate-300 hover:border-white/30 hover:text-white"
            >
              {marqueePlaying ? (
                <>
                  <Pause size={11} aria-hidden="true" />
                  Pause
                </>
              ) : (
                <>
                  <Play size={11} aria-hidden="true" />
                  Play
                </>
              )}
            </button>
          </div>

          <div className="marquee-fade-x space-y-3 overflow-hidden">
            <div className="marquee-track flex gap-3" data-paused={marqueePlaying ? "false" : "true"}>
              {[...rowA, ...rowA].map((b, i) => (
                <div
                  key={`a-${b.name}-${i}`}
                  className="inline-flex shrink-0 items-center gap-2.5 rounded-xl border border-white/10 bg-white/[0.04] px-3 py-2"
                >
                  <ProviderBadge brand={b} size={26} />
                  <span className="text-xs font-medium text-slate-200">{b.name}</span>
                </div>
              ))}
            </div>
            <div className="marquee-track marquee-track-rev flex gap-3" data-paused={marqueePlaying ? "false" : "true"}>
              {[...rowB, ...rowB].map((b, i) => (
                <div
                  key={`b-${b.name}-${i}`}
                  className="inline-flex shrink-0 items-center gap-2.5 rounded-xl border border-white/10 bg-white/[0.04] px-3 py-2"
                >
                  <ProviderBadge brand={b} size={26} />
                  <span className="text-xs font-medium text-slate-200">{b.name}</span>
                </div>
              ))}
            </div>
          </div>
        </div>
      </div>
    </section>
  );
}
