"use client";

import { useRef, useState } from "react";
import { Film, PictureInPicture2, Play } from "lucide-react";
import { DETAILED_VIDEO_CHAPTERS, type VideoKind } from "@/lib/data";
import { useVideoExperience } from "./VideoProvider";

export function VideoShowcaseSection() {
  const [selected, setSelected] = useState<VideoKind>("trailer");
  const [activeChapter, setActiveChapter] = useState<string>("d_intro");
  const videoRef = useRef<HTMLVideoElement | null>(null);
  const { openFloating } = useVideoExperience();

  const isDetailed = selected === "detailed";
  const src = isDetailed
    ? "/videos/notchvault-detailed-demo.mp4"
    : "/videos/notchvault-trailer.mp4";
  const poster = isDetailed
    ? "/videos/detailed-poster.jpg"
    : "/videos/trailer-poster.jpg";
  const vttSrc = isDetailed ? "/videos/detailed.vtt" : "/videos/trailer.vtt";

  const handleJumpChapter = (id: string, seconds: number) => {
    setActiveChapter(id);
    const vid = videoRef.current;
    if (!vid) return;
    vid.currentTime = seconds;
    vid.play().catch(() => {});
  };

  return (
    <section
      id="videos"
      className="bg-white scroll-mt-14 overflow-x-clip border-y border-slate-200/80 px-4 py-16 sm:px-6 lg:px-8 lg:py-24"
    >
      <div className="mx-auto max-w-5xl">
        <div className="scroll-reveal-band mx-auto mb-8 max-w-2xl text-center">
          <p className="mb-3 font-mono text-[11.5px] font-semibold uppercase tracking-[0.16em] text-[#2563EB]">
            Watch in Action
          </p>
          <h2 className="text-[clamp(1.9rem,4vw,3rem)] font-extrabold leading-[1.06] tracking-[-0.036em] text-slate-900">
            Narrated demos. Every feature.
          </h2>
          <p className="mt-3 text-sm text-slate-600 sm:text-base">
            71-second trailer or the complete 4m 32s walkthrough with sample data.
          </p>
        </div>

        {/* Switcher + Pop Out Mini-Player */}
        <div className="mb-5 flex flex-wrap items-center justify-center gap-3">
          <div className="inline-flex rounded-full border border-slate-200 bg-[#F8FAFE] p-1 shadow-xs">
            <button
              type="button"
              onClick={() => setSelected("trailer")}
              className={`inline-flex items-center gap-1.5 rounded-full px-4 py-1.5 text-xs font-semibold transition-colors ${
                !isDetailed
                  ? "bg-[#2563EB] text-white shadow-sm"
                  : "text-slate-600 hover:text-slate-900"
              }`}
            >
              <Film size={13} aria-hidden="true" />
              <span>Trailer · 1:11</span>
            </button>
            <button
              type="button"
              onClick={() => setSelected("detailed")}
              className={`inline-flex items-center gap-1.5 rounded-full px-4 py-1.5 text-xs font-semibold transition-colors ${
                isDetailed
                  ? "bg-[#2563EB] text-white shadow-sm"
                  : "text-slate-600 hover:text-slate-900"
              }`}
            >
              <Play size={12} fill="currentColor" aria-hidden="true" />
              <span>Full Walkthrough · 4:32</span>
            </button>
          </div>

          <button
            type="button"
            onClick={() => openFloating(selected)}
            className="inline-flex items-center gap-1.5 rounded-full border border-slate-200 bg-white px-3.5 py-2 text-xs font-semibold text-slate-700 shadow-xs transition-colors hover:border-[#2563EB]/40 hover:text-[#2563EB]"
          >
            <PictureInPicture2 size={13} aria-hidden="true" />
            <span>Open Floating Player</span>
          </button>
        </div>

        {/* Main Inline Cinema Frame */}
        <div className="overflow-hidden rounded-[24px] border border-slate-200/90 bg-[#0A0E17] shadow-[0_28px_72px_-24px_rgba(15,23,42,0.34)]">
          <video
            key={selected}
            ref={videoRef}
            src={src}
            poster={poster}
            width={1920}
            height={1080}
            controls
            playsInline
            preload="none"
            className="aspect-video w-full bg-black object-contain"
          >
            <track
              src={vttSrc}
              kind="captions"
              srcLang="en"
              label="English"
            />
          </video>
        </div>

        {/* Clickable Chapter Pills for the Detailed Walkthrough */}
        {isDetailed && (
          <div className="mt-5 rounded-2xl border border-slate-200/90 bg-[#F8FAFE] p-4">
            <div className="mb-2.5 flex items-center justify-between text-[11px] font-bold uppercase tracking-[0.12em] text-slate-500">
              <span>Jump to Chapter</span>
              <span className="font-mono">14 Chapters</span>
            </div>
            <div className="flex flex-wrap gap-1.5">
              {DETAILED_VIDEO_CHAPTERS.map((ch) => {
                const active = activeChapter === ch.id;
                return (
                  <button
                    key={ch.id}
                    type="button"
                    onClick={() => handleJumpChapter(ch.id, ch.time)}
                    className={`inline-flex items-center gap-1.5 rounded-full border px-3 py-1 text-xs font-medium transition-colors ${
                      active
                        ? "border-[#2563EB] bg-[#2563EB] text-white"
                        : "border-slate-200 bg-white text-slate-700 hover:border-[#2563EB]/40 hover:text-[#2563EB]"
                    }`}
                  >
                    <span
                      className={`font-mono text-[10px] ${
                        active ? "text-blue-100" : "text-slate-400"
                      }`}
                    >
                      {ch.display}
                    </span>
                    <span>{ch.label}</span>
                  </button>
                );
              })}
            </div>
          </div>
        )}
      </div>
    </section>
  );
}
