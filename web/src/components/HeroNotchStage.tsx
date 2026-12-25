"use client";

import { useEffect, useRef, useState } from "react";
import Image from "next/image";
import { AnimatePresence, motion } from "framer-motion";
import {
  ArrowDown,
  Check,
  Code2,
  Database,
  Download,
  KeyRound,
  Link2,
  Lock,
  Palette,
  Pause,
  Play,
  ShieldCheck,
} from "lucide-react";
import { APP_VERSION } from "@/lib/data";
import { CAPTURE_PALETTES, CaptureFxCanvas } from "./CaptureFxCanvas";
import { useVideoExperience } from "./VideoProvider";

interface HeroClipEvent {
  id: string;
  label: string;
  chipText: string;
  sublabel: string;
  paletteKey: keyof typeof CAPTURE_PALETTES;
  isVault?: boolean;
  chipColor: string;
}

const HERO_EVENTS: HeroClipEvent[] = [
  {
    id: "vault",
    label: "Encrypted to Vault",
    chipText: "sk-ant-api03-9f2c…",
    sublabel: "AES-256-GCM · Keychain",
    paletteKey: "vault",
    isVault: true,
    chipColor: "#10B981",
  },
  {
    id: "sql",
    label: "Copied · SQL",
    chipText: "SELECT * FROM clips…",
    sublabel: "Saved locally",
    paletteKey: "code",
    chipColor: "#2563EB",
  },
  {
    id: "jwt",
    label: "Copied · JWT",
    chipText: "eyJhbGciOiJIUzI1…",
    sublabel: "Decoded locally · Unsigned",
    paletteKey: "json",
    chipColor: "#F59E0B",
  },
  {
    id: "color",
    label: "Copied · Color",
    chipText: "#2563EB",
    sublabel: "AAA 5.17:1 · RGB / HSL",
    paletteKey: "color",
    chipColor: "#7C3AED",
  },
  {
    id: "url",
    label: "Copied · URL",
    chipText: "developer.apple.com",
    sublabel: "HTTPS · Tracking removable",
    paletteKey: "url",
    chipColor: "#0EA5E9",
  },
];

function EventIcon({ id }: { id: string }) {
  switch (id) {
    case "vault":
      return <Lock size={12} aria-hidden="true" />;
    case "sql":
      return <Database size={12} aria-hidden="true" />;
    case "jwt":
      return <KeyRound size={12} aria-hidden="true" />;
    case "color":
      return <Palette size={12} aria-hidden="true" />;
    default:
      return <Link2 size={12} aria-hidden="true" />;
  }
}

export function HeroNotchStage({
  version = APP_VERSION,
  isLiveRelease = false,
}: {
  version?: string;
  isLiveRelease?: boolean;
}) {
  const [activeIndex, setActiveIndex] = useState(0);
  const [chinVisible, setChinVisible] = useState(true);
  const [autoPlay, setAutoPlay] = useState(true);
  const [fxTrigger, setFxTrigger] = useState(1);
  const [flyingId, setFlyingId] = useState<string | null>(null);
  const { openModal } = useVideoExperience();
  const screenRef = useRef<HTMLDivElement | null>(null);
  const [screenWidth, setScreenWidth] = useState(860);

  useEffect(() => {
    const el = screenRef.current;
    if (!el) return;
    const update = () => setScreenWidth(el.clientWidth || 860);
    update();
    const ro = new ResizeObserver(update);
    ro.observe(el);
    return () => ro.disconnect();
  }, []);

  const notchExpandedW = Math.min(324, Math.max(220, screenWidth - 40));
  const notchCollapsedW = Math.min(230, Math.max(180, screenWidth - 48));

  const fireEvent = (index: number) => {
    const ev = HERO_EVENTS[index];
    setFlyingId(ev.id);
    setActiveIndex(index);
    setChinVisible(true);
    setFxTrigger((n) => n + 1);
    window.setTimeout(() => setFlyingId(null), 650);
  };

  useEffect(() => {
    if (!autoPlay) return;
    if (window.matchMedia("(prefers-reduced-motion: reduce)").matches) return;
    const timer = window.setInterval(() => {
      setActiveIndex((prev) => {
        const next = (prev + 1) % HERO_EVENTS.length;
        setFlyingId(HERO_EVENTS[next].id);
        setChinVisible(true);
        setFxTrigger((n) => n + 1);
        window.setTimeout(() => setFlyingId(null), 650);
        return next;
      });
    }, 3400);
    return () => window.clearInterval(timer);
  }, [autoPlay]);

  const active = HERO_EVENTS[activeIndex];
  const palette = CAPTURE_PALETTES[active.paletteKey];

  return (
    <section
      aria-label="NotchVault Hero"
      className="bg-porcelain-grid relative overflow-x-clip px-4 pb-16 pt-20 sm:px-6 sm:pt-24 lg:px-8 lg:pb-24"
    >
      <div className="mx-auto max-w-6xl">
        {/* Top Centered Brand Icon + Headline */}
        <div className="mx-auto flex max-w-3xl flex-col items-center text-center">
          <div className="icon-float relative mb-5">
            <div
              aria-hidden="true"
              className="absolute -inset-4 rounded-[36px] bg-gradient-to-b from-[#2563EB]/25 via-[#4F46E5]/18 to-transparent blur-2xl"
            />
            <picture>
              <source srcSet="/images/notchvault-icon-512.webp" type="image/webp" />
              <img
                src="/images/notchvault-icon-512.png"
                alt="NotchVault app icon featuring a royal blue padlock beneath a MacBook notch"
                width={96}
                height={96}
                fetchPriority="high"
                decoding="async"
                className="relative h-[88px] w-[88px] drop-shadow-[0_18px_28px_rgba(37,99,235,0.28)] sm:h-[96px] sm:w-[96px]"
              />
            </picture>
          </div>

          <div className="mb-4 inline-flex items-center gap-2 rounded-full border border-[#2563EB]/20 bg-white/85 px-3.5 py-1 text-[12px] font-semibold text-slate-700 shadow-sm backdrop-blur">
            <span className="h-2 w-2 rounded-full bg-[#10B981]" aria-hidden="true" />
            <span>
              v{version}
              {isLiveRelease ? " · Latest Release" : ""} · Native Swift 6 · macOS 14+
            </span>
          </div>

          <h1 className="text-[clamp(2.5rem,6vw,4.85rem)] font-extrabold leading-[1.02] tracking-[-0.045em] text-[#0F172A]">
            Everything you copy.
            <span className="block bg-gradient-to-r from-[#2563EB] via-[#4F46E5] to-[#0EA5E9] bg-clip-text text-transparent">
              Tucked in the notch.
            </span>
          </h1>

          <p className="mt-4 max-w-xl text-base font-medium leading-relaxed text-slate-600 sm:text-lg">
            Local-first clipboard manager &amp; AES-256-GCM secrets vault.
          </p>

          {/* Primary Actions */}
          <div className="mt-7 flex flex-wrap items-center justify-center gap-3">
            <a
              href="#download"
              className="inline-flex h-12 items-center gap-2 rounded-full bg-[#2563EB] px-6 text-sm font-semibold text-white shadow-[0_10px_28px_-8px_rgba(37,99,235,0.65)] transition-all hover:-translate-y-0.5 hover:bg-[#1D4ED8]"
            >
              <Download size={16} aria-hidden="true" />
              <span>Download for macOS</span>
            </a>
            <button
              type="button"
              onClick={() => openModal("trailer")}
              className="inline-flex h-12 items-center gap-2 rounded-full border border-slate-300/90 bg-white px-5 text-sm font-semibold text-slate-800 shadow-sm transition-all hover:-translate-y-0.5 hover:border-[#2563EB]/40 hover:text-[#2563EB]"
            >
              <Play size={14} fill="currentColor" aria-hidden="true" />
              <span>Watch Trailer</span>
            </button>
            <a
              href="#motion"
              className="inline-flex h-12 items-center gap-2 rounded-full border border-slate-300/90 bg-white/75 px-5 text-sm font-semibold text-slate-700 shadow-sm transition-all hover:-translate-y-0.5 hover:border-[#2563EB]/40 hover:text-[#2563EB]"
            >
              <span>Try the Notch</span>
              <ArrowDown size={15} aria-hidden="true" />
            </a>
          </div>

          {/* Ultra-Compact Spec Line */}
          <div className="mt-5 flex flex-wrap items-center justify-center gap-x-4 gap-y-1.5 text-[12px] font-medium text-slate-500">
            <span className="inline-flex items-center gap-1.5">
              <ShieldCheck size={13} className="text-[#10B981]" aria-hidden="true" />
              AES-256-GCM
            </span>
            <span aria-hidden="true">·</span>
            <span>Zero telemetry</span>
            <span aria-hidden="true">·</span>
            <span>0 third-party deps</span>
            <span aria-hidden="true">·</span>
            <span>MIT License</span>
          </div>
        </div>

        {/* Sculptural MacBook Pro Hardware Bezel Live Demo Stage */}
        <div className="relative mx-auto mt-12 max-w-4xl">
          {/* Outer Aluminum Display Frame */}
          <div className="relative rounded-[28px] bg-gradient-to-b from-[#334155] via-[#1E293B] to-[#0F172A] p-[7px] shadow-[0_36px_90px_-28px_rgba(15,23,42,0.52)]">
            <div ref={screenRef} className="relative overflow-hidden rounded-[22px] bg-[#0B1020]">
              {/* Wallpaper luminous backdrop inspired by macOS Sonoma / Concept D */}
              <div
                aria-hidden="true"
                className="pointer-events-none absolute inset-0"
                style={{
                  background:
                    "radial-gradient(ellipse 80% 60% at 50% 8%, rgba(37,99,235,0.42), transparent 62%), radial-gradient(ellipse 65% 55% at 15% 88%, rgba(79,70,229,0.34), transparent 65%), radial-gradient(ellipse 55% 50% at 88% 76%, rgba(16,185,129,0.22), transparent 64%), linear-gradient(180deg, #0E172D 0%, #090D18 100%)",
                }}
              />

              {/* Subtle macOS top menu bar inside the bezel */}
              <div className="relative flex h-8 items-center justify-between px-5 text-[11px] font-medium text-white/75">
                <div className="flex items-center gap-4">
                  <span className="font-bold text-white">NotchVault</span>
                  <span className="hidden sm:inline">History</span>
                  <span className="hidden sm:inline">Vault</span>
                  <span className="hidden sm:inline">Collections</span>
                </div>
                <div className="flex items-center gap-3 font-mono text-[10px] text-white/60">
                  <span>⌘⇧V</span>
                  <span>11:48</span>
                </div>
              </div>

              {/* Hardware Notch + Animated Capture Chin + Aurora FX */}
              <div className="pointer-events-none absolute inset-x-0 top-0 z-10 flex items-start justify-center">
                <svg
                  width="12"
                  height="12"
                  viewBox="0 0 12 12"
                  fill="none"
                  aria-hidden="true"
                  className="shrink-0 text-black"
                >
                  <path d="M12 0H0C6.627 0 12 5.373 12 12V0Z" fill="currentColor" />
                </svg>
                <div className="relative">
                  <CaptureFxCanvas
                    trigger={fxTrigger}
                    style="aurora"
                    palette={palette}
                    notchWidth={notchExpandedW}
                    notchHeight={chinVisible ? 78 : 34}
                  />

                  <motion.div
                    animate={{
                      width: chinVisible ? notchExpandedW : notchCollapsedW,
                      height: chinVisible ? 78 : 32,
                    }}
                    transition={{ type: "spring", stiffness: 290, damping: 21, mass: 0.78 }}
                    className={`relative flex flex-col justify-between overflow-hidden rounded-b-[20px] bg-black px-3.5 shadow-[0_14px_38px_rgba(0,0,0,0.72)] ring-1 ring-white/10 sm:px-5 ${
                      chinVisible ? "pb-2.5" : "pb-0"
                    }`}
                  >
                    {/* Top hardware camera bar */}
                    <div className="flex h-8 shrink-0 items-center justify-between">
                      <Image
                        src="/images/notchvault-icon-256.webp"
                        alt=""
                        width={16}
                        height={16}
                        className="rounded-[4px]"
                      />
                      <span className="flex h-2.5 w-2.5 items-center justify-center rounded-full bg-[#161922] ring-1 ring-white/15">
                        <span className="h-[3px] w-[3px] rounded-full bg-[#2563EB]/70" />
                      </span>
                      <span className="rounded-full bg-white/12 px-1.5 py-[1px] font-mono text-[9.5px] font-semibold text-white/85">
                        14
                      </span>
                    </div>

                    {/* Dynamic Island Capture Chin Banner (strictly below physical camera) */}
                    <AnimatePresence mode="wait">
                      {chinVisible && (
                        <motion.div
                          key={`${active.id}-${fxTrigger}`}
                          initial={{ opacity: 0, y: -8 }}
                          animate={{ opacity: 1, y: 0 }}
                          exit={{ opacity: 0, y: -6 }}
                          transition={{ duration: 0.24 }}
                          className="flex h-10 items-center gap-2.5"
                        >
                          <span
                            style={{
                              backgroundColor: `${palette.primary}38`,
                              color: palette.highlight,
                              boxShadow: `0 0 0 1.5px ${palette.primary}`,
                            }}
                            className="inline-flex h-7 w-7 shrink-0 items-center justify-center rounded-full"
                          >
                            <EventIcon id={active.id} />
                          </span>

                          <div className="min-w-0 flex-1 text-left">
                            <div className="truncate text-[12px] font-semibold text-white">
                              {active.label}
                            </div>
                            <div
                              style={{ color: palette.highlight }}
                              className="truncate text-[9.5px] font-medium opacity-80"
                            >
                              {active.sublabel}
                            </div>
                          </div>

                          <span
                            style={{
                              backgroundColor: `${palette.primary}40`,
                              borderColor: `${palette.highlight}66`,
                              color: palette.highlight,
                            }}
                            className="inline-flex h-5 w-5 shrink-0 items-center justify-center rounded-full border"
                          >
                            <Check size={11} strokeWidth={3} aria-hidden="true" />
                          </span>
                        </motion.div>
                      )}
                    </AnimatePresence>
                  </motion.div>
                </div>
                <svg
                  width="12"
                  height="12"
                  viewBox="0 0 12 12"
                  fill="none"
                  aria-hidden="true"
                  className="shrink-0 text-black"
                >
                  <path d="M0 0H12C5.373 0 0 5.373 0 12V0Z" fill="currentColor" />
                </svg>
              </div>

              {/* Screen Interior: Interactive Copy Chips Launcher */}
              <div className="relative flex min-h-[270px] flex-col items-center justify-end px-4 pb-6 pt-28 sm:min-h-[300px] sm:px-8">
                {/* Flying Ghost Chip shooting upward into the Notch */}
                <AnimatePresence>
                  {flyingId && (
                    <motion.div
                      key={`${flyingId}-${fxTrigger}`}
                      initial={{ opacity: 1, y: 76, scale: 1 }}
                      animate={{ opacity: 0, y: -96, scale: 0.42 }}
                      exit={{ opacity: 0 }}
                      transition={{ duration: 0.56, ease: [0.22, 1, 0.36, 1] }}
                      aria-hidden="true"
                      className="pointer-events-none absolute left-1/2 top-1/2 z-10 max-w-[88%] -translate-x-1/2 truncate rounded-xl border border-white/25 bg-white/15 px-3.5 py-2 font-mono text-xs font-semibold text-white shadow-xl backdrop-blur-md"
                    >
                      {active.chipText}
                    </motion.div>
                  )}
                </AnimatePresence>

                <p className="mb-3 text-[11px] font-semibold uppercase tracking-[0.14em] text-white/55">
                  Click any clip to fire it into the notch
                </p>

                <div className="flex flex-wrap items-center justify-center gap-2">
                  {HERO_EVENTS.map((ev, i) => {
                    const isCurrent = i === activeIndex;
                    return (
                      <button
                        key={ev.id}
                        type="button"
                        onClick={() => fireEvent(i)}
                        className={`inline-flex max-w-full items-center gap-1.5 rounded-xl border px-2.5 py-1.5 font-mono text-[10.5px] font-medium transition-all sm:gap-2 sm:px-3 sm:py-2 sm:text-[11.5px] ${
                          isCurrent
                            ? "border-white/40 bg-white/18 text-white shadow-lg"
                            : "border-white/12 bg-white/[0.06] text-white/75 hover:border-white/30 hover:bg-white/12 hover:text-white"
                        }`}
                      >
                        <span
                          style={{ backgroundColor: ev.chipColor }}
                          className="h-2 w-2 rounded-full"
                          aria-hidden="true"
                        />
                        <span>{ev.chipText}</span>
                      </button>
                    );
                  })}
                </div>

                {/* WCAG 2.2.2 Pause / Play control */}
                <button
                  type="button"
                  onClick={() => setAutoPlay((v) => !v)}
                  className="mt-4 inline-flex items-center gap-1.5 rounded-full border border-white/15 bg-black/40 px-3 py-1 text-[11px] font-medium text-white/75 backdrop-blur transition-colors hover:border-white/35 hover:text-white"
                >
                  {autoPlay ? (
                    <>
                      <Pause size={11} aria-hidden="true" />
                      <span>Pause demo</span>
                    </>
                  ) : (
                    <>
                      <Play size={11} aria-hidden="true" />
                      <span>Play demo</span>
                    </>
                  )}
                </button>
              </div>
            </div>
          </div>

          {/* Floating Corner Spec Chips (Desktop visual depth) */}
          <div
            aria-hidden="true"
            className="nv-card-light absolute -left-4 top-20 hidden items-center gap-2.5 rounded-2xl px-3.5 py-2.5 lg:flex"
          >
            <span className="flex h-8 w-8 items-center justify-center rounded-xl bg-[#10B981]/14 text-[#10B981]">
              <Lock size={15} />
            </span>
            <div>
              <div className="text-[11.5px] font-bold text-slate-900">Keychain Vault</div>
              <div className="font-mono text-[10px] text-slate-500">AES-256-GCM</div>
            </div>
          </div>

          <div
            aria-hidden="true"
            className="nv-card-light absolute -right-4 bottom-12 hidden items-center gap-2.5 rounded-2xl px-3.5 py-2.5 lg:flex"
          >
            <span className="flex h-8 w-8 items-center justify-center rounded-xl bg-[#2563EB]/12 text-[#2563EB]">
              <Code2 size={15} />
            </span>
            <div>
              <div className="text-[11.5px] font-bold text-slate-900">19 Formats</div>
              <div className="font-mono text-[10px] text-slate-500">On-device detect</div>
            </div>
          </div>
        </div>
      </div>
    </section>
  );
}
