"use client";

import { useState } from "react";
import { AnimatePresence, motion } from "framer-motion";
import {
  AlertTriangle,
  Check,
  ChevronRight,
  Clock,
  Code2,
  Copy,
  FileText,
  KeyRound,
  Link2,
  Lock,
  Palette,
  Pause,
  Play,
  QrCode,
  RefreshCw,
  ScanText,
  Sparkles,
  Terminal,
} from "lucide-react";
import { APP_VERSION, CONTENT_KINDS } from "@/lib/data";

type InspectorTab =
  | "json"
  | "jwt"
  | "url"
  | "color"
  | "code"
  | "shell"
  | "base64"
  | "uuid"
  | "media";

const TABS: { id: InspectorTab; label: string; color: string }[] = [
  { id: "json", label: "JSON", color: "#30D158" },
  { id: "jwt", label: "JWT", color: "#FF9F0A" },
  { id: "url", label: "URL", color: "#0EA5E9" },
  { id: "color", label: "Color", color: "#FF375F" },
  { id: "code", label: "Code", color: "#7C3AED" },
  { id: "shell", label: "Shell", color: "#F59E0B" },
  { id: "base64", label: "Base64", color: "#BF5AF2" },
  { id: "uuid", label: "UUID / Time", color: "#5E5CE6" },
  { id: "media", label: "OCR & PDF", color: "#F43F5E" },
];

const SAMPLE_TS_MODEL = `export interface NotchVaultState {
  version: string;
  storage: "local";
  encrypted: boolean;
  itemsCount: number;
  presets: string[];
}`;

const SAMPLE_SWIFT_MODEL = `struct NotchVaultState: Codable, Sendable {
    let version: String
    let storage: String
    let encrypted: Bool
    let itemsCount: Int
    let presets: [String]
}`;

const SAMPLE_URL_DIRTY =
  "https://developer.apple.com/documentation/cryptokit?utm_source=x&utm_campaign=launch&ref=feed";
const SAMPLE_URL_CLEAN = "https://developer.apple.com/documentation/cryptokit";

/** Simple deterministic 15×15 visual QR pattern for URL preview card */
function MiniQrSvg() {
  const size = 15;
  const cells: [number, number][] = [];
  for (let y = 0; y < size; y++) {
    for (let x = 0; x < size; x++) {
      const inTL = x < 5 && y < 5;
      const inTR = x >= size - 5 && y < 5;
      const inBL = x < 5 && y >= size - 5;
      const finderBorder = (lx: number, ly: number) =>
        lx === 0 || lx === 4 || ly === 0 || ly === 4 || (lx === 2 && ly === 2);
      if (inTL && finderBorder(x, y)) cells.push([x, y]);
      else if (inTR && finderBorder(x - (size - 5), y)) cells.push([x, y]);
      else if (inBL && finderBorder(x, y - (size - 5))) cells.push([x, y]);
      else if (!inTL && !inTR && !inBL && ((x * 7 + y * 13 + x * y) % 3 === 0)) {
        cells.push([x, y]);
      }
    }
  }
  return (
    <svg
      role="img"
      aria-label="Sample generated QR code preview"
      viewBox={`0 0 ${size} ${size}`}
      className="h-24 w-24 rounded-lg bg-white p-2 ring-1 ring-slate-200"
    >
      {cells.map(([x, y]) => (
        <rect key={`${x}-${y}`} x={x} y={y} width={0.92} height={0.92} rx={0.18} fill="#0F172A" />
      ))}
    </svg>
  );
}

export function InspectorSection({ version = APP_VERSION }: { version?: string }) {
  const [tab, setTab] = useState<InspectorTab>("json");
  const [jsonMode, setJsonMode] = useState<"pretty" | "tree" | "ts" | "swift">("pretty");
  const [treeOpen, setTreeOpen] = useState(true);
  const [urlClean, setUrlClean] = useState(false);
  const [showQr, setShowQr] = useState(false);
  const [colorFmt, setColorFmt] = useState<"hex" | "rgb" | "hsl">("hex");
  const [codeDiff, setCodeDiff] = useState(false);
  const [uuidVal, setUuidVal] = useState("7F3A9C1E-8B24-4D62-A9E0-1C4B8D92F501");
  const [tickerPlaying, setTickerPlaying] = useState(true);
  const [copiedFlag, setCopiedFlag] = useState(false);

  const regenUuid = () => {
    const hex = () => Math.floor(Math.random() * 16).toString(16).toUpperCase();
    const seg = (n: number) => Array.from({ length: n }, hex).join("");
    setUuidVal(`${seg(8)}-${seg(4)}-4${seg(3)}-A${seg(3)}-${seg(12)}`);
  };

  const triggerCopied = () => {
    setCopiedFlag(true);
    window.setTimeout(() => setCopiedFlag(false), 1100);
  };

  const activeColorValue =
    colorFmt === "hex" ? "#2563EB" : colorFmt === "rgb" ? "rgb(37, 99, 235)" : "hsl(221, 83%, 53%)";

  const activeMeta = TABS.find((t) => t.id === tab) ?? TABS[0];

  return (
    <section
      id="inspector"
      className="bg-porcelain-grid scroll-mt-14 overflow-x-clip px-4 py-20 sm:px-6 lg:px-8 lg:py-28"
    >
      <div className="mx-auto max-w-6xl">
        {/* Tight Heading */}
        <div className="scroll-reveal-band mx-auto mb-10 max-w-2xl text-center">
          <p className="mb-3 font-mono text-[11.5px] font-semibold uppercase tracking-[0.16em] text-[#2563EB]">
            Type-Aware Inspector
          </p>
          <h2 className="text-[clamp(2rem,4.4vw,3.3rem)] font-extrabold leading-[1.05] tracking-[-0.038em] text-[#0F172A]">
            Knows what you copied.
          </h2>
          <p className="mt-3 text-base text-slate-600">
            19 detected formats. Instant local previews, decoders, and transforms.
          </p>
        </div>

        {/* Interactive Format Switcher */}
        <div
          role="tablist"
          aria-label="Clipboard format inspector previews"
          className="mx-auto mb-6 flex max-w-fit flex-wrap items-center justify-center gap-1 rounded-2xl border border-slate-200/90 bg-white p-1.5 shadow-sm"
        >
          {TABS.map((item) => {
            const active = tab === item.id;
            return (
              <button
                key={item.id}
                role="tab"
                type="button"
                aria-selected={active}
                onClick={() => setTab(item.id)}
                className={`relative rounded-xl px-3 py-1.5 text-xs font-semibold transition-colors ${
                  active ? "text-white" : "text-slate-600 hover:text-slate-900"
                }`}
              >
                {active && (
                  <motion.span
                    layoutId="inspectorTabPill"
                    transition={{ type: "spring", stiffness: 380, damping: 30 }}
                    className="absolute inset-0 rounded-xl bg-[#2563EB] shadow-sm shadow-blue-600/30"
                  />
                )}
                <span className="relative z-10">{item.label}</span>
              </button>
            );
          })}
        </div>

        {/* Authentic ClipInspectorView Replica Card */}
        <div className="nv-card-light mx-auto max-w-4xl overflow-hidden rounded-[26px]">
          <div className="p-5 sm:p-7">
            {/* Inspector Header */}
            <div className="flex flex-wrap items-center justify-between gap-4">
              <div className="flex items-center gap-3.5">
                <span
                  style={{ backgroundColor: `${activeMeta.color}1C`, color: activeMeta.color }}
                  className="inline-flex h-11 w-11 items-center justify-center rounded-xl"
                >
                  {tab === "jwt" ? (
                    <KeyRound size={20} aria-hidden="true" />
                  ) : tab === "url" ? (
                    <Link2 size={20} aria-hidden="true" />
                  ) : tab === "color" ? (
                    <Palette size={20} aria-hidden="true" />
                  ) : tab === "shell" ? (
                    <Terminal size={20} aria-hidden="true" />
                  ) : tab === "media" ? (
                    <ScanText size={20} aria-hidden="true" />
                  ) : (
                    <Code2 size={20} aria-hidden="true" />
                  )}
                </span>
                <div>
                  <h3 className="text-lg font-bold text-slate-900">
                    {tab === "json"
                      ? "JSON Response"
                      : tab === "jwt"
                        ? "Bearer Token (JWT)"
                        : tab === "url"
                          ? "Apple CryptoKit Docs"
                          : tab === "color"
                            ? "#2563EB · Royal Blue"
                            : tab === "code"
                              ? "NotchShape.swift"
                              : tab === "shell"
                                ? "Release Package Command"
                                : tab === "base64"
                                  ? "Base64 Payload"
                                  : tab === "uuid"
                                    ? "UUID & Unix Timestamp"
                                    : "Screenshot OCR & PDF"}
                  </h3>
                  <p className="text-xs text-slate-500">Local inspection · Zero uploads</p>
                </div>
              </div>

              <div className="flex items-center gap-2">
                <button
                  type="button"
                  onClick={triggerCopied}
                  className="inline-flex h-8 items-center gap-1.5 rounded-lg bg-[#2563EB] px-3.5 text-xs font-semibold text-white shadow-sm shadow-blue-600/25 hover:bg-[#1D4ED8]"
                >
                  {copiedFlag ? <Check size={13} /> : <Copy size={13} />}
                  <span>{copiedFlag ? "Copied" : "Copy"}</span>
                  <span className="font-mono text-[10px] opacity-75">⌘C</span>
                </button>
              </div>
            </div>

            {/* Dynamic Type-Specific Preview Body */}
            <div className="mt-5 min-h-[250px]">
              <AnimatePresence mode="wait">
                <motion.div
                  key={tab}
                  initial={{ opacity: 0, y: 10 }}
                  animate={{ opacity: 1, y: 0 }}
                  exit={{ opacity: 0, y: -8 }}
                  transition={{ duration: 0.22 }}
                >
                  {tab === "json" && (
                    <div className="rounded-2xl border border-slate-200 bg-[#F8FAFE] p-4">
                      <div className="mb-3 flex flex-wrap items-center justify-between gap-2">
                        <div className="flex items-center gap-2">
                          <span className="rounded-full bg-[#10B981]/14 px-2.5 py-0.5 font-mono text-[10.5px] font-bold text-[#059669]">
                            Valid JSON
                          </span>
                          <span className="font-mono text-[11px] text-slate-500">5 keys</span>
                        </div>
                        <div className="inline-flex flex-wrap rounded-lg border border-slate-200 bg-white p-0.5 text-[11px] font-semibold">
                          {(["pretty", "tree", "ts", "swift"] as const).map((m) => (
                            <button
                              key={m}
                              type="button"
                              onClick={() => setJsonMode(m)}
                              className={`rounded-md px-2.5 py-1 capitalize transition-colors ${
                                jsonMode === m
                                  ? "bg-[#2563EB] text-white"
                                  : "text-slate-600 hover:text-slate-900"
                              }`}
                            >
                              {m === "ts" ? "→ TypeScript" : m === "swift" ? "→ Swift" : m}
                            </button>
                          ))}
                        </div>
                      </div>

                      {jsonMode === "tree" ? (
                        <div className="rounded-xl bg-white p-4 font-mono text-xs text-slate-800 ring-1 ring-slate-200/80">
                          <button
                            type="button"
                            onClick={() => setTreeOpen((v) => !v)}
                            className="inline-flex items-center gap-1 font-bold text-slate-900"
                          >
                            <ChevronRight
                              size={14}
                              className={`transition-transform ${treeOpen ? "rotate-90" : ""}`}
                            />
                            root <span className="font-normal text-slate-400">{"{5 keys}"}</span>
                          </button>
                          {treeOpen && (
                            <div className="ml-5 mt-2 space-y-1.5 border-l border-slate-200 pl-3">
                              <div><span className="text-[#4F46E5]">&quot;version&quot;</span>: <span className="text-[#059669]">&quot;{version}&quot;</span></div>
                              <div><span className="text-[#4F46E5]">&quot;storage&quot;</span>: <span className="text-[#059669]">&quot;local&quot;</span></div>
                              <div><span className="text-[#4F46E5]">&quot;encrypted&quot;</span>: <span className="text-[#2563EB]">true</span></div>
                              <div><span className="text-[#4F46E5]">&quot;itemsCount&quot;</span>: <span className="text-[#D97706]">48</span></div>
                              <div><span className="text-[#4F46E5]">&quot;presets&quot;</span>: <span className="text-slate-500">[&quot;Mini&quot;, &quot;Standard&quot;, &quot;Wide&quot;]</span></div>
                            </div>
                          )}
                        </div>
                      ) : (
                        <pre
                          tabIndex={0}
                          role="region"
                          aria-label="Formatted JSON or generated model code"
                          className="overflow-x-auto rounded-xl bg-[#0F172A] p-4 font-mono text-xs leading-relaxed text-slate-100"
                        >
                          <code>
                            {jsonMode === "ts"
                              ? SAMPLE_TS_MODEL
                              : jsonMode === "swift"
                                ? SAMPLE_SWIFT_MODEL
                                : `{
  "version": "${version}",
  "storage": "local",
  "encrypted": true,
  "itemsCount": 48,
  "presets": ["Mini", "Standard", "Wide"]
}`}
                          </code>
                        </pre>
                      )}
                    </div>
                  )}

                  {tab === "jwt" && (
                    <div className="space-y-3 rounded-2xl border border-slate-200 bg-[#F8FAFE] p-4">
                      <div className="flex flex-wrap items-center gap-2">
                        <span className="rounded-full bg-[#10B981]/15 px-2.5 py-0.5 text-[11px] font-bold text-[#059669]">
                          Valid Expiry
                        </span>
                        <span className="rounded-full bg-slate-200/80 px-2.5 py-0.5 font-mono text-[10.5px] text-slate-700">
                          alg: HS256
                        </span>
                        <span className="rounded-full bg-slate-200/80 px-2.5 py-0.5 font-mono text-[10.5px] text-slate-700">
                          sub: dev_01
                        </span>
                        <span className="rounded-full bg-slate-200/80 px-2.5 py-0.5 font-mono text-[10.5px] text-slate-700">
                          3 segments
                        </span>
                      </div>

                      <div className="flex items-center gap-2 rounded-xl border border-amber-400/45 bg-amber-50 px-3.5 py-2.5 text-xs font-medium text-amber-900">
                        <AlertTriangle size={14} className="shrink-0 text-amber-600" aria-hidden="true" />
                        <span>Decoding does not verify signature — never transmit externally</span>
                      </div>

                      <div className="grid gap-3 sm:grid-cols-2">
                        <pre className="overflow-x-auto rounded-xl bg-[#0F172A] p-3.5 font-mono text-[11.5px] text-slate-100">
                          <code className="block">
                            <span className="mb-1 block text-[9.5px] font-bold tracking-wider text-slate-400">HEADER</span>
                            {`{
  "alg": "HS256",
  "typ": "JWT"
}`}
                          </code>
                        </pre>
                        <pre className="overflow-x-auto rounded-xl bg-[#0F172A] p-3.5 font-mono text-[11.5px] text-slate-100">
                          <code className="block">
                            <span className="mb-1 block text-[9.5px] font-bold tracking-wider text-slate-400">PAYLOAD</span>
                            {`{
  "sub": "dev_01",
  "scope": "local:demo",
  "exp": 1829491200
}`}
                          </code>
                        </pre>
                      </div>
                    </div>
                  )}

                  {tab === "url" && (
                    <div className="rounded-2xl border border-slate-200 bg-[#F8FAFE] p-5">
                      <div className="flex flex-col gap-5 sm:flex-row sm:items-start sm:justify-between">
                        <div className="min-w-0 flex-1 space-y-3">
                          <div className="flex items-center gap-2.5">
                            <span className="inline-flex h-9 w-9 items-center justify-center rounded-xl bg-[#2563EB]/12 font-bold text-[#2563EB]">
                              A
                            </span>
                            <div>
                              <div className="text-sm font-bold text-slate-900">developer.apple.com</div>
                              <div className="inline-flex items-center gap-1 text-[11px] font-medium text-[#059669]">
                                <Lock size={10} aria-hidden="true" /> HTTPS Secure · {urlClean ? "0 params" : "3 tracking params"}
                              </div>
                            </div>
                          </div>

                          <div className="overflow-x-auto rounded-xl border border-slate-200 bg-white px-3.5 py-2.5 font-mono text-xs text-slate-800">
                            {urlClean ? SAMPLE_URL_CLEAN : SAMPLE_URL_DIRTY}
                          </div>

                          <div className="flex flex-wrap gap-2">
                            <button
                              type="button"
                              onClick={() => setUrlClean((v) => !v)}
                              className="rounded-full bg-[#2563EB] px-3.5 py-1.5 text-xs font-semibold text-white hover:bg-[#1D4ED8]"
                            >
                              {urlClean ? "Restore Query" : "Strip Tracking"}
                            </button>
                            <button
                              type="button"
                              onClick={() => setShowQr((v) => !v)}
                              className="inline-flex items-center gap-1.5 rounded-full border border-slate-300 bg-white px-3.5 py-1.5 text-xs font-semibold text-slate-700 hover:border-[#2563EB]/40"
                            >
                              <QrCode size={13} aria-hidden="true" />
                              {showQr ? "Hide QR Code" : "Generate QR Code"}
                            </button>
                          </div>
                        </div>

                        {showQr && (
                          <div className="flex flex-col items-center gap-1.5">
                            <MiniQrSvg />
                            <span className="font-mono text-[10px] text-slate-500">CoreImage QR</span>
                          </div>
                        )}
                      </div>
                    </div>
                  )}

                  {tab === "color" && (
                    <div className="rounded-2xl border border-slate-200 bg-[#F8FAFE] p-5">
                      <div className="flex h-32 w-full flex-col items-center justify-center rounded-2xl bg-[#2563EB] text-white shadow-inner">
                        <span className="text-4xl font-bold tracking-tight">Aa</span>
                        <span className="mt-1 font-mono text-sm font-semibold">{activeColorValue}</span>
                      </div>
                      <div className="mt-4 flex flex-wrap items-center justify-between gap-3">
                        <div className="flex flex-wrap gap-2">
                          <span className="rounded-full bg-[#10B981]/15 px-3 py-1 text-xs font-bold text-[#059669]">
                            WCAG AA (5.17:1)
                          </span>
                          <span className="rounded-full bg-slate-200/80 px-3 py-1 font-mono text-xs text-slate-700">
                            White 5.17:1
                          </span>
                          <span className="rounded-full bg-slate-200/80 px-3 py-1 font-mono text-xs text-slate-700">
                            Black 4.06:1
                          </span>
                        </div>
                        <div className="inline-flex rounded-lg border border-slate-200 bg-white p-0.5 text-xs font-semibold">
                          {(["hex", "rgb", "hsl"] as const).map((fmt) => (
                            <button
                              key={fmt}
                              type="button"
                              onClick={() => setColorFmt(fmt)}
                              className={`rounded-md px-3 py-1 uppercase ${
                                colorFmt === fmt ? "bg-[#2563EB] text-white" : "text-slate-600"
                              }`}
                            >
                              {fmt}
                            </button>
                          ))}
                        </div>
                      </div>
                    </div>
                  )}

                  {tab === "code" && (
                    <div className="rounded-2xl border border-slate-200 bg-[#F8FAFE] p-4">
                      <div className="mb-3 flex items-center justify-between">
                        <span className="rounded-full bg-[#7C3AED]/15 px-2.5 py-0.5 font-mono text-[10.5px] font-bold text-[#6D28D9]">
                          SWIFT · 6 lines
                        </span>
                        <button
                          type="button"
                          onClick={() => setCodeDiff((v) => !v)}
                          className="rounded-full border border-slate-300 bg-white px-3 py-1 text-xs font-semibold text-slate-700 hover:border-[#2563EB]/40"
                        >
                          {codeDiff ? "Source View" : "Diff vs Previous"}
                        </button>
                      </div>
                      <pre className="overflow-x-auto rounded-xl bg-[#0F172A] p-4 font-mono text-xs leading-relaxed text-slate-100">
                        <code>
                          {codeDiff
                            ? `  public struct NotchShape: InsettableShape {
-     public var bottomCornerRadius: CGFloat = 14
+     public var bottomCornerRadius: CGFloat = 20
      public var topShoulderRadius: CGFloat = 10
  }`
                            : `public struct NotchShape: InsettableShape {
    public var topShoulderRadius: CGFloat = 10
    public var bottomCornerRadius: CGFloat = 20

    public func path(in rect: CGRect) -> Path { ... }
}`}
                        </code>
                      </pre>
                    </div>
                  )}

                  {tab === "shell" && (
                    <div className="space-y-3">
                      <div className="rounded-2xl border border-white/10 bg-[#141820] p-5 font-mono text-sm text-slate-100 shadow-inner">
                        <div className="flex items-start gap-2.5">
                          <span className="font-bold text-[#10B981]">$</span>
                          <code className="break-all">swift test &amp;&amp; ./scripts/package-app.sh</code>
                        </div>
                      </div>
                      <div className="flex flex-wrap gap-2">
                        <span className="rounded-full bg-[#10B981]/14 px-3 py-1 text-xs font-semibold text-[#059669]">
                          Safety: Local build only
                        </span>
                        <span className="rounded-full bg-slate-200/80 px-3 py-1 text-xs font-medium text-slate-700">
                          Flags explained on-device
                        </span>
                      </div>
                    </div>
                  )}

                  {tab === "base64" && (
                    <div className="space-y-3 rounded-2xl border border-slate-200 bg-[#F8FAFE] p-4">
                      <div className="flex items-center gap-2">
                        <span className="rounded-full bg-[#10B981]/15 px-2.5 py-0.5 text-[11px] font-bold text-[#059669]">
                          Valid Base64
                        </span>
                        <span className="font-mono text-xs text-slate-500">24 decoded bytes</span>
                      </div>
                      <div className="rounded-xl bg-white p-3.5 font-mono text-xs text-slate-600 ring-1 ring-slate-200">
                        Tm90Y2hWYXVsdCBsb2NhbC1maXJzdA==
                      </div>
                      <div className="rounded-xl bg-[#0F172A] p-3.5 font-mono text-xs text-[#6EE7B7]">
                        <span className="mb-1 block text-[9.5px] font-bold tracking-wider text-slate-400">
                          DECODED UTF-8
                        </span>
                        NotchVault local-first
                      </div>
                    </div>
                  )}

                  {tab === "uuid" && (
                    <div className="grid gap-3 rounded-2xl border border-slate-200 bg-[#F8FAFE] p-5 sm:grid-cols-2">
                      <div className="rounded-xl bg-white p-4 ring-1 ring-slate-200">
                        <div className="mb-1 text-[10.5px] font-bold uppercase tracking-wider text-slate-500">
                          UUID v4
                        </div>
                        <div className="break-all font-mono text-xs font-semibold text-slate-900">
                          {uuidVal}
                        </div>
                        <button
                          type="button"
                          onClick={regenUuid}
                          className="mt-3 inline-flex items-center gap-1.5 rounded-full bg-[#2563EB]/10 px-3 py-1 text-xs font-semibold text-[#2563EB] hover:bg-[#2563EB]/20"
                        >
                          <RefreshCw size={12} aria-hidden="true" />
                          Generate New
                        </button>
                      </div>
                      <div className="rounded-xl bg-white p-4 ring-1 ring-slate-200">
                        <div className="mb-1 inline-flex items-center gap-1 text-[10.5px] font-bold uppercase tracking-wider text-slate-500">
                          <Clock size={11} aria-hidden="true" /> Unix Timestamp
                        </div>
                        <div className="font-mono text-sm font-bold text-slate-900">1798179487</div>
                        <div className="mt-1 font-mono text-xs text-[#059669]">
                          2026-12-25 · 06:18:07 UTC
                        </div>
                        <div className="mt-0.5 text-[11px] text-slate-500">Seconds → Local &amp; ISO 8601</div>
                      </div>
                    </div>
                  )}

                  {tab === "media" && (
                    <div className="grid gap-4 rounded-2xl border border-slate-200 bg-[#F8FAFE] p-5 sm:grid-cols-2">
                      {/* Image OCR animated scan card */}
                      <div className="relative overflow-hidden rounded-xl border border-slate-200 bg-[#0F172A] p-4 text-white">
                        <div
                          aria-hidden="true"
                          className="ocr-scan-beam pointer-events-none absolute inset-x-0 top-0 h-[2px] bg-gradient-to-r from-transparent via-[#38BDF8] to-transparent shadow-[0_0_16px_3px_rgba(56,189,248,0.85)]"
                        />
                        <div className="mb-2 flex items-center justify-between text-[10.5px] text-slate-400">
                          <span className="inline-flex items-center gap-1 font-semibold text-[#38BDF8]">
                            <ScanText size={12} aria-hidden="true" /> Apple Vision OCR
                          </span>
                          <span className="font-mono">1280×720 · PNG</span>
                        </div>
                        <div className="rounded-lg border border-white/10 bg-white/5 p-3 font-mono text-[11px] text-slate-200">
                          &quot;AES-256-GCM key stored in Keychain&quot;
                        </div>
                        <p className="mt-2.5 text-[10.5px] text-slate-400">
                          Text extracted locally from copied screenshots.
                        </p>
                      </div>

                      {/* PDF preview card */}
                      <div className="flex items-start gap-3.5 rounded-xl border border-slate-200 bg-white p-4">
                        <span className="inline-flex h-16 w-12 shrink-0 flex-col items-center justify-center rounded-lg border border-red-200 bg-red-50 text-[#EF4444]">
                          <FileText size={20} aria-hidden="true" />
                          <span className="mt-0.5 font-mono text-[8.5px] font-bold">PDF</span>
                        </span>
                        <div className="min-w-0">
                          <div className="truncate text-sm font-bold text-slate-900">
                            Security-Spec.pdf
                          </div>
                          <div className="mt-1 flex flex-wrap gap-1.5 text-[10.5px] text-slate-600">
                            <span className="rounded-full bg-slate-100 px-2 py-0.5">12 pages</span>
                            <span className="rounded-full bg-slate-100 px-2 py-0.5 font-mono">1.4 MB</span>
                          </div>
                          <p className="mt-2 text-[11px] text-slate-500">
                            Instant PDFKit thumbnail + text preview.
                          </p>
                        </div>
                      </div>
                    </div>
                  )}
                </motion.div>
              </AnimatePresence>
            </div>

            {/* Authentic Pastel-Bordered On-Device Intelligence Card */}
            <div className="nv-ai-border mt-4 flex flex-wrap items-center justify-between gap-3 rounded-2xl px-4 py-3">
              <div className="flex items-center gap-2.5">
                <span className="inline-flex h-8 w-8 items-center justify-center rounded-lg bg-gradient-to-br from-[#2563EB] via-[#4F46E5] to-[#7C3AED] text-white">
                  <Sparkles size={15} aria-hidden="true" />
                </span>
                <div>
                  <div className="text-xs font-bold text-slate-900">On-Device Intelligence</div>
                  <div className="text-[11px] text-slate-500">
                    Smart Title · Explain · Ask AI · Redact · Accessibility Check
                  </div>
                </div>
              </div>
              <span className="rounded-full bg-[#2563EB]/10 px-2.5 py-1 font-mono text-[10px] font-bold text-[#2563EB]">
                OFF FOR VAULT
              </span>
            </div>
          </div>
        </div>

        {/* All 19 Auto-Detected Content Types Ticker */}
        <div className="mt-12">
          <div className="mb-3 flex items-center justify-between px-1">
            <span className="font-mono text-[11px] font-semibold uppercase tracking-[0.14em] text-slate-500">
              All 19 Auto-Detected Types
            </span>
            <button
              type="button"
              onClick={() => setTickerPlaying((v) => !v)}
              className="inline-flex items-center gap-1.5 rounded-full border border-slate-300 bg-white px-3 py-1 text-[11px] font-medium text-slate-700 hover:border-[#2563EB]/40"
            >
              {tickerPlaying ? (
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
          <div className="marquee-fade-x overflow-hidden">
            <div
              className="marquee-track marquee-track-fast flex gap-2"
              data-paused={tickerPlaying ? "false" : "true"}
            >
              {[...CONTENT_KINDS, ...CONTENT_KINDS].map((kind, i) => (
                <span
                  key={`${kind.short}-${i}`}
                  className="inline-flex shrink-0 items-center gap-2 rounded-full border border-slate-200/90 bg-white px-3 py-1.5 text-xs font-semibold text-slate-800 shadow-xs"
                >
                  <span
                    style={{ backgroundColor: kind.color }}
                    className="h-2 w-2 rounded-full"
                    aria-hidden="true"
                  />
                  <span className="font-mono text-[10px] font-bold text-slate-500">{kind.short}</span>
                  <span>{kind.name}</span>
                </span>
              ))}
            </div>
          </div>
        </div>
      </div>
    </section>
  );
}
