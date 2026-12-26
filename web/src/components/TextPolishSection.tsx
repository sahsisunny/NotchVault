"use client";

import { useEffect, useRef, useState } from "react";
import { AnimatePresence, motion } from "framer-motion";
import {
  Check,
  ChevronDown,
  Globe,
  Loader2,
  RotateCcw,
  ShieldCheck,
  Sparkles,
  X,
} from "lucide-react";
import {
  POLISH_DEMO_SAMPLES,
  POLISH_LANGUAGES,
  type PolishLanguageDef,
} from "@/lib/data";

type DemoPhase = "idle" | "working" | "ready" | "applied";

const DEFAULT_DEMO_LANGS = POLISH_LANGUAGES.filter((l) =>
  ["system", "en-in", "en-us", "en-gb", "en-au", "hi-en", "hi"].includes(l.id)
);

export function TextPolishSection() {
  const [sampleId, setSampleId] = useState(POLISH_DEMO_SAMPLES[0].id);
  const [langId, setLangId] = useState("system");
  const [phase, setPhase] = useState<DemoPhase>("ready");
  const [dropdownOpen, setDropdownOpen] = useState(false);
  const timerRef = useRef<number | null>(null);
  const menuRef = useRef<HTMLDivElement | null>(null);

  const sample =
    POLISH_DEMO_SAMPLES.find((s) => s.id === sampleId) ?? POLISH_DEMO_SAMPLES[0];
  const selectedLang: PolishLanguageDef =
    POLISH_LANGUAGES.find((l) => l.id === langId) ?? POLISH_LANGUAGES[0];
  const polishedText =
    sample.outputs[langId] ?? sample.outputs["en-in"] ?? sample.original;
  const clipboardText = phase === "applied" ? polishedText : sample.original;

  useEffect(() => {
    const onOutside = (e: MouseEvent) => {
      if (menuRef.current && !menuRef.current.contains(e.target as Node)) {
        setDropdownOpen(false);
      }
    };
    document.addEventListener("mousedown", onOutside);
    return () => document.removeEventListener("mousedown", onOutside);
  }, []);

  useEffect(() => {
    return () => {
      if (timerRef.current) window.clearTimeout(timerRef.current);
    };
  }, []);

  const runPolish = (nextPhase: "ready" | "applied") => {
    if (timerRef.current) window.clearTimeout(timerRef.current);
    setPhase("working");
    timerRef.current = window.setTimeout(() => {
      setPhase(nextPhase);
    }, 680);
  };

  const selectSample = (id: string) => {
    setSampleId(id);
    runPolish("ready");
  };

  const selectLanguage = (id: string) => {
    setLangId(id);
    setDropdownOpen(false);
    if (sample.outputs[id]) {
      runPolish("ready");
    } else {
      setPhase("ready");
    }
  };

  const activeDisplayName =
    selectedLang.id === "system" ? "Indian English" : selectedLang.name;

  return (
    <section
      id="polish"
      className="bg-studio-dark scroll-mt-14 overflow-x-clip px-4 py-20 text-white sm:px-6 lg:px-8 lg:py-28"
    >
      <div className="mx-auto max-w-6xl">
        {/* Section Heading */}
        <div className="scroll-reveal-band mx-auto mb-12 max-w-2xl text-center">
          <p className="mb-3 font-mono text-[11.5px] font-semibold uppercase tracking-[0.16em] text-[#A78BFA]">
            On-Device Text Polish
          </p>
          <h2 className="text-[clamp(2rem,4.4vw,3.3rem)] font-extrabold leading-[1.05] tracking-[-0.038em] text-white">
            Rough draft in. Polite message out.
          </h2>
          <p className="mt-3 text-base text-slate-400">
            Powered by Apple Intelligence. Proper capitalisation, zero em-dashes,
            zero added emojis, zero cloud uploads.
          </p>
        </div>

        {/* Interactive Demo Card */}
        <div className="nv-ai-border-dark mx-auto max-w-4xl rounded-[26px] p-5 sm:p-7">
          {/* Top Controls: Sample Pills + Custom Language Dropdown */}
          <div className="flex flex-wrap items-center justify-between gap-3">
            <div
              role="tablist"
              aria-label="Sample chat apps"
              className="inline-flex items-center gap-1 rounded-full border border-white/10 bg-white/[0.04] p-1"
            >
              {POLISH_DEMO_SAMPLES.map((s) => {
                const active = s.id === sample.id;
                return (
                  <button
                    key={s.id}
                    role="tab"
                    type="button"
                    aria-selected={active}
                    onClick={() => selectSample(s.id)}
                    className={`rounded-full px-3 py-1 text-xs font-semibold transition-colors ${
                      active
                        ? "bg-[#7C3AED] text-white shadow-sm shadow-violet-600/30"
                        : "text-slate-300 hover:text-white"
                    }`}
                  >
                    {s.label}
                  </button>
                );
              })}
            </div>

            {/* Custom Language Dropdown (mirrors real Settings popover) */}
            <div ref={menuRef} className="relative">
              <button
                type="button"
                aria-expanded={dropdownOpen}
                onClick={() => setDropdownOpen((v) => !v)}
                className={`inline-flex h-8 items-center gap-2 rounded-lg border px-2.5 text-xs font-medium text-white transition-colors ${
                  dropdownOpen
                    ? "border-[#7C3AED] bg-white/10"
                    : "border-white/12 bg-white/[0.06] hover:border-white/25"
                }`}
              >
                {selectedLang.id === "system" ? (
                  <Sparkles size={12} className="text-[#A78BFA]" aria-hidden="true" />
                ) : (
                  <Globe size={12} className="text-[#A78BFA]" aria-hidden="true" />
                )}
                <span>{activeDisplayName}</span>
                <span className="rounded-full bg-[#7C3AED]/25 px-1.5 py-0.5 font-mono text-[9.5px] font-semibold text-[#C4B5FD]">
                  {selectedLang.code}
                </span>
                <ChevronDown size={12} className="text-slate-400" aria-hidden="true" />
              </button>

              <AnimatePresence>
                {dropdownOpen && (
                  <motion.div
                    initial={{ opacity: 0, y: 6, scale: 0.98 }}
                    animate={{ opacity: 1, y: 0, scale: 1 }}
                    exit={{ opacity: 0, y: 4, scale: 0.98 }}
                    transition={{ duration: 0.14 }}
                    className="absolute right-0 top-10 z-20 w-64 overflow-hidden rounded-xl border border-white/12 bg-[#141924] p-1.5 shadow-2xl"
                  >
                    <div className="px-2.5 pb-1.5 pt-1 text-[10px] font-semibold uppercase tracking-wider text-slate-400">
                      Preview Language
                    </div>
                    {DEFAULT_DEMO_LANGS.map((lang) => {
                      const active = lang.id === langId;
                      return (
                        <button
                          key={lang.id}
                          type="button"
                          onClick={() => selectLanguage(lang.id)}
                          className={`flex w-full items-center gap-2 rounded-lg px-2.5 py-1.5 text-left text-xs transition-colors ${
                            active
                              ? "bg-[#7C3AED]/20 text-white"
                              : "text-slate-200 hover:bg-white/[0.06]"
                          }`}
                        >
                          <span className="truncate font-medium">
                            {lang.id === "system" ? "System · Indian English" : lang.name}
                          </span>
                          {lang.beta && (
                            <span className="rounded-full bg-amber-500/20 px-1.5 py-0.5 text-[9px] font-semibold text-amber-300">
                              Beta
                            </span>
                          )}
                          <span className="ml-auto font-mono text-[9.5px] text-slate-400">
                            {lang.code}
                          </span>
                        </button>
                      );
                    })}
                  </motion.div>
                )}
              </AnimatePresence>
            </div>
          </div>

          {/* Live Notch Banner Replica */}
          <div className="mt-6 rounded-2xl border border-white/10 bg-black/90 p-4 shadow-[0_24px_56px_-18px_rgba(0,0,0,0.85)]">
            <AnimatePresence mode="wait">
              <motion.div
                key={phase}
                initial={{ opacity: 0, y: 4 }}
                animate={{ opacity: 1, y: 0 }}
                exit={{ opacity: 0, y: -4 }}
                transition={{ duration: 0.16 }}
                className="flex flex-wrap items-center gap-3.5"
              >
                <span className="inline-flex h-8 w-8 shrink-0 items-center justify-center rounded-full bg-white/[0.06]">
                  {phase === "working" ? (
                    <Loader2 size={16} className="animate-spin text-[#A78BFA]" aria-hidden="true" />
                  ) : phase === "applied" ? (
                    <Check size={16} className="text-[#34D399]" aria-hidden="true" />
                  ) : (
                    <Sparkles size={15} className="text-[#A78BFA]" aria-hidden="true" />
                  )}
                </span>

                <div className="min-w-0 flex-1">
                  <div
                    className={`text-xs font-semibold ${
                      phase === "applied" ? "text-[#34D399]" : "text-[#C4B5FD]"
                    }`}
                  >
                    {phase === "working"
                      ? `Polishing (${selectedLang.code})…`
                      : phase === "applied"
                        ? `Polished · ${selectedLang.code} (copied)`
                        : phase === "idle"
                          ? "Suggest on Copy paused"
                          : `Polish ready · ${selectedLang.code}`}
                  </div>
                  <p className="mt-0.5 text-sm leading-snug text-white/90">
                    {phase === "working"
                      ? "Rewriting politely with on-device Apple Intelligence"
                      : phase === "idle"
                        ? "Press ⌘⇧P or click Suggest on Copy to run again."
                        : polishedText}
                  </p>
                </div>

                <div className="flex items-center gap-2">
                  {phase === "ready" && (
                    <button
                      type="button"
                      onClick={() => setPhase("applied")}
                      className="rounded-full bg-[#7C3AED] px-3.5 py-1.5 text-xs font-semibold text-white transition-colors hover:bg-[#6D28D9]"
                    >
                      Use &amp; Copy
                    </button>
                  )}
                  {phase === "applied" && (
                    <button
                      type="button"
                      onClick={() => setPhase("ready")}
                      className="inline-flex items-center gap-1 rounded-full bg-white/15 px-3 py-1.5 text-xs font-semibold text-white hover:bg-white/25"
                    >
                      <RotateCcw size={11} aria-hidden="true" />
                      Undo
                    </button>
                  )}
                  {phase !== "idle" && (
                    <button
                      type="button"
                      aria-label="Dismiss banner preview"
                      onClick={() => setPhase("idle")}
                      className="inline-flex h-7 w-7 items-center justify-center rounded-full bg-white/10 text-slate-300 hover:bg-white/20 hover:text-white"
                    >
                      <X size={12} aria-hidden="true" />
                    </button>
                  )}
                </div>
              </motion.div>
            </AnimatePresence>
          </div>

          {/* Original vs Active Clipboard Comparison */}
          <div className="mt-4 grid gap-3 sm:grid-cols-2">
            <div className="rounded-xl border border-white/10 bg-white/[0.03] p-4">
              <div className="mb-1.5 flex items-center justify-between text-[10.5px] font-semibold uppercase tracking-wider text-slate-400">
                <span>Copied from {sample.app}</span>
                <span className="font-mono text-slate-500">Original</span>
              </div>
              <p className="text-sm leading-relaxed text-slate-300">{sample.original}</p>
            </div>

            <div className="rounded-xl border border-white/10 bg-white/[0.03] p-4">
              <div className="mb-1.5 flex items-center justify-between text-[10.5px] font-semibold uppercase tracking-wider text-slate-400">
                <span>Your macOS Clipboard</span>
                <span
                  className={`rounded-full px-2 py-0.5 font-mono text-[9.5px] font-bold ${
                    phase === "applied"
                      ? "bg-[#10B981]/20 text-[#34D399]"
                      : "bg-white/10 text-slate-300"
                  }`}
                >
                  {phase === "applied" ? "POLISHED" : "UNTOUCHED"}
                </span>
              </div>
              <p className="text-sm leading-relaxed text-white">{clipboardText}</p>
            </div>
          </div>

          {/* Trigger Buttons */}
          <div className="mt-4 flex flex-wrap items-center justify-between gap-3">
            <div className="flex flex-wrap gap-2">
              <button
                type="button"
                onClick={() => runPolish("ready")}
                className="rounded-full border border-white/15 bg-white/[0.06] px-3.5 py-1.5 text-xs font-semibold text-white hover:border-[#A78BFA]/60 hover:bg-[#7C3AED]/20"
              >
                Simulate Copy
              </button>
              <button
                type="button"
                onClick={() => runPolish("applied")}
                className="inline-flex items-center gap-1.5 rounded-full bg-[#2563EB] px-3.5 py-1.5 text-xs font-semibold text-white hover:bg-[#1D4ED8]"
              >
                <span>Run</span>
                <kbd className="rounded bg-white/20 px-1.5 py-0.5 font-mono text-[10px]">⌘⇧P</kbd>
              </button>
            </div>

            <span className="inline-flex items-center gap-1.5 text-xs text-slate-400">
              <ShieldCheck size={14} className="text-[#34D399]" aria-hidden="true" />
              No Accessibility permission needed
            </span>
          </div>
        </div>

        {/* Supported Languages Summary */}
        <div className="mx-auto mt-8 max-w-4xl">
          <div className="mb-3 flex flex-wrap items-center justify-between gap-2 px-1">
            <span className="font-mono text-[11px] font-semibold uppercase tracking-[0.14em] text-slate-400">
              System-First · 19 Apple Intelligence Languages + Hindi &amp; Hinglish (Beta)
            </span>
            <span className="text-[11px] text-slate-500">
              Skips code, URLs, short text &amp; Vault secrets
            </span>
          </div>
          <div className="flex flex-wrap gap-1.5">
            {POLISH_LANGUAGES.filter((l) => l.id !== "system").map((lang) => (
              <span
                key={lang.id}
                className="inline-flex items-center gap-1.5 rounded-full border border-white/10 bg-white/[0.04] px-2.5 py-1 text-[11px] font-medium text-slate-200"
              >
                <span>{lang.name}</span>
                {lang.beta && (
                  <span className="rounded-full bg-amber-500/20 px-1.5 py-0.5 text-[8.5px] font-bold uppercase text-amber-300">
                    Beta
                  </span>
                )}
                <span className="font-mono text-[9.5px] text-slate-400">{lang.code}</span>
              </span>
            ))}
          </div>
        </div>
      </div>
    </section>
  );
}
