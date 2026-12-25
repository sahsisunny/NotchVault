"use client";

import { useState, type PointerEvent } from "react";

const WORD = "NotchVault";

export function FooterWordmark() {
  const [hoveredIdx, setHoveredIdx] = useState<number | null>(null);
  const [pointer, setPointer] = useState<{ x: number; y: number; active: boolean }>({
    x: 50,
    y: 50,
    active: false,
  });

  const handlePointerMove = (e: PointerEvent<HTMLDivElement>) => {
    const rect = e.currentTarget.getBoundingClientRect();
    const x = ((e.clientX - rect.left) / rect.width) * 100;
    const y = ((e.clientY - rect.top) / rect.height) * 100;
    setPointer({ x, y, active: true });
  };

  const handlePointerLeave = () => {
    setHoveredIdx(null);
    setPointer((prev) => ({ ...prev, active: false }));
  };

  return (
    <div
      aria-hidden="true"
      onPointerMove={handlePointerMove}
      onPointerLeave={handlePointerLeave}
      className="footer-wordmark-wrap relative select-none overflow-hidden px-2 pt-5 text-center sm:pt-7"
    >
      <div className="relative -mb-[0.14em] inline-flex whitespace-nowrap text-[clamp(2.55rem,15.5vw,13.5rem)] font-black leading-[0.84] tracking-[-0.055em]">
        {WORD.split("").map((char, idx) => {
          const distance = hoveredIdx === null ? 99 : Math.abs(hoveredIdx - idx);
          const isHot = distance === 0;
          const isWarm = distance === 1;
          const isNear = distance === 2;
          const hoverLift = isHot ? -18 : isWarm ? -9 : isNear ? -3 : 0;
          const hoverScale = isHot ? 1.07 : isWarm ? 1.03 : 1;

          return (
            <span
              key={`${char}-${idx}`}
              onPointerEnter={() => setHoveredIdx(idx)}
              style={{
                transform: `translate3d(0, ${hoverLift}px, 0) scale(${hoverScale})`,
              }}
              className="footer-wordmark-hover inline-block transition-transform duration-300 ease-[cubic-bezier(0.22,1,0.36,1)]"
            >
              <span
                style={{ animationDelay: `${idx * 0.16}s` }}
                className={`footer-wordmark-letter inline-block bg-clip-text text-transparent transition-[filter,opacity] duration-300 ${
                  isHot
                    ? "footer-wordmark-letter-hot"
                    : isWarm
                      ? "footer-wordmark-letter-warm"
                      : ""
                }`}
              >
                {char}
              </span>
            </span>
          );
        })}

        {/* Soft cursor-tracking royal-blue radial glow */}
        <span
          className="pointer-events-none absolute inset-0 transition-opacity duration-300"
          style={{
            opacity: pointer.active ? 1 : 0,
            background: `radial-gradient(260px circle at ${pointer.x}% ${pointer.y}%, rgba(37, 99, 235, 0.15), rgba(79, 70, 229, 0.06) 45%, transparent 72%)`,
          }}
        />
      </div>
    </div>
  );
}
