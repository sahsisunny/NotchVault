"use client";

import { useEffect, useRef, useState } from "react";
import Image from "next/image";
import { motion } from "framer-motion";
import {
  ArrowUpRight,
  Copy,
  Eye,
  Lock,
  MessageSquareText,
  Moon,
  Pin,
  Play,
  Sparkles,
  Sun,
  Trash2,
} from "lucide-react";
import {
  COPY_FX_STYLES,
  NOTCH_PRESETS,
  NOTCH_QUICK_ACTIONS,
  OPEN_ANIM_STYLES,
  type CopyFxId,
  type OpenAnimId,
  type QuickActionId,
} from "@/lib/data";
import { CameraBezel } from "./NotchShape";
import { CAPTURE_PALETTES, CaptureFxCanvas } from "./CaptureFxCanvas";

const DEMO_ROWS = [
  { badge: "CODE", color: "#BF5AF2", title: "NotchCaptureEffects.swift", meta: "Xcode · Just now" },
  { badge: "JSON", color: "#30D158", title: '{ "vault": "AES-256-GCM" }', meta: "Proxyman · 3 mins ago" },
  { badge: "URL", color: "#5AC8FA", title: "developer.apple.com/cryptokit", meta: "Safari · 8 mins ago" },
];

export function NotchStudioSection() {
  const [width, setWidth] = useState(468);
  const [height, setHeight] = useState(316);
  const [notchTheme, setNotchTheme] = useState<"dark" | "light">("dark");
  const [copyFx, setCopyFx] = useState<CopyFxId>("aurora");
  const [openStyle, setOpenStyle] = useState<OpenAnimId>("fluid");
  const [showOutline, setShowOutline] = useState(false);
  const [isOpen, setIsOpen] = useState(true);
  const [fxTrigger, setFxTrigger] = useState(0);
  const [quickActions, setQuickActions] = useState<QuickActionId[]>(["copy", "pin"]);
  const [curtainPhase, setCurtainPhase] = useState<"closed" | "wide" | "open">("open");
  const stageRef = useRef<HTMLDivElement | null>(null);
  const [stageWidth, setStageWidth] = useState(960);

  useEffect(() => {
    const el = stageRef.current;
    if (!el) return;
    const update = () => setStageWidth(el.clientWidth || 960);
    update();
    const ro = new ResizeObserver(update);
    ro.observe(el);
    return () => ro.disconnect();
  }, []);

  // Scale real pt dimensions smoothly while always fitting comfortably on mobile viewports
  const maxNotchW = Math.max(240, stageWidth - 52);
  const scaledW = Math.min(Math.round(width * 0.86), maxNotchW);
  const collapsedW = Math.min(210, maxNotchW);
  const scaledH = Math.round(Math.min(276, height * 0.62));
  const isLight = notchTheme === "light";

  const activePreset = NOTCH_PRESETS.find((p) => p.width === width && p.height === height)?.id;

  const fireOpenAnimation = (style: OpenAnimId) => {
    setOpenStyle(style);
    setIsOpen(false);
    setCurtainPhase("closed");
    window.setTimeout(() => {
      if (style === "curtain") {
        setCurtainPhase("wide");
        setIsOpen(true);
        window.setTimeout(() => setCurtainPhase("open"), 220);
      } else {
        setCurtainPhase("open");
        setIsOpen(true);
      }
    }, 240);
  };

  const toggleAction = (id: QuickActionId) => {
    setQuickActions((prev) =>
      prev.includes(id)
        ? prev.length > 1
          ? prev.filter((x) => x !== id)
          : prev
        : [...prev, id]
    );
  };

  const getMotionConfig = () => {
    switch (openStyle) {
      case "elastic":
        return { transition: { type: "spring" as const, stiffness: 310, damping: 12, mass: 0.9 } };
      case "origami":
        return { transition: { type: "spring" as const, stiffness: 210, damping: 18 } };
      case "curtain":
        return { transition: { duration: 0.34, ease: [0.16, 1, 0.3, 1] as const } };
      case "snappy":
        return { transition: { duration: 0.14, ease: "easeOut" as const } };
      default:
        return { transition: { type: "spring" as const, stiffness: 260, damping: 24, mass: 0.85 } };
    }
  };

  const renderQuickIcon = (id: QuickActionId) => {
    const cls = isLight ? "text-slate-500" : "text-white/60";
    switch (id) {
      case "copy":
        return <Copy key={id} size={11} className={cls} aria-hidden="true" />;
      case "pin":
        return <Pin key={id} size={11} className="text-[#2563EB]" aria-hidden="true" />;
      case "smartTitle":
        return <Sparkles key={id} size={11} className="text-[#7C3AED]" aria-hidden="true" />;
      case "polish":
        return <MessageSquareText key={id} size={11} className="text-[#7C3AED]" aria-hidden="true" />;
      case "vault":
        return <Lock key={id} size={11} className="text-[#10B981]" aria-hidden="true" />;
      case "open":
        return <ArrowUpRight key={id} size={11} className={cls} aria-hidden="true" />;
      case "delete":
        return <Trash2 key={id} size={11} className="text-[#F43F5E]" aria-hidden="true" />;
    }
  };

  return (
    <section
      id="motion"
      className="bg-studio-dark scroll-mt-14 overflow-x-clip px-4 py-20 text-white sm:px-6 lg:px-8 lg:py-28"
    >
      <div className="mx-auto max-w-6xl">
        {/* Tight Section Header */}
        <div className="scroll-reveal-band mx-auto mb-12 max-w-2xl text-center">
          <p className="mb-3 font-mono text-[11.5px] font-semibold uppercase tracking-[0.16em] text-[#60A5FA]">
            Notch FX Studio
          </p>
          <h2 className="text-[clamp(2rem,4.4vw,3.3rem)] font-extrabold leading-[1.05] tracking-[-0.038em] text-white">
            Bends to your screen.
          </h2>
          <p className="mt-3 text-base text-slate-400">
            5 presets. Optional animations (None by default). Independent theme.
          </p>
        </div>

        {/* Live MacBook Top-Bezel Preview Stage */}
        <div className="nv-card-dark relative mx-auto max-w-5xl overflow-hidden rounded-[26px]">
          <div
            ref={stageRef}
            className="relative flex min-h-[340px] flex-col items-center justify-between overflow-hidden bg-[radial-gradient(ellipse_70%_55%_at_50%_0%,rgba(37,99,235,0.28),transparent_65%),linear-gradient(180deg,#0C1222_0%,#080C15_100%)] px-3 pb-8 pt-0 sm:px-4"
          >
            {/* Subtle top bezel edge */}
            <div className="pointer-events-none absolute inset-x-0 top-0 h-[1px] bg-white/15" />

            {/* Floating Live Notch */}
            <div
              className="relative flex w-full items-start justify-center"
              style={{ perspective: "900px" }}
            >
              <svg
                width="14"
                height="14"
                viewBox="0 0 12 12"
                fill="none"
                aria-hidden="true"
                className="pointer-events-none shrink-0 transition-colors duration-200"
                style={{
                  color: showOutline
                    ? "rgba(37, 99, 235, 0.25)"
                    : isOpen
                      ? isLight
                        ? "#F1F5FA"
                        : "#0D111A"
                      : "#000000",
                }}
              >
                <path d="M12 0H0C6.627 0 12 5.373 12 12V0Z" fill="currentColor" />
              </svg>
              <div className="relative">
              <CaptureFxCanvas
                trigger={fxTrigger}
                style={copyFx}
                palette={CAPTURE_PALETTES[copyFx === "contour" ? "json" : copyFx === "shockwave" ? "vault" : "code"]}
                notchWidth={scaledW}
                notchHeight={isOpen ? (openStyle === "curtain" && curtainPhase === "wide" ? 42 : scaledH) : 34}
              />

              <motion.div
                animate={{
                  width: isOpen ? scaledW : collapsedW,
                  height: !isOpen
                    ? 32
                    : openStyle === "curtain" && curtainPhase === "wide"
                      ? 42
                      : scaledH,
                  rotateX: !isOpen && openStyle === "origami" ? -82 : 0,
                  scaleY: !isOpen && openStyle === "elastic" ? 0.78 : 1,
                }}
                {...getMotionConfig()}
                style={{
                  transformOrigin: "top center",
                  backgroundColor: showOutline
                    ? "rgba(37, 99, 235, 0.14)"
                    : isOpen
                      ? isLight
                        ? "#F1F5FA"
                        : "#0D111A"
                      : "#000000",
                }}
                className={`relative overflow-hidden rounded-b-[24px] transition-colors duration-200 ${
                  showOutline
                    ? "border-2 border-dashed border-[#3B82F6] shadow-[0_0_0_4px_rgba(37,99,235,0.12)]"
                    : isLight
                      ? "border border-t-0 border-slate-300/90 shadow-[0_26px_64px_-16px_rgba(0,0,0,0.65)]"
                      : "border border-t-0 border-white/15 shadow-[0_28px_72px_-18px_rgba(0,0,0,0.88)]"
                }`}
              >
                {showOutline ? (
                  <div className="flex h-full flex-col items-center justify-end pb-4">
                    <span className="rounded-full bg-[#2563EB] px-3 py-1 font-mono text-xs font-bold text-white shadow-lg shadow-blue-600/40">
                      {width} × {height} pt
                    </span>
                  </div>
                ) : !isOpen ? (
                  <div className="flex h-8 items-center justify-between px-4">
                    <Image
                      src="/images/notchvault-icon-256.webp"
                      alt=""
                      width={16}
                      height={16}
                      className="rounded-[4px]"
                    />
                    <span className="rounded-full bg-white/15 px-1.5 font-mono text-[9.5px] font-semibold text-white">
                      14
                    </span>
                  </div>
                ) : (
                  <div className="flex h-full flex-col px-4 pb-3.5">
                    <div className="mb-2.5 flex h-[20px] shrink-0 items-start justify-center">
                      {isLight && <CameraBezel width={118} height={20} />}
                    </div>

                    <div className="mb-2.5 flex items-center justify-between gap-2">
                      <div
                        className={`inline-flex items-center gap-1 rounded-full p-0.5 text-[10px] font-semibold ${
                          isLight ? "bg-slate-200/80 text-slate-700" : "bg-white/10 text-white/70"
                        }`}
                      >
                        <span
                          className={`rounded-full px-2 py-0.5 ${
                            isLight ? "bg-white text-slate-900 shadow-sm" : "bg-[#232C40] text-white"
                          }`}
                        >
                          Recent
                        </span>
                        <span className="px-2 py-0.5">Pinned</span>
                        <span className="inline-flex items-center gap-1 px-2 py-0.5">
                          Vault <Lock size={8} aria-hidden="true" />
                        </span>
                      </div>
                      <span
                        className={`font-mono text-[9.5px] ${
                          isLight ? "text-slate-500" : "text-white/45"
                        }`}
                      >
                        {width}×{height}
                      </span>
                    </div>

                    <div className="space-y-1.5 overflow-hidden">
                      {DEMO_ROWS.map((row) => (
                        <div
                          key={row.title}
                          className={`flex items-center gap-2.5 rounded-xl border px-2.5 py-2 ${
                            isLight
                              ? "border-slate-200 bg-white"
                              : "border-white/10 bg-[#171D2B]"
                          }`}
                        >
                          <span
                            style={{ backgroundColor: `${row.color}25`, color: row.color }}
                            className="inline-flex h-7 w-7 shrink-0 items-center justify-center rounded-lg font-mono text-[8px] font-bold"
                          >
                            {row.badge}
                          </span>
                          <div className="min-w-0 flex-1">
                            <div
                              className={`truncate font-mono text-[11px] font-medium ${
                                isLight ? "text-slate-900" : "text-white"
                              }`}
                            >
                              {row.title}
                            </div>
                            <div
                              className={`truncate text-[9.5px] ${
                                isLight ? "text-slate-500" : "text-white/50"
                              }`}
                            >
                              {row.meta}
                            </div>
                          </div>
                          <div className="flex shrink-0 items-center gap-1.5">
                            {quickActions.map((act) => renderQuickIcon(act))}
                          </div>
                        </div>
                      ))}
                    </div>
                  </div>
                )}
              </motion.div>
              </div>
              <svg
                width="14"
                height="14"
                viewBox="0 0 12 12"
                fill="none"
                aria-hidden="true"
                className="pointer-events-none shrink-0 transition-colors duration-200"
                style={{
                  color: showOutline
                    ? "rgba(37, 99, 235, 0.25)"
                    : isOpen
                      ? isLight
                        ? "#F1F5FA"
                        : "#0D111A"
                      : "#000000",
                }}
              >
                <path d="M0 0H12C5.373 0 0 5.373 0 12V0Z" fill="currentColor" />
              </svg>
            </div>

            {/* Bottom Preview Action Bar */}
            <div className="mt-6 flex flex-wrap items-center justify-center gap-2.5">
              <button
                type="button"
                onClick={() => setFxTrigger((n) => n + 1)}
                className="inline-flex items-center gap-1.5 rounded-full bg-[#2563EB] px-4 py-1.5 text-xs font-semibold text-white shadow-lg shadow-blue-600/30 transition-colors hover:bg-[#1D4ED8]"
              >
                <Play size={11} fill="currentColor" aria-hidden="true" />
                Test Capture FX
              </button>
              <button
                type="button"
                onClick={() => fireOpenAnimation(openStyle)}
                className="inline-flex items-center gap-1.5 rounded-full border border-white/15 bg-white/10 px-4 py-1.5 text-xs font-semibold text-white transition-colors hover:bg-white/15"
              >
                Replay Open Physics
              </button>
              <button
                type="button"
                onClick={() => setShowOutline((v) => !v)}
                aria-pressed={showOutline}
                className={`inline-flex items-center gap-1.5 rounded-full border px-4 py-1.5 text-xs font-semibold transition-colors ${
                  showOutline
                    ? "border-[#3B82F6] bg-[#2563EB]/25 text-white"
                    : "border-white/15 bg-white/5 text-white/80 hover:bg-white/12"
                }`}
              >
                <Eye size={12} aria-hidden="true" />
                {showOutline ? "Hide Outline" : "Show Outline"}
              </button>
              <button
                type="button"
                onClick={() => setNotchTheme((t) => (t === "dark" ? "light" : "dark"))}
                className="inline-flex items-center gap-1.5 rounded-full border border-white/15 bg-white/5 px-3.5 py-1.5 text-xs font-semibold text-white/85 transition-colors hover:bg-white/12"
              >
                {isLight ? <Moon size={12} aria-hidden="true" /> : <Sun size={12} aria-hidden="true" />}
                {isLight ? "Dark Shelf" : "Light Shelf"}
              </button>
            </div>
          </div>

          {/* Interactive Controls Grid (Mirrors real SettingsView -> Notch tab) */}
          <div className="grid grid-cols-1 gap-6 border-t border-white/10 bg-[#0D111A] p-5 sm:p-7 lg:grid-cols-2">
            {/* Presets + Ruler Sliders */}
            <div className="min-w-0 space-y-4">
              <div className="flex items-center justify-between">
                <h3 className="text-xs font-bold uppercase tracking-[0.12em] text-slate-400">
                  Dimensions
                </h3>
                <span className="font-mono text-[11px] text-[#60A5FA]">
                  {width} × {height} pt
                </span>
              </div>

              <div className="grid grid-cols-3 gap-2 sm:grid-cols-5">
                {NOTCH_PRESETS.map((preset) => {
                  const active = activePreset === preset.id;
                  return (
                    <button
                      key={preset.id}
                      type="button"
                      onClick={() => {
                        setWidth(preset.width);
                        setHeight(preset.height);
                        setIsOpen(true);
                      }}
                      className={`rounded-xl border px-1.5 py-2.5 text-center transition-all ${
                        active
                          ? "border-[#2563EB] bg-[#2563EB]/20 text-white"
                          : "border-white/10 bg-white/[0.03] text-slate-400 hover:border-white/25 hover:text-white"
                      }`}
                    >
                      <div className="text-[11px] font-semibold">{preset.title}</div>
                      <div className="mt-0.5 font-mono text-[9.5px] opacity-75">
                        {preset.width}
                      </div>
                    </button>
                  );
                })}
              </div>

              <div className="grid gap-3 rounded-xl border border-white/10 bg-white/[0.03] p-3.5 sm:grid-cols-2">
                <label className="block">
                  <div className="mb-1 flex justify-between text-[11px] font-medium text-slate-300">
                    <span>Width</span>
                    <span className="font-mono text-slate-400">{width} pt</span>
                  </div>
                  <input
                    type="range"
                    min={400}
                    max={680}
                    step={4}
                    value={width}
                    onChange={(e) => setWidth(Number(e.target.value))}
                    className="nv-ruler-slider"
                  />
                </label>
                <label className="block">
                  <div className="mb-1 flex justify-between text-[11px] font-medium text-slate-300">
                    <span>Height</span>
                    <span className="font-mono text-slate-400">{height} pt</span>
                  </div>
                  <input
                    type="range"
                    min={240}
                    max={520}
                    step={4}
                    value={height}
                    onChange={(e) => setHeight(Number(e.target.value))}
                    className="nv-ruler-slider"
                  />
                </label>
              </div>

              {/* Row Quick Actions Toggle */}
              <div>
                <h3 className="mb-2 text-xs font-bold uppercase tracking-[0.12em] text-slate-400">
                  Row Quick Actions
                </h3>
                <div className="flex flex-wrap gap-1.5">
                  {NOTCH_QUICK_ACTIONS.map((act) => {
                    const active = quickActions.includes(act.id);
                    return (
                      <button
                        key={act.id}
                        type="button"
                        onClick={() => toggleAction(act.id)}
                        aria-pressed={active}
                        className={`rounded-full border px-3 py-1 text-[11.5px] font-medium transition-colors ${
                          active
                            ? "border-[#2563EB] bg-[#2563EB]/25 text-white"
                            : "border-white/10 bg-white/[0.03] text-slate-400 hover:border-white/25 hover:text-white"
                        }`}
                      >
                        {act.label}
                      </button>
                    );
                  })}
                </div>
              </div>
            </div>

            {/* Opening Physics & Capture FX Pickers */}
            <div className="space-y-4">
              <div>
                <h3 className="mb-2 text-xs font-bold uppercase tracking-[0.12em] text-slate-400">
                  Copy Capture FX (4)
                </h3>
                <div className="grid grid-cols-1 gap-2 sm:grid-cols-2">
                  {COPY_FX_STYLES.map((fx) => {
                    const active = copyFx === fx.id;
                    return (
                      <button
                        key={fx.id}
                        type="button"
                        onClick={() => {
                          setCopyFx(fx.id);
                          setFxTrigger((n) => n + 1);
                        }}
                        className={`rounded-xl border px-3 py-2.5 text-left transition-all ${
                          active
                            ? "border-[#2563EB] bg-[#2563EB]/20 text-white"
                            : "border-white/10 bg-white/[0.03] text-slate-300 hover:border-white/25"
                        }`}
                      >
                        <div className="text-xs font-semibold">{fx.name}</div>
                        <div className="mt-0.5 text-[10.5px] text-slate-400">{fx.tag}</div>
                      </button>
                    );
                  })}
                </div>
              </div>

              <div>
                <h3 className="mb-2 text-xs font-bold uppercase tracking-[0.12em] text-slate-400">
                  Opening Physics (5)
                </h3>
                <div className="flex flex-wrap gap-2">
                  {OPEN_ANIM_STYLES.map((anim) => {
                    const active = openStyle === anim.id;
                    return (
                      <button
                        key={anim.id}
                        type="button"
                        onClick={() => fireOpenAnimation(anim.id)}
                        className={`rounded-xl border px-3 py-2 text-left transition-all ${
                          active
                            ? "border-[#7C3AED] bg-[#7C3AED]/20 text-white"
                            : "border-white/10 bg-white/[0.03] text-slate-300 hover:border-white/25"
                        }`}
                      >
                        <div className="text-[11.5px] font-semibold">{anim.name}</div>
                        <div className="text-[10px] text-slate-400">{anim.tag}</div>
                      </button>
                    );
                  })}
                </div>
              </div>
            </div>
          </div>
        </div>
      </div>
    </section>
  );
}
