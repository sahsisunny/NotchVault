import React from "react";

interface NotchSilhouetteProps {
  width: number;
  height: number;
  topShoulderRadius?: number;
  bottomCornerRadius?: number;
  fill?: string;
  stroke?: string;
  strokeWidth?: number;
  strokeDasharray?: string;
  className?: string;
}

/**
 * Exact SVG path port of SwiftUI's `NotchShape` (Sources/NotchVault/Views/NotchPanelView.swift):
 * flat seamless top bezel edge, concave curved top shoulders flaring into the screen,
 * and smooth rounded bottom corners.
 */
export function buildNotchPath(
  w: number,
  h: number,
  topShoulderRadius = 14,
  bottomCornerRadius = 22
): string {
  const topR = Math.min(topShoulderRadius, w * 0.15, h * 0.45);
  const botR = Math.min(bottomCornerRadius, w * 0.45, Math.max(0, h - topR));
  return [
    `M 0 0`,
    `L ${w} 0`,
    topR > 0 ? `Q ${w - topR} 0 ${w - topR} ${topR}` : "",
    `L ${w - topR} ${h - botR}`,
    `Q ${w - topR} ${h} ${w - topR - botR} ${h}`,
    `L ${topR + botR} ${h}`,
    `Q ${topR} ${h} ${topR} ${h - botR}`,
    `L ${topR} ${topR}`,
    topR > 0 ? `Q ${topR} 0 0 0` : "",
    `Z`,
  ]
    .filter(Boolean)
    .join(" ");
}

export function NotchSilhouette({
  width,
  height,
  topShoulderRadius = 14,
  bottomCornerRadius = 22,
  fill = "#000000",
  stroke,
  strokeWidth = 1,
  strokeDasharray,
  className,
}: NotchSilhouetteProps) {
  const d = buildNotchPath(width, height, topShoulderRadius, bottomCornerRadius);
  return (
    <svg
      width={width}
      height={height}
      viewBox={`0 0 ${width} ${height}`}
      fill="none"
      aria-hidden="true"
      className={className}
    >
      <path
        d={d}
        fill={fill}
        stroke={stroke}
        strokeWidth={stroke ? strokeWidth : undefined}
        strokeDasharray={strokeDasharray}
      />
    </svg>
  );
}

/** Crisp hardware MacBook camera bezel cutout (mirrors Light-mode expanded notch). */
export function CameraBezel({ width = 136, height = 22 }: { width?: number; height?: number }) {
  return (
    <div
      aria-hidden="true"
      style={{ width, height }}
      className="mx-auto flex items-center justify-center rounded-b-[11px] bg-black"
    >
      <span className="flex h-2 w-2 items-center justify-center rounded-full bg-[#181B22] ring-1 ring-white/10">
        <span className="h-[3px] w-[3px] rounded-full bg-[#1E3A5F]" />
      </span>
    </div>
  );
}
