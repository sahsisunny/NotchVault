"use client";

import { useState } from "react";
import {
  AlertTriangle,
  ArrowRight,
  Cpu,
  HardDrive,
  Keyboard,
  ShieldCheck,
  Sparkles,
  Volume2,
} from "lucide-react";
import {
  AI_ACTIONS,
  EXCLUDED_PASSWORD_MANAGERS,
  SOUND_CUES,
  SYSTEM_SHORTCUT_CONFLICTS,
  type SoundCueDef,
} from "@/lib/data";

function playSynthesizedCue(cue: SoundCueDef) {
  try {
    const AudioCtx =
      window.AudioContext ||
      (window as unknown as { webkitAudioContext: typeof AudioContext }).webkitAudioContext;
    const ctx = new AudioCtx();
    const osc = ctx.createOscillator();
    const gain = ctx.createGain();
    osc.type = cue.type;
    osc.frequency.setValueAtTime(cue.freq, ctx.currentTime);
    osc.frequency.exponentialRampToValueAtTime(cue.freqEnd, ctx.currentTime + cue.duration);
    gain.gain.setValueAtTime(0.08, ctx.currentTime);
    gain.gain.exponentialRampToValueAtTime(0.001, ctx.currentTime + cue.duration + 0.04);
    osc.connect(gain);
    gain.connect(ctx.destination);
    osc.start();
    osc.stop(ctx.currentTime + cue.duration + 0.05);
  } catch {
    // Ignore audio context blocks silently
  }
}

export function SystemCraftSection() {
  const [recording, setRecording] = useState(false);
  const [recorded, setRecorded] = useState("⌘⇧V");
  const [playingSoundId, setPlayingSoundId] = useState<string | null>(null);

  const conflict = SYSTEM_SHORTCUT_CONFLICTS[recorded] ?? null;

  const handleShortcutKeyDown = (e: React.KeyboardEvent<HTMLButtonElement>) => {
    if (!recording) return;
    e.preventDefault();
    if (e.key === "Escape") {
      setRecording(false);
      return;
    }
    if (["Meta", "Shift", "Alt", "Control"].includes(e.key)) return;
    const parts: string[] = [];
    if (e.metaKey) parts.push("⌘");
    if (e.ctrlKey) parts.push("⌃");
    if (e.altKey) parts.push("⌥");
    if (e.shiftKey) parts.push("⇧");
    if (parts.length === 0) return;
    const k = e.key === " " ? "Space" : e.key.length === 1 ? e.key.toUpperCase() : e.key;
    setRecorded(parts.join("") + k);
    setRecording(false);
  };

  return (
    <section
      aria-label="System craft and architecture"
      className="bg-studio-dark overflow-x-clip px-4 py-20 text-white sm:px-6 lg:px-8 lg:py-28"
    >
      <div className="mx-auto max-w-6xl">
        <div className="scroll-reveal-band mx-auto mb-12 max-w-2xl text-center">
          <p className="mb-3 font-mono text-[11.5px] font-semibold uppercase tracking-[0.16em] text-[#38BDF8]">
            Native macOS Craft
          </p>
          <h2 className="text-[clamp(2rem,4.4vw,3.3rem)] font-extrabold leading-[1.05] tracking-[-0.038em] text-white">
            Built to vanish into macOS.
          </h2>
          <p className="mt-3 text-base text-slate-400">
            Built natively with SwiftUI, AppKit, and CryptoKit.
          </p>
        </div>

        {/* Interactive Bento Grid */}
        <div className="grid grid-cols-1 gap-4 lg:grid-cols-12">
          {/* 1. Shortcut Recorder with Conflict Detection */}
          <div className="nv-card-dark min-w-0 rounded-[22px] p-6 lg:col-span-5">
            <div className="mb-4 flex items-center gap-2.5">
              <span className="inline-flex h-9 w-9 items-center justify-center rounded-xl bg-amber-500/15 text-amber-400">
                <Keyboard size={18} aria-hidden="true" />
              </span>
              <div>
                <h3 className="text-sm font-bold text-white">Global Shortcut Recorder</h3>
                <p className="text-xs text-slate-400">Duplicate &amp; macOS conflict warnings</p>
              </div>
            </div>

            <button
              type="button"
              onClick={() => setRecording((v) => !v)}
              onKeyDown={handleShortcutKeyDown}
              className={`flex w-full items-center justify-between rounded-xl border px-4 py-3 text-left transition-all ${
                recording
                  ? "border-[#2563EB] bg-[#2563EB]/20 ring-2 ring-[#2563EB]/30"
                  : conflict
                    ? "border-amber-400/60 bg-amber-500/10"
                    : "border-white/12 bg-white/[0.04] hover:border-white/25"
              }`}
            >
              <span className="text-xs font-medium text-slate-200">Quick Search</span>
              <span className="rounded-lg border border-white/15 bg-black/40 px-2.5 py-1 font-mono text-xs font-bold text-white">
                {recording ? "Press combo…" : recorded}
              </span>
            </button>

            {conflict && (
              <div className="mt-2.5 flex items-center gap-2 rounded-lg bg-amber-500/15 px-3 py-1.5 text-[11px] font-medium text-amber-300">
                <AlertTriangle size={12} aria-hidden="true" />
                {conflict}
              </div>
            )}

            <div className="mt-3 flex flex-wrap gap-1.5">
              {["⌘⇧V", "⌘C", "⌘Space", "⌘⇧4"].map((combo) => (
                <button
                  key={combo}
                  type="button"
                  onClick={() => {
                    setRecording(false);
                    setRecorded(combo);
                  }}
                  className="rounded-full border border-white/10 bg-white/[0.04] px-2.5 py-0.5 font-mono text-[10.5px] text-slate-300 hover:border-white/30 hover:text-white"
                >
                  Test {combo}
                </button>
              ))}
            </div>
          </div>

          {/* 2. Optional Type-Based Sound Cues (Web Audio Preview) */}
          <div className="nv-card-dark rounded-[22px] p-6 lg:col-span-7">
            <div className="mb-4 flex items-center justify-between gap-3">
              <div className="flex items-center gap-2.5">
                <span className="inline-flex h-9 w-9 items-center justify-center rounded-xl bg-[#0EA5E9]/15 text-[#38BDF8]">
                  <Volume2 size={18} aria-hidden="true" />
                </span>
                <div>
                  <h3 className="text-sm font-bold text-white">Type-Based Sound Cues</h3>
                  <p className="text-xs text-slate-400">Off by default · Click any pill to preview</p>
                </div>
              </div>
              <span className="rounded-full bg-white/10 px-2.5 py-0.5 font-mono text-[10px] text-slate-300">
                10 cues
              </span>
            </div>

            <div className="flex flex-wrap gap-2">
              {SOUND_CUES.map((cue) => {
                const isPlaying = playingSoundId === cue.id;
                return (
                  <button
                    key={cue.id}
                    type="button"
                    onClick={() => {
                      playSynthesizedCue(cue);
                      setPlayingSoundId(cue.id);
                      window.setTimeout(() => setPlayingSoundId(null), 260);
                    }}
                    className={`inline-flex items-center gap-2 rounded-full border px-3 py-1.5 text-xs font-medium transition-all ${
                      isPlaying
                        ? "scale-95 border-[#38BDF8] bg-[#38BDF8]/25 text-white"
                        : "border-white/10 bg-white/[0.04] text-slate-200 hover:border-white/30"
                    }`}
                  >
                    <span
                      style={{ backgroundColor: cue.color }}
                      className="h-2 w-2 rounded-full"
                      aria-hidden="true"
                    />
                    <span>{cue.label}</span>
                    <span className="font-mono text-[10px] text-slate-400">{cue.macSound}</span>
                  </button>
                );
              })}
            </div>
          </div>

          {/* 3. Local-First Atomic Storage Flow */}
          <div className="nv-card-dark rounded-[22px] p-6 lg:col-span-7">
            <div className="mb-4 flex items-center gap-2.5">
              <span className="inline-flex h-9 w-9 items-center justify-center rounded-xl bg-[#10B981]/15 text-[#34D399]">
                <HardDrive size={18} aria-hidden="true" />
              </span>
              <div>
                <h3 className="text-sm font-bold text-white">Local-First Atomic Storage</h3>
                <p className="text-xs text-slate-400">schemaVersion = 2 · Corrupt-file backup recovery</p>
              </div>
            </div>

            <div className="flex flex-wrap items-center gap-2 text-xs font-semibold">
              <span className="rounded-xl border border-white/12 bg-white/[0.05] px-3 py-2 text-slate-100">
                NSPasteboard
              </span>
              <ArrowRight size={14} className="text-slate-500" aria-hidden="true" />
              <span className="rounded-xl border border-[#2563EB]/40 bg-[#2563EB]/15 px-3 py-2 text-[#93C5FD]">
                Local Classifier
              </span>
              <ArrowRight size={14} className="text-slate-500" aria-hidden="true" />
              <span className="rounded-xl border border-[#10B981]/40 bg-[#10B981]/15 px-3 py-2 text-[#6EE7B7]">
                AES-256-GCM Vault
              </span>
              <span className="text-slate-500">/</span>
              <span className="rounded-xl border border-white/12 bg-white/[0.05] px-3 py-2 font-mono text-[11px] text-slate-200">
                JSON v2
              </span>
            </div>

            <div className="mt-4 flex flex-wrap items-center gap-2 text-[11px]">
              <span className="inline-flex items-center gap-1 font-semibold text-slate-400">
                <ShieldCheck size={12} className="text-[#10B981]" aria-hidden="true" />
                Excluded by default:
              </span>
              {EXCLUDED_PASSWORD_MANAGERS.map((pm) => (
                <span
                  key={pm}
                  className="rounded-full border border-white/10 bg-white/[0.03] px-2.5 py-0.5 text-slate-300"
                >
                  {pm}
                </span>
              ))}
            </div>
          </div>

          {/* 4. On-Device AI Actions */}
          <div className="nv-ai-border-dark rounded-[22px] p-6 lg:col-span-5">
            <div className="mb-3 flex items-center justify-between">
              <div className="flex items-center gap-2.5">
                <span className="inline-flex h-9 w-9 items-center justify-center rounded-xl bg-gradient-to-br from-[#2563EB] to-[#7C3AED] text-white">
                  <Sparkles size={17} aria-hidden="true" />
                </span>
                <div>
                  <h3 className="text-sm font-bold text-white">{AI_ACTIONS.length} On-Device AI Actions</h3>
                  <p className="text-xs text-slate-400">Never runs on Vault items</p>
                </div>
              </div>
              <Cpu size={15} className="text-slate-500" aria-hidden="true" />
            </div>

            <div className="flex flex-wrap gap-1.5">
              {AI_ACTIONS.slice(0, 12).map((a) => (
                <span
                  key={a.label}
                  className="rounded-full border border-white/10 bg-white/[0.05] px-2.5 py-0.5 text-[10.5px] font-medium text-slate-200"
                >
                  {a.label}
                </span>
              ))}
              <span className="rounded-full border border-[#2563EB]/40 bg-[#2563EB]/15 px-2.5 py-0.5 font-mono text-[10.5px] font-semibold text-[#93C5FD]">
                +{AI_ACTIONS.length - 12} more
              </span>
            </div>
          </div>
        </div>

        {/* Lifecycle & Resilience Strip */}
        <div className="mt-6 flex flex-wrap items-center justify-center gap-2 text-[11.5px] font-medium text-slate-300">
          {[
            "On-Device Text Polish (⌘⇧P)",
            "Zero Accessibility Permission",
            "In-App Auto-Updates (SHA-256)",
            "Display Changes & External Monitors",
            "Spaces & Full-Screen Aware",
            "Wake-from-Sleep Resilience",
            "Multi-Select & Pagination",
            "Hide from Screen Sharing",
            "None-by-Default Animations",
          ].map((pill) => (
            <span
              key={pill}
              className="rounded-full border border-white/10 bg-white/[0.03] px-3.5 py-1.5"
            >
              {pill}
            </span>
          ))}
        </div>
      </div>
    </section>
  );
}
