"use client";

import { useEffect, useRef } from "react";
import type { CopyFxId } from "@/lib/data";

export interface CapturePalette {
  primary: string;
  secondary: string;
  tertiary: string;
  highlight: string;
}

export const CAPTURE_PALETTES: Record<string, CapturePalette> = {
  vault: { primary: "#10B981", secondary: "#06B6D4", tertiary: "#34D399", highlight: "#CCFBF1" },
  code: { primary: "#2563EB", secondary: "#7C3AED", tertiary: "#0EA5E9", highlight: "#DBEAFE" },
  json: { primary: "#F59E0B", secondary: "#EA580C", tertiary: "#FCD34D", highlight: "#FEF3C7" },
  image: { primary: "#F43F5E", secondary: "#9333EA", tertiary: "#FB7185", highlight: "#FCE7F3" },
  color: { primary: "#7C3AED", secondary: "#EC4899", tertiary: "#06B6D4", highlight: "#EDE9FE" },
  url: { primary: "#0EA5E9", secondary: "#4F46E5", tertiary: "#22D3EE", highlight: "#E0F2FE" },
  shell: { primary: "#10B981", secondary: "#2563EB", tertiary: "#2DD4BF", highlight: "#D1FAE5" },
  default: { primary: "#2563EB", secondary: "#6366F1", tertiary: "#38BDF8", highlight: "#FFFFFF" },
};

interface Stream {
  startX: number;
  endX: number;
  ctrl1X: number;
  ctrl2X: number;
  startDrop: number;
  tailLength: number;
  width: number;
  delay: number;
  duration: number;
  intensity: number;
  colorRole: number;
}

interface Spark {
  onLeft: boolean;
  edgeT: number;
  startYFrac: number;
  vx: number;
  vy: number;
  size: number;
  delay: number;
  life: number;
  colorRole: number;
}

function makeRng(seed: number) {
  let state = BigInt(seed === 0 ? 0x9e3779 : Math.abs(seed));
  const mask = (BigInt(1) << BigInt(64)) - BigInt(1);
  return () => {
    state = (state + BigInt("0x9E3779B97F4A7C15")) & mask;
    let z = state;
    z = ((z ^ (z >> BigInt(30))) * BigInt("0xBF58476D1CE4E5B9")) & mask;
    z = ((z ^ (z >> BigInt(27))) * BigInt("0x94D049BB133111EB")) & mask;
    return Number((z ^ (z >> BigInt(31))) >> BigInt(11)) / Number(BigInt(1) << BigInt(53));
  };
}

function cubicBezier(u: number, p0x: number, p0y: number, c1x: number, c1y: number, c2x: number, c2y: number, p3x: number, p3y: number) {
  const inv = 1 - u;
  return {
    x: inv * inv * inv * p0x + 3 * inv * inv * u * c1x + 3 * inv * u * u * c2x + u * u * u * p3x,
    y: inv * inv * inv * p0y + 3 * inv * inv * u * c1y + 3 * inv * u * u * c2y + u * u * u * p3y,
  };
}

function hexToRgba(hex: string, alpha: number): string {
  const clean = hex.replace("#", "");
  const r = parseInt(clean.slice(0, 2), 16) || 37;
  const g = parseInt(clean.slice(2, 4), 16) || 99;
  const b = parseInt(clean.slice(4, 6), 16) || 235;
  return `rgba(${r}, ${g}, ${b}, ${Math.max(0, Math.min(1, alpha)).toFixed(3)})`;
}

interface CaptureFxCanvasProps {
  /** Incrementing counter that fires a fresh capture FX burst. */
  trigger: number;
  style: CopyFxId;
  palette: CapturePalette;
  /** Target notch box width/height inside the centered canvas bleed area. */
  notchWidth: number;
  notchHeight: number;
  className?: string;
}

const DURATION_MS = 1650;
const BLEED_X = 64;
const BLEED_BOTTOM = 84;

/**
 * Faithful HTML5 Canvas port of `Sources/NotchVault/DesignSystem/NotchCaptureEffects.swift`:
 * - aurora: 26 magnetic Bezier comet streams + additive glowing orbs + diagonal glass sheen
 * - contour: racing angular-gradient neon rim + sonar rings + outward sparkles
 * - shockwave: 3 concentric expanding light ripples + bottom halo bloom
 * - minimal: calm hairline shimmer bar + soft bottom tint wash
 */
export function CaptureFxCanvas({
  trigger,
  style,
  palette,
  notchWidth,
  notchHeight,
  className = "",
}: CaptureFxCanvasProps) {
  const canvasRef = useRef<HTMLCanvasElement | null>(null);
  const lastTriggerRef = useRef(0);

  useEffect(() => {
    if (trigger === 0 || trigger === lastTriggerRef.current) return;
    lastTriggerRef.current = trigger;

    const canvas = canvasRef.current;
    if (!canvas) return;
    if (window.matchMedia("(prefers-reduced-motion: reduce)").matches) return;

    const ctx = canvas.getContext("2d");
    if (!ctx) return;

    const totalW = notchWidth + BLEED_X * 2;
    const totalH = notchHeight + BLEED_BOTTOM;
    const dpr = Math.min(window.devicePixelRatio || 1, 2);
    canvas.width = Math.round(totalW * dpr);
    canvas.height = Math.round(totalH * dpr);
    ctx.setTransform(dpr, 0, 0, dpr, 0, 0);

    const rng = makeRng(trigger * 7919 + 42);
    const streams: Stream[] = Array.from({ length: 26 }, () => {
      const startX = -0.08 + rng() * 1.16;
      const endX = 0.2 + rng() * 0.6;
      return {
        startX,
        endX,
        ctrl1X: startX + (rng() - 0.5) * 0.28,
        ctrl2X: endX + (rng() - 0.5) * 0.22,
        startDrop: 24 + rng() * 48,
        tailLength: 0.24 + rng() * 0.26,
        width: 1.4 + rng() * 1.9,
        delay: rng() * 0.22,
        duration: 0.36 + rng() * 0.24,
        intensity: 0.6 + rng() * 0.4,
        colorRole: Math.floor(rng() * 4) % 4,
      };
    });

    const sparks: Spark[] = Array.from({ length: 30 }, (_, i) => {
      const onLeft = i % 2 === 0;
      const speedX = 12 + rng() * 32;
      return {
        onLeft,
        edgeT: 0.05 + rng() * 0.28,
        startYFrac: 0.52 + rng() * 0.45,
        vx: onLeft ? -speedX : speedX,
        vy: 6 + rng() * 20,
        size: 1.6 + rng() * 2.6,
        delay: rng() * 0.14,
        life: 0.42 + rng() * 0.4,
        colorRole: Math.floor(rng() * 3) % 3,
      };
    });

    let rafId = 0;
    const start = performance.now();
    const ox = BLEED_X;
    const w = notchWidth;
    const h = notchHeight;
    const roleColors = [palette.primary, palette.secondary, palette.tertiary, palette.highlight];

    const renderFrame = (now: number) => {
      const elapsed = now - start;
      const progress = Math.min(1, elapsed / DURATION_MS);
      ctx.clearRect(0, 0, totalW, totalH);

      if (style === "aurora") {
        // 1. Additive liquid aurora orbs inside the notch bottom
        ctx.save();
        ctx.beginPath();
        ctx.roundRect(ox + 12, 0, w - 24, h, [0, 0, 22, 22]);
        ctx.clip();
        ctx.globalCompositeOperation = "lighter";

        const fadeIn = Math.min(1, progress / 0.14);
        const fadeOut = progress < 0.56 ? 1 : Math.max(0, 1 - (progress - 0.56) / 0.42);
        const auroraAlpha = fadeIn * fadeOut;

        for (let i = 0; i < 4; i++) {
          const phase = i * 1.55 + progress * Math.PI * 1.6;
          const cx = ox + w * (0.22 + 0.56 * (0.5 + 0.5 * Math.sin(phase)));
          const cy = h - (14 + 16 * (0.5 + 0.5 * Math.cos(phase * 0.9)));
          const r = 38 + 16 * Math.sin(phase * 1.3);
          const alpha = auroraAlpha * (i === 3 ? 0.22 : 0.34);
          const g = ctx.createRadialGradient(cx, cy, 0, cx, cy, r);
          g.addColorStop(0, hexToRgba(roleColors[i], alpha));
          g.addColorStop(0.5, hexToRgba(roleColors[i], alpha * 0.35));
          g.addColorStop(1, hexToRgba(roleColors[i], 0));
          ctx.fillStyle = g;
          ctx.beginPath();
          ctx.arc(cx, cy, r, 0, Math.PI * 2);
          ctx.fill();
        }

        // Diagonal glass sheen sweep
        const sheenT = (progress - 0.22) / 0.44;
        if (sheenT > 0 && sheenT < 1) {
          const sheenX = ox - w * 0.35 + w * 1.7 * sheenT;
          const sheenFade = Math.sin(sheenT * Math.PI);
          ctx.translate(sheenX, h * 0.55);
          ctx.rotate((22 * Math.PI) / 180);
          const sg = ctx.createLinearGradient(-56, 0, 56, 0);
          sg.addColorStop(0, "rgba(255,255,255,0)");
          sg.addColorStop(0.5, `rgba(255,255,255,${(0.24 * sheenFade).toFixed(3)})`);
          sg.addColorStop(0.75, hexToRgba(palette.highlight, 0.16 * sheenFade));
          sg.addColorStop(1, "rgba(255,255,255,0)");
          ctx.fillStyle = sg;
          ctx.fillRect(-56, -h * 1.2, 112, h * 2.4);
        }
        ctx.restore();

        // 2. Magnetic Bezier comet streams flying up into the notch
        ctx.save();
        ctx.globalCompositeOperation = "lighter";
        for (const s of streams) {
          const local = (progress - s.delay) / s.duration;
          if (local <= 0 || local >= 1) continue;
          const headT = Math.pow(local, 0.72);
          const tailT = Math.max(0, headT - s.tailLength * (1 - local * 0.45));

          const p0x = ox + w * s.startX;
          const p0y = h + s.startDrop;
          const c1x = ox + w * s.ctrl1X;
          const c1y = h + s.startDrop * 0.45;
          const c2x = ox + w * s.ctrl2X;
          const c2y = h + 8;
          const p3x = ox + w * s.endX;
          const p3y = h - 2;

          ctx.beginPath();
          for (let step = 0; step <= 10; step++) {
            const u = tailT + (headT - tailT) * (step / 10);
            const pt = cubicBezier(u, p0x, p0y, c1x, c1y, c2x, c2y, p3x, p3y);
            if (step === 0) ctx.moveTo(pt.x, pt.y);
            else ctx.lineTo(pt.x, pt.y);
          }

          const tailPt = cubicBezier(tailT, p0x, p0y, c1x, c1y, c2x, c2y, p3x, p3y);
          const headPt = cubicBezier(headT, p0x, p0y, c1x, c1y, c2x, c2y, p3x, p3y);
          const alpha = Math.sin(local * Math.PI) * s.intensity;
          const color = roleColors[s.colorRole];

          const lg = ctx.createLinearGradient(tailPt.x, tailPt.y, headPt.x, headPt.y);
          lg.addColorStop(0, "rgba(255,255,255,0)");
          lg.addColorStop(0.65, hexToRgba(color, alpha * 0.85));
          lg.addColorStop(1, hexToRgba(palette.highlight, alpha));
          ctx.strokeStyle = lg;
          ctx.lineWidth = s.width;
          ctx.lineCap = "round";
          ctx.stroke();

          ctx.fillStyle = hexToRgba(palette.highlight, alpha);
          ctx.beginPath();
          ctx.arc(headPt.x, headPt.y, s.width * 1.15, 0, Math.PI * 2);
          ctx.fill();
        }

        // Bottom impact flare
        const impactT = (progress - 0.18) / 0.42;
        if (impactT > 0 && impactT < 1) {
          const flare = Math.sin(impactT * Math.PI);
          const fx = ox + w * 0.5;
          const fy = h - 2;
          const rx = w * (0.28 + impactT * 0.16);
          const fg = ctx.createRadialGradient(fx, fy, 0, fx, fy, rx);
          fg.addColorStop(0, hexToRgba(palette.highlight, 0.52 * flare));
          fg.addColorStop(0.45, hexToRgba(palette.primary, 0.28 * flare));
          fg.addColorStop(1, "rgba(0,0,0,0)");
          ctx.fillStyle = fg;
          ctx.fillRect(fx - rx, fy - 16, rx * 2, 34);
        }
        ctx.restore();
      } else if (style === "contour") {
        const fadeIn = Math.min(1, progress / 0.08);
        const fadeOut = progress < 0.45 ? 1 : Math.max(0, 1 - (progress - 0.45) / 0.48);
        const strokeAlpha = fadeIn * fadeOut;

        // Racing perimeter rim + soft glow
        const angle = progress * Math.PI * 2.5 - Math.PI / 2;
        ctx.save();
        const cx = ox + w / 2;
        const cy = h / 2;
        const grad = ctx.createLinearGradient(
          cx + Math.cos(angle) * (w * 0.55),
          cy + Math.sin(angle) * (h * 0.8),
          cx - Math.cos(angle) * (w * 0.55),
          cy - Math.sin(angle) * (h * 0.8)
        );
        grad.addColorStop(0, hexToRgba(palette.primary, 0.08 * strokeAlpha));
        grad.addColorStop(0.35, hexToRgba(palette.primary, strokeAlpha));
        grad.addColorStop(0.5, hexToRgba(palette.highlight, strokeAlpha));
        grad.addColorStop(0.68, hexToRgba(palette.secondary, strokeAlpha));
        grad.addColorStop(1, hexToRgba(palette.primary, 0.08 * strokeAlpha));

        ctx.strokeStyle = grad;
        ctx.lineWidth = 6;
        ctx.filter = "blur(5px)";
        ctx.beginPath();
        ctx.roundRect(ox + 12, 0, w - 24, h, [0, 0, 20, 20]);
        ctx.stroke();

        ctx.filter = "none";
        ctx.lineWidth = 2.2;
        ctx.beginPath();
        ctx.roundRect(ox + 12, 0, w - 24, h, [0, 0, 20, 20]);
        ctx.stroke();

        // Bottom pulse bar
        const barP = Math.min(1, progress / 0.34);
        const barFade = progress < 0.45 ? 1 : Math.max(0, 1 - (progress - 0.45) / 0.4);
        const barW = w * 0.68 * (1 - Math.pow(1 - barP, 2.6));
        ctx.fillStyle = hexToRgba(palette.highlight, barFade * fadeIn);
        ctx.beginPath();
        ctx.roundRect(cx - barW / 2, h - 2.5, Math.max(8, barW), 2.5, 2);
        ctx.fill();

        // Sonar rings
        for (let wi = 0; wi < 2; wi++) {
          const local = (progress - wi * 0.14) / 0.6;
          if (local <= 0 || local >= 1) continue;
          const r = 8 + local * 30;
          const a = (1 - local) * (1 - local) * (wi === 0 ? 0.62 : 0.4);
          ctx.strokeStyle = hexToRgba(wi === 0 ? palette.highlight : palette.primary, a);
          ctx.lineWidth = 1.5;
          ctx.beginPath();
          ctx.arc(ox + 44, h - 22, r, 0, Math.PI * 2);
          ctx.stroke();
        }

        // Outward sparks
        for (const sp of sparks) {
          const local = (progress - sp.delay) / sp.life;
          if (local <= 0 || local >= 1) continue;
          const ease = 1 - Math.pow(1 - local, 2.3);
          const sx = ox + (sp.onLeft ? w * sp.edgeT : w * (1 - sp.edgeT));
          const sy = h * sp.startYFrac;
          const px = sx + sp.vx * ease;
          const py = sy + sp.vy * ease + local * local * 7;
          const d = sp.size * (local < 0.12 ? 0.4 + local * 6.5 : 1.2) * (1 - local * 0.72);
          const a = Math.min(1, local / 0.08) * Math.pow(1 - local, 1.5);
          const col = sp.colorRole === 0 ? palette.primary : sp.colorRole === 1 ? palette.secondary : palette.highlight;
          ctx.fillStyle = hexToRgba(col, a);
          ctx.beginPath();
          ctx.arc(px, py, d / 2, 0, Math.PI * 2);
          ctx.fill();
        }
        ctx.restore();
      } else if (style === "shockwave") {
        const cx = ox + w * 0.5;
        const cy = h - 2;

        ctx.save();
        for (let wave = 0; wave < 3; wave++) {
          const local = (progress - wave * 0.14) / 0.74;
          if (local <= 0 || local >= 1) continue;
          const ease = 1 - Math.pow(1 - local, 2.6);
          const rx = w * (0.18 + ease * 0.56);
          const ry = 10 + ease * 36;
          const a = (1 - local) * (1 - local) * (wave === 0 ? 0.78 : wave === 1 ? 0.52 : 0.34);
          const col = wave === 0 ? palette.highlight : wave === 1 ? palette.primary : palette.secondary;
          ctx.strokeStyle = hexToRgba(col, a);
          ctx.lineWidth = 2.4 - wave * 0.5;
          ctx.beginPath();
          ctx.ellipse(cx, cy + ry * 0.18, rx, ry, 0, 0, Math.PI * 2);
          ctx.stroke();
        }

        const bloomFade = Math.sin(Math.min(1, progress / 0.65) * Math.PI);
        if (bloomFade > 0) {
          const r = w * 0.48;
          const bg = ctx.createRadialGradient(cx, cy, 0, cx, cy, r);
          bg.addColorStop(0, hexToRgba(palette.primary, 0.36 * bloomFade));
          bg.addColorStop(0.5, hexToRgba(palette.secondary, 0.16 * bloomFade));
          bg.addColorStop(1, "rgba(0,0,0,0)");
          ctx.fillStyle = bg;
          ctx.fillRect(cx - r, cy - 28, r * 2, 56);
        }
        ctx.restore();
      } else {
        // minimal slide
        const fade = Math.sin(Math.min(1, progress / 0.85) * Math.PI);
        const barT = Math.min(1, progress / 0.36);
        const barW = w * 0.62 * (1 - Math.pow(1 - barT, 3));
        ctx.save();
        const vg = ctx.createLinearGradient(0, 0, 0, h);
        vg.addColorStop(0, "rgba(0,0,0,0)");
        vg.addColorStop(1, hexToRgba(palette.primary, 0.20 * fade));
        ctx.fillStyle = vg;
        ctx.beginPath();
        ctx.roundRect(ox + 12, 0, w - 24, h, [0, 0, 20, 20]);
        ctx.fill();

        ctx.fillStyle = hexToRgba(palette.highlight, 0.9 * fade);
        ctx.beginPath();
        ctx.roundRect(ox + w / 2 - barW / 2, h - 2.5, Math.max(8, barW), 2.5, 2);
        ctx.fill();
        ctx.restore();
      }

      if (progress < 1) {
        rafId = requestAnimationFrame(renderFrame);
      } else {
        ctx.clearRect(0, 0, totalW, totalH);
      }
    };

    rafId = requestAnimationFrame(renderFrame);
    return () => cancelAnimationFrame(rafId);
  }, [trigger, style, palette, notchWidth, notchHeight]);

  return (
    <canvas
      ref={canvasRef}
      aria-hidden="true"
      style={{
        width: notchWidth + BLEED_X * 2,
        height: notchHeight + BLEED_BOTTOM,
        marginLeft: -(notchWidth + BLEED_X * 2) / 2,
      }}
      className={`pointer-events-none absolute left-1/2 top-0 z-20 ${className}`}
    />
  );
}
