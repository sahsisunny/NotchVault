"use client";

import { useEffect, useRef, useState } from "react";
import {
  Film,
  Maximize2,
  Pause,
  Play,
  Volume2,
  VolumeX,
  X,
} from "lucide-react";
import { useVideoExperience } from "./VideoProvider";

/**
 * Single persistent <video> element that smoothly moves between:
 *  - `modal`     (main-screen centered trailer on first visit)
 *  - `minimized` (docked bottom-right floating window when modal is closed)
 *  - `dismissed` (closed completely; persisted in `nv_trailer_state` cookie)
 *
 * Keeping one DOM node ensures playback position & buffering continue seamlessly
 * when the user minimizes the main-screen modal into the floating window.
 */
export function TrailerOverlay() {
  const {
    mode,
    activeVideo,
    openModal,
    minimizeToFloating,
    dismissCompletely,
    switchVideo,
  } = useVideoExperience();

  const videoRef = useRef<HTMLVideoElement | null>(null);
  const [muted, setMuted] = useState(true);
  const [playing, setPlaying] = useState(false);

  const isModal = mode === "modal";
  const isMini = mode === "minimized";
  const isVisible = isModal || isMini;

  const isDetailed = activeVideo === "detailed";
  const src = isDetailed
    ? "/videos/notchvault-detailed-demo.mp4"
    : "/videos/notchvault-trailer.mp4";
  const poster = isDetailed
    ? "/videos/detailed-poster.jpg"
    : "/videos/trailer-poster.jpg";
  const vttSrc = isDetailed ? "/videos/detailed.vtt" : "/videos/trailer.vtt";
  const label = isDetailed ? "Full Walkthrough (4:32)" : "Trailer (1:11)";

  // Pause & close cleanly when dismissed
  useEffect(() => {
    const vid = videoRef.current;
    if (!vid) return;
    if (mode === "dismissed" || mode === "hidden") {
      vid.pause();
    } else if (mode === "modal") {
      const reduced = window.matchMedia("(prefers-reduced-motion: reduce)").matches;
      if (!reduced && vid.paused) {
        vid.play().catch(() => {});
      }
    }
  }, [mode]);

  // Escape minimizes modal -> floating window (never skips the floating step)
  useEffect(() => {
    if (!isModal) return;
    const onKeyDown = (e: KeyboardEvent) => {
      if (e.key === "Escape") {
        minimizeToFloating();
      }
    };
    window.addEventListener("keydown", onKeyDown);
    return () => window.removeEventListener("keydown", onKeyDown);
  }, [isModal, minimizeToFloating]);

  // Lock page scroll while modal is centered on the main screen
  useEffect(() => {
    if (!isModal) return;
    const prev = document.body.style.overflow;
    document.body.style.overflow = "hidden";
    return () => {
      document.body.style.overflow = prev;
    };
  }, [isModal]);

  // Handle switching between Trailer <-> Detailed Demo seamlessly
  const handleSwitch = (next: "trailer" | "detailed") => {
    if (next === activeVideo) return;
    switchVideo(next);
    window.setTimeout(() => {
      const vid = videoRef.current;
      if (vid) {
        vid.load();
        vid.play().catch(() => {});
      }
    }, 40);
  };

  const togglePlay = () => {
    const vid = videoRef.current;
    if (!vid) return;
    if (vid.paused) {
      vid.play().catch(() => {});
    } else {
      vid.pause();
    }
  };

  const toggleMute = () => {
    const vid = videoRef.current;
    if (!vid) return;
    const nextMuted = !vid.muted;
    vid.muted = nextMuted;
    setMuted(nextMuted);
    if (!nextMuted && vid.paused) {
      vid.play().catch(() => {});
    }
  };

  if (!isVisible) return null;

  return (
    <>
      {/* Backdrop shown only in main-screen modal state */}
      {isModal && (
        <div
          aria-hidden="true"
          onClick={minimizeToFloating}
          className="fixed inset-0 z-[70] bg-slate-950/75 backdrop-blur-md transition-opacity duration-300"
        />
      )}

      {/* Persistent Modal / Floating Mini-Player Shell */}
      <div
        role={isModal ? "dialog" : "complementary"}
        aria-modal={isModal ? true : undefined}
        aria-label={isModal ? `NotchVault ${label}` : `Floating NotchVault ${label}`}
        className={
          isModal
            ? "fixed left-1/2 top-1/2 z-[80] w-[calc(100vw-24px)] max-w-4xl -translate-x-1/2 -translate-y-1/2 overflow-hidden rounded-[24px] border border-white/15 bg-[#0D111A] text-white shadow-[0_32px_90px_-16px_rgba(0,0,0,0.85)] transition-all duration-300 sm:rounded-[28px]"
            : "fixed bottom-3 right-3 left-3 z-[65] overflow-hidden rounded-2xl border border-white/15 bg-[#0D111A]/96 text-white shadow-[0_24px_60px_-12px_rgba(0,0,0,0.82)] backdrop-blur-xl transition-all duration-300 sm:bottom-5 sm:left-auto sm:right-5 sm:w-[356px]"
        }
      >
        {/* Top Bar */}
        <div
          className={`flex items-center justify-between gap-2 border-b border-white/10 ${
            isModal ? "px-4 py-3 sm:px-5" : "px-3 py-2"
          }`}
        >
          <div className="flex min-w-0 items-center gap-2">
            <span className="inline-flex h-6 w-6 shrink-0 items-center justify-center rounded-lg bg-[#2563EB]/25 text-[#60A5FA]">
              <Film size={13} aria-hidden="true" />
            </span>
            <div className="min-w-0">
              <div className="truncate text-xs font-bold text-white sm:text-[13px]">
                {isModal ? `NotchVault · ${label}` : label}
              </div>
              {isModal && (
                <div className="hidden text-[11px] text-slate-400 sm:block">
                  Closing minimizes to a floating window · Saved via cookie
                </div>
              )}
            </div>
          </div>

          <div className="flex shrink-0 items-center gap-1.5">
            {isModal ? (
              <div className="hidden items-center gap-1 rounded-full bg-white/[0.06] p-0.5 sm:inline-flex">
                <button
                  type="button"
                  onClick={() => handleSwitch("trailer")}
                  className={`rounded-full px-2.5 py-1 text-[11px] font-semibold transition-colors ${
                    !isDetailed
                      ? "bg-[#2563EB] text-white"
                      : "text-slate-300 hover:text-white"
                  }`}
                >
                  Trailer
                </button>
                <button
                  type="button"
                  onClick={() => handleSwitch("detailed")}
                  className={`rounded-full px-2.5 py-1 text-[11px] font-semibold transition-colors ${
                    isDetailed
                      ? "bg-[#2563EB] text-white"
                      : "text-slate-300 hover:text-white"
                  }`}
                >
                  Full Demo
                </button>
              </div>
            ) : (
              <button
                type="button"
                onClick={() => openModal(activeVideo)}
                aria-label="Expand video to main screen"
                className="inline-flex h-7 w-7 items-center justify-center rounded-lg text-slate-300 transition-colors hover:bg-white/10 hover:text-white"
              >
                <Maximize2 size={13} aria-hidden="true" />
              </button>
            )}

            <button
              type="button"
              onClick={isModal ? minimizeToFloating : dismissCompletely}
              aria-label={
                isModal
                  ? "Minimize trailer to floating window"
                  : "Close floating video completely"
              }
              className="inline-flex h-8 w-8 items-center justify-center rounded-lg bg-white/[0.08] text-white transition-colors hover:bg-[#F43F5E] sm:h-7 sm:w-7"
            >
              <X size={15} aria-hidden="true" />
            </button>
          </div>
        </div>

        {/* Single Persistent Video Surface */}
        <div className="relative bg-black">
          <video
            ref={videoRef}
            src={src}
            poster={poster}
            width={1920}
            height={1080}
            controls={isModal}
            muted={muted}
            playsInline
            preload={isModal ? "metadata" : "none"}
            onPlay={() => setPlaying(true)}
            onPause={() => setPlaying(false)}
            onClick={isMini ? togglePlay : undefined}
            className={`aspect-video w-full object-contain ${isMini ? "cursor-pointer" : ""}`}
          >
            <track
              src={vttSrc}
              kind="captions"
              srcLang="en"
              label="English"
            />
          </video>

          {/* Prominent Unmute Pill when playing muted */}
          {muted && (
            <button
              type="button"
              onClick={toggleMute}
              className={`absolute left-3 top-3 inline-flex items-center gap-1.5 rounded-full bg-black/75 px-3 py-1.5 font-semibold text-white ring-1 ring-white/25 backdrop-blur transition-colors hover:bg-[#2563EB] ${
                isModal ? "text-xs" : "text-[11px]"
              }`}
            >
              <VolumeX size={13} aria-hidden="true" />
              <span>Unmute narration</span>
            </button>
          )}
        </div>

        {/* Footer Controls */}
        {isModal ? (
          <div className="flex flex-wrap items-center justify-between gap-2 border-t border-white/10 bg-[#0A0E17] px-4 py-3 sm:px-5">
            <div className="flex flex-wrap items-center gap-2">
              <button
                type="button"
                onClick={() => handleSwitch(isDetailed ? "trailer" : "detailed")}
                className="inline-flex items-center gap-1.5 rounded-full bg-[#2563EB]/20 px-3.5 py-1.5 text-xs font-semibold text-[#93C5FD] ring-1 ring-[#2563EB]/40 transition-colors hover:bg-[#2563EB] hover:text-white"
              >
                <Play size={11} fill="currentColor" aria-hidden="true" />
                <span>
                  {isDetailed
                    ? "Switch to Trailer (1:11)"
                    : "Watch Full Walkthrough (4:32)"}
                </span>
              </button>
            </div>

            <div className="flex items-center gap-2">
              <button
                type="button"
                onClick={minimizeToFloating}
                className="rounded-full border border-white/15 bg-white/[0.06] px-3 py-1.5 text-xs font-medium text-slate-200 transition-colors hover:bg-white/12"
              >
                Keep in Corner
              </button>
              <button
                type="button"
                onClick={dismissCompletely}
                className="text-xs font-medium text-slate-400 transition-colors hover:text-white"
              >
                Don&apos;t show again
              </button>
            </div>
          </div>
        ) : (
          <div className="flex items-center justify-between gap-2 border-t border-white/10 bg-[#0A0E17] px-3 py-2">
            <div className="flex items-center gap-1.5">
              <button
                type="button"
                onClick={togglePlay}
                aria-label={playing ? "Pause video" : "Play video"}
                className="inline-flex h-7 w-7 items-center justify-center rounded-lg bg-white/10 text-white hover:bg-[#2563EB]"
              >
                {playing ? (
                  <Pause size={12} aria-hidden="true" />
                ) : (
                  <Play size={12} fill="currentColor" aria-hidden="true" />
                )}
              </button>
              <button
                type="button"
                onClick={toggleMute}
                aria-label={muted ? "Unmute narration" : "Mute narration"}
                className="inline-flex h-7 w-7 items-center justify-center rounded-lg bg-white/10 text-white hover:bg-white/20"
              >
                {muted ? (
                  <VolumeX size={12} aria-hidden="true" />
                ) : (
                  <Volume2 size={12} aria-hidden="true" />
                )}
              </button>
            </div>

            <button
              type="button"
              onClick={() => openModal(isDetailed ? "trailer" : "detailed")}
              className="rounded-full bg-[#2563EB]/25 px-2.5 py-1 text-[10.5px] font-semibold text-[#93C5FD] transition-colors hover:bg-[#2563EB] hover:text-white"
            >
              {isDetailed ? "Trailer (1:11)" : "Full Demo (4:32)"}
            </button>
          </div>
        )}
      </div>
    </>
  );
}
