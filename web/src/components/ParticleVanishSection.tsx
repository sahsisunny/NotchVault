"use client";

import { useEffect, useRef, useState } from "react";
import { Moon, RotateCcw, Sun, Trash2 } from "lucide-react";

interface VanishItem {
  id: string;
  seed: number;
  badge: string;
  color: string;
  title: string;
  app: string;
}

const INITIAL_ITEMS: VanishItem[] = [
  { id: "v1", seed: 101, badge: "SQL", color: "#0A84FF", title: "DELETE FROM temp_tokens WHERE expired = true;", app: "TablePlus" },
  { id: "v2", seed: 202, badge: "JSON", color: "#30D158", title: '{ "debug": true, "traceId": "9f2a10" }', app: "Proxyman" },
  { id: "v3", seed: 303, badge: "URL", color: "#5AC8FA", title: "https://localhost:3000/callback?code=temp", app: "Safari" },
  { id: "v4", seed: 404, badge: "SHELL", color: "#FF9F0A", title: "rm -rf .build && swift build", app: "Terminal" },
];

function makeRng(seed: number) {
  let state = BigInt(seed);
  const mask = (BigInt(1) << BigInt(64)) - BigInt(1);
  return () => {
    state = (state + BigInt("0x9E3779B97F4A7C15")) & mask;
    let z = state;
    z = ((z ^ (z >> BigInt(30))) * BigInt("0xBF58476D1CE4E5B9")) & mask;
    z = ((z ^ (z >> BigInt(27))) * BigInt("0x94D049BB133111EB")) & mask;
    return Number((z ^ (z >> BigInt(31))) >> BigInt(11)) / Number(BigInt(1) << BigInt(53));
  };
}

function VanishRow({
  item,
  darkMode,
  onRemoved,
}: {
  item: VanishItem;
  darkMode: boolean;
  onRemoved: (id: string) => void;
}) {
  const [deleting, setDeleting] = useState(false);
  const canvasRef = useRef<HTMLCanvasElement | null>(null);
  const cardRef = useRef<HTMLDivElement | null>(null);
  const darkModeRef = useRef(darkMode);

  useEffect(() => {
    darkModeRef.current = darkMode;
  }, [darkMode]);

  useEffect(() => {
    if (!deleting) return;

    const reduce = window.matchMedia("(prefers-reduced-motion: reduce)").matches;
    if (reduce) {
      const t = window.setTimeout(() => onRemoved(item.id), 160);
      return () => window.clearTimeout(t);
    }

    const canvas = canvasRef.current;
    const card = cardRef.current;
    if (!canvas || !card) return;

    const rect = card.getBoundingClientRect();
    const w = Math.max(200, Math.round(rect.width));
    const h = Math.max(52, Math.round(rect.height));
    const bleed = 38;
    const totalW = w + bleed * 2;
    const totalH = h + bleed * 2;
    const dpr = Math.min(window.devicePixelRatio || 1, 2);

    canvas.width = totalW * dpr;
    canvas.height = totalH * dpr;
    const ctx = canvas.getContext("2d");
    if (!ctx) return;
    ctx.setTransform(dpr, 0, 0, dpr, 0, 0);

    const rng = makeRng(item.seed);
    // Exact color roles from ParticleVanishEffect.swift:
    // Dark mode: champagne gold stardust; Light mode: obsidian ink + royal blue sparkles
    const palette = darkModeRef.current
      ? ["#FCD34D", "#F59E0B", "#D97706", "#FEF08A", "#FFFBEB"]
      : ["#0F172A", "#1E293B", "#2563EB", "#475569", "#4F46E5"];

    const particles = Array.from({ length: 170 }, () => {
      const ox = rng();
      const oy = 0.06 + rng() * 0.88;
      const birth = Math.max(0, Math.min(0.64, ox * 0.56 + (rng() * 0.07 - 0.025)));
      const life = Math.min(0.32 + rng() * 0.16, Math.max(0.24, 0.98 - birth));
      const isLarge = rng() > 0.78;
      const size = isLarge ? 2.6 + rng() * 1.8 : 1.3 + rng() * 1.2;
      const verticalBias = (oy - 0.5) * 24;
      const rolePick = rng();
      const role =
        rolePick < 0.34 ? 0 : rolePick < 0.62 ? 1 : rolePick < 0.8 ? 2 : rolePick < 0.91 ? 3 : 4;
      return {
        ox,
        oy,
        birth,
        life,
        size,
        dx: 12 + rng() * 44,
        dy: -32 + rng() * 26 + verticalBias,
        swirlAmp: 2.5 + rng() * 6.5,
        swirlFreq: 0.9 + rng() * 1.3,
        phase: rng() * Math.PI * 2,
        rot: rng() * Math.PI * 2,
        rotSpeed: -3.6 + rng() * 7.2,
        isSquare: rng() > 0.52,
        color: palette[role],
        maxAlpha: 0.72 + rng() * 0.28,
      };
    });

    const duration = 760;
    const start = performance.now();
    let rafId = 0;

    const tick = (now: number) => {
      const progress = Math.min(1, (now - start) / duration);
      ctx.clearRect(0, 0, totalW, totalH);

      const front = Math.min(1.18, (progress / 0.62) * 1.18 - 0.04);
      const maskPct = Math.max(0, Math.min(100, front * 100));
      card.style.maskImage = `linear-gradient(90deg, transparent ${maskPct - 14}%, rgba(0,0,0,0.45) ${maskPct}%, #000 ${maskPct + 12}%)`;
      card.style.webkitMaskImage = card.style.maskImage;
      if (progress > 0.62) {
        card.style.opacity = String(Math.max(0, 1 - (progress - 0.62) / 0.14));
      }

      for (const p of particles) {
        const local = (progress - p.birth) / p.life;
        if (local <= 0 || local >= 1) continue;
        const travel = 1 - Math.pow(1 - local, 2.25);
        const swirl = Math.sin(local * p.swirlFreq * Math.PI * 2 + p.phase) * p.swirlAmp * local;
        const px = bleed + p.ox * w + p.dx * travel + swirl;
        const py = bleed + p.oy * h + p.dy * travel - local * local * 12;
        const shrink = Math.max(0.18, 1 - Math.pow(local, 1.15) * 0.82);
        const dim = p.size * (local < 0.08 ? 0.75 + (local / 0.08) * 0.35 : 1.08) * shrink;
        const alpha = p.maxAlpha * Math.min(1, local / 0.06) * Math.pow(1 - local, 1.55);

        ctx.save();
        ctx.globalAlpha = Math.max(0, Math.min(1, alpha));
        ctx.fillStyle = p.color;
        if (p.isSquare) {
          ctx.translate(px, py);
          ctx.rotate(p.rot + p.rotSpeed * local);
          ctx.beginPath();
          ctx.roundRect(-dim / 2, -dim / 2, dim, dim, dim * 0.22);
          ctx.fill();
        } else {
          ctx.beginPath();
          ctx.arc(px, py, dim / 2, 0, Math.PI * 2);
          ctx.fill();
        }
        ctx.restore();
      }

      if (progress < 1) {
        rafId = requestAnimationFrame(tick);
      } else {
        onRemoved(item.id);
      }
    };

    rafId = requestAnimationFrame(tick);
    return () => cancelAnimationFrame(rafId);
  }, [deleting, item.id, item.seed, onRemoved]);

  return (
    <div className="relative w-full min-w-0">
      <div
        ref={cardRef}
        className={`flex w-full min-w-0 items-center gap-3 rounded-2xl border px-3.5 py-3 transition-colors sm:px-4 sm:py-3.5 ${
          darkMode
            ? "border-white/10 bg-[#171D2B] text-white"
            : "border-slate-200/90 bg-white text-slate-900 shadow-xs"
        }`}
      >
        <span
          style={{ backgroundColor: `${item.color}22`, color: item.color }}
          className="inline-flex h-9 w-9 shrink-0 items-center justify-center rounded-xl font-mono text-[9.5px] font-bold"
        >
          {item.badge}
        </span>
        <div className="min-w-0 flex-1">
          <div className="truncate font-mono text-xs font-medium sm:text-[13px]">{item.title}</div>
          <div className={`text-[11px] ${darkMode ? "text-slate-400" : "text-slate-500"}`}>
            {item.app} · Click trash to vanish
          </div>
        </div>
        <button
          type="button"
          disabled={deleting}
          onClick={() => setDeleting(true)}
          aria-label={`Delete ${item.title} with particle vanish effect`}
          className="inline-flex h-9 w-9 shrink-0 items-center justify-center rounded-xl bg-[#F43F5E]/12 text-[#F43F5E] transition-colors hover:bg-[#F43F5E] hover:text-white disabled:opacity-40"
        >
          <Trash2 size={15} aria-hidden="true" />
        </button>
      </div>
      {deleting && (
        <canvas
          ref={canvasRef}
          aria-hidden="true"
          className="pointer-events-none absolute -inset-[38px] z-20 h-[calc(100%+76px)] w-[calc(100%+76px)]"
        />
      )}
    </div>
  );
}

export function ParticleVanishSection() {
  const [items, setItems] = useState<VanishItem[]>(INITIAL_ITEMS);
  const [darkMode, setDarkMode] = useState(true);

  const handleRemove = (id: string) => {
    setItems((prev) => prev.filter((x) => x.id !== id));
  };

  return (
    <section
      aria-label="Particle Vanish delete animation"
      className={`overflow-x-clip px-4 py-20 transition-colors duration-300 sm:px-6 lg:px-8 ${
        darkMode ? "bg-[#0B0F19] text-white" : "bg-[#F8FAFE] text-slate-900"
      }`}
    >
      <div className="mx-auto grid max-w-5xl grid-cols-1 items-center gap-10 lg:grid-cols-[minmax(0,0.9fr)_minmax(0,1.1fr)]">
        <div className="scroll-reveal-band min-w-0">
          <p
            className={`mb-3 font-mono text-[11.5px] font-semibold uppercase tracking-[0.16em] ${
              darkMode ? "text-[#FCD34D]" : "text-[#2563EB]"
            }`}
          >
            Particle Vanish
          </p>
          <h2 className="text-[clamp(1.9rem,4vw,2.9rem)] font-extrabold leading-[1.06] tracking-[-0.036em]">
            Delete into dust.
          </h2>
          <p className={`mt-3 text-base ${darkMode ? "text-slate-400" : "text-slate-600"}`}>
            Optional effect (None by default) · 170 seeded particles. Gold stardust in dark mode, obsidian &amp; royal-blue ink in light.
          </p>

          <div className="mt-6 flex flex-wrap gap-2.5">
            <button
              type="button"
              onClick={() => setDarkMode((v) => !v)}
              className={`inline-flex items-center gap-1.5 rounded-full border px-4 py-2 text-xs font-semibold transition-colors ${
                darkMode
                  ? "border-white/15 bg-white/8 text-white hover:bg-white/14"
                  : "border-slate-300 bg-white text-slate-800 hover:border-[#2563EB]/40"
              }`}
            >
              {darkMode ? <Sun size={13} aria-hidden="true" /> : <Moon size={13} aria-hidden="true" />}
              {darkMode ? "Light Ink Sparks" : "Dark Gold Stardust"}
            </button>

            <button
              type="button"
              onClick={() => setItems(INITIAL_ITEMS)}
              className="inline-flex items-center gap-1.5 rounded-full bg-[#2563EB] px-4 py-2 text-xs font-semibold text-white hover:bg-[#1D4ED8]"
            >
              <RotateCcw size={13} aria-hidden="true" />
              Restore Clips
            </button>
          </div>
        </div>

        <div className="min-h-[260px] min-w-0 space-y-2.5">
          {items.length === 0 ? (
            <div
              className={`flex h-[240px] flex-col items-center justify-center rounded-2xl border border-dashed text-center ${
                darkMode ? "border-white/15 text-slate-400" : "border-slate-300 text-slate-500"
              }`}
            >
              <p className="text-sm font-semibold">All clips disintegrated.</p>
              <button
                type="button"
                onClick={() => setItems(INITIAL_ITEMS)}
                className="mt-3 rounded-full bg-[#2563EB] px-4 py-1.5 text-xs font-semibold text-white"
              >
                Restore Stack
              </button>
            </div>
          ) : (
            items.map((item) => (
              <VanishRow
                key={item.id}
                item={item}
                darkMode={darkMode}
                onRemoved={handleRemove}
              />
            ))
          )}
        </div>
      </div>
    </section>
  );
}
