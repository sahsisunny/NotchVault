"use client";

import {
  createContext,
  useCallback,
  useContext,
  useEffect,
  useState,
  type ReactNode,
} from "react";
import type { VideoKind } from "@/lib/data";

export type TrailerDisplayMode = "hidden" | "modal" | "minimized" | "dismissed";

const COOKIE_NAME = "nv_trailer_state";
const COOKIE_MAX_AGE = 60 * 60 * 24 * 30; // 30 days

function readStateCookie(): TrailerDisplayMode | null {
  if (typeof document === "undefined") return null;
  const match = document.cookie
    .split("; ")
    .find((row) => row.startsWith(`${COOKIE_NAME}=`));
  const val = match?.split("=")[1];
  if (val === "minimized" || val === "dismissed" || val === "modal") {
    return val;
  }
  return null;
}

function writeStateCookie(value: "minimized" | "dismissed") {
  if (typeof document === "undefined") return;
  document.cookie = `${COOKIE_NAME}=${value}; Max-Age=${COOKIE_MAX_AGE}; Path=/; SameSite=Lax`;
}

interface VideoContextValue {
  mode: TrailerDisplayMode;
  activeVideo: VideoKind;
  openModal: (which?: VideoKind) => void;
  openFloating: (which?: VideoKind) => void;
  minimizeToFloating: () => void;
  dismissCompletely: () => void;
  switchVideo: (which: VideoKind) => void;
}

const VideoContext = createContext<VideoContextValue | null>(null);

export function VideoProvider({ children }: { children: ReactNode }) {
  const [mode, setMode] = useState<TrailerDisplayMode>("hidden");
  const [activeVideo, setActiveVideo] = useState<VideoKind>("trailer");

  // Read cookie shortly after hydration so SSR + initial LCP paint remain instantaneous.
  // First-time visitors (no cookie) see the main-screen Trailer modal automatically.
  useEffect(() => {
    const timer = window.setTimeout(() => {
      const saved = readStateCookie();
      if (saved === "dismissed") {
        setMode("dismissed");
      } else if (saved === "minimized") {
        setMode("minimized");
      } else {
        setMode("modal");
      }
    }, 450);
    return () => window.clearTimeout(timer);
  }, []);

  const openModal = useCallback((which: VideoKind = "trailer") => {
    setActiveVideo(which);
    setMode("modal");
  }, []);

  const openFloating = useCallback((which: VideoKind = "trailer") => {
    setActiveVideo(which);
    setMode("minimized");
    writeStateCookie("minimized");
  }, []);

  const minimizeToFloating = useCallback(() => {
    setMode("minimized");
    writeStateCookie("minimized");
  }, []);

  const dismissCompletely = useCallback(() => {
    setMode("dismissed");
    writeStateCookie("dismissed");
  }, []);

  const switchVideo = useCallback((which: VideoKind) => {
    setActiveVideo(which);
  }, []);

  return (
    <VideoContext.Provider
      value={{
        mode,
        activeVideo,
        openModal,
        openFloating,
        minimizeToFloating,
        dismissCompletely,
        switchVideo,
      }}
    >
      {children}
    </VideoContext.Provider>
  );
}

export function useVideoExperience() {
  const ctx = useContext(VideoContext);
  if (!ctx) {
    throw new Error("useVideoExperience must be used inside VideoProvider");
  }
  return ctx;
}
