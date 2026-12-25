import React from "react";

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
