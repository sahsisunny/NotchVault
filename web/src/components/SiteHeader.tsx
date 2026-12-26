"use client";

import Link from "next/link";
import Image from "next/image";
import { useEffect, useState } from "react";
import { AnimatePresence, motion } from "framer-motion";
import {
  Check,
  Copy,
  Lock,
  Menu,
  Moon,
  Pause,
  Pin,
  Play,
  Sparkles,
  Sun,
  X,
} from "lucide-react";
import { DEMO_CLIPS, DEMO_VAULT_SECRETS } from "@/lib/data";
import { CameraBezel } from "./NotchShape";
import { CAPTURE_PALETTES, CaptureFxCanvas } from "./CaptureFxCanvas";
import { ProviderBadge } from "./ProviderBadge";

type ShelfTab = "recent" | "pinned" | "vault";

export function SiteHeader() {
  const [expanded, setExpanded] = useState(false);
  const [activeTab, setActiveTab] = useState<ShelfTab>("recent");
  const [notchLight, setNotchLight] = useState(false);
  const [paused, setPaused] = useState(false);
  const [copiedId, setCopiedId] = useState<string | null>(null);
  const [fxTrigger, setFxTrigger] = useState(0);
  const [mobileMenuOpen, setMobileMenuOpen] = useState(false);
  const [scrolled, setScrolled] = useState(false);

  useEffect(() => {
    const onScroll = () => setScrolled(window.scrollY > 32);
    onScroll();
    window.addEventListener("scroll", onScroll, { passive: true });
    return () => window.removeEventListener("scroll", onScroll);
  }, []);

  useEffect(() => {
    const onKeyDown = (e: KeyboardEvent) => {
      if (e.key === "Escape") {
        setExpanded(false);
        setMobileMenuOpen(false);
      }
    };
    window.addEventListener("keydown", onKeyDown);
    return () => window.removeEventListener("keydown", onKeyDown);
  }, []);

  const triggerCopy = (id: string) => {
    setCopiedId(id);
    setFxTrigger((n) => n + 1);
    window.setTimeout(() => setCopiedId((cur) => (cur === id ? null : cur)), 1400);
  };

  const handleSectionClick = (
    href: string,
    e: React.MouseEvent<HTMLAnchorElement>,
    after?: () => void
  ) => {
    after?.();
    if (!href.startsWith("/#")) return;
    if (window.location.pathname !== "/") return;
    const id = href.slice(2);
    const target = document.getElementById(id);
    if (!target) return;
    e.preventDefault();
    const reduce = window.matchMedia("(prefers-reduced-motion: reduce)").matches;
    target.scrollIntoView({ behavior: reduce ? "auto" : "smooth", block: "start" });
    window.history.replaceState(null, "", `#${id}`);
  };

  const recentClips = DEMO_CLIPS.slice(0, 4);
  const pinnedClips = DEMO_CLIPS.filter((c) => c.pinned);

  const shellW = expanded ? 452 : 254;
  const shellH = expanded ? 334 : 36;

  return (
    <header className="fixed inset-x-0 top-0 z-50">
      {/* Subtle macOS-style menu bar backdrop */}
      <div
        className={`relative flex h-11 items-center justify-between px-4 transition-colors duration-300 sm:px-6 md:h-9 lg:px-8 ${
          scrolled
            ? "border-b border-slate-900/10 bg-[#F2F6FC]/85 backdrop-blur-xl"
            : "bg-[#F2F6FC]/65 backdrop-blur-md"
        }`}
      >
        {/* Scroll progress hairline (CSS scroll-driven) */}
        <div
          aria-hidden="true"
          className="scroll-progress-bar pointer-events-none absolute inset-x-0 bottom-0 h-[2px] bg-gradient-to-r from-[#2563EB] via-[#4F46E5] to-[#10B981]"
        />

        {/* Left Menu Bar Links */}
        <nav aria-label="Primary" className="hidden items-center gap-5 md:flex">
          <Link
            href="/#motion"
            onClick={(e) => handleSectionClick("/#motion", e)}
            className="text-[12.5px] font-medium text-slate-700 transition-colors hover:text-[#2563EB]"
          >
            Notch FX
          </Link>
          <Link
            href="/#vault"
            onClick={(e) => handleSectionClick("/#vault", e)}
            className="text-[12.5px] font-medium text-slate-700 transition-colors hover:text-[#2563EB]"
          >
            Vault
          </Link>
          <Link
            href="/#inspector"
            onClick={(e) => handleSectionClick("/#inspector", e)}
            className="text-[12.5px] font-medium text-slate-700 transition-colors hover:text-[#2563EB]"
          >
            Inspector
          </Link>
        </nav>

        {/* Mobile Brand Link */}
        <Link
          href="/"
          className="flex items-center gap-2 text-[12.5px] font-bold tracking-tight text-slate-900 md:hidden"
        >
          <Image
            src="/images/notchvault-icon-256.webp"
            alt=""
            width={18}
            height={18}
            className="rounded-[5px]"
          />
          <span>NotchVault</span>
        </Link>

        {/* Center Spacer reserving space for the floating Hardware Notch */}
        <div className="hidden w-[264px] md:block" aria-hidden="true" />

        {/* Right Menu Bar Links */}
        <div className="hidden items-center gap-5 md:flex">
          <Link
            href="/#workspace"
            onClick={(e) => handleSectionClick("/#workspace", e)}
            className="text-[12.5px] font-medium text-slate-700 transition-colors hover:text-[#2563EB]"
          >
            Workspace
          </Link>
          <Link
            href="/security"
            className="text-[12.5px] font-medium text-slate-700 transition-colors hover:text-[#2563EB]"
          >
            Security
          </Link>
          <Link
            href="/#download"
            onClick={(e) => handleSectionClick("/#download", e)}
            className="rounded-full bg-[#2563EB] px-3 py-1 text-[11.5px] font-semibold text-white shadow-sm shadow-blue-600/25 transition-colors hover:bg-[#1D4ED8]"
          >
            Download
          </Link>
        </div>

        {/* Mobile Menu Toggle */}
        <button
          type="button"
          onClick={() => setMobileMenuOpen((v) => !v)}
          aria-expanded={mobileMenuOpen}
          aria-label={mobileMenuOpen ? "Close navigation menu" : "Open navigation menu"}
          className="inline-flex h-9 w-9 items-center justify-center rounded-lg text-slate-700 hover:bg-slate-900/5 md:hidden"
        >
          {mobileMenuOpen ? <X size={18} /> : <Menu size={18} />}
        </button>
      </div>

      {/* Live Interactive Hardware Notch Fused to Viewport Top */}
      <div className="pointer-events-none absolute inset-x-0 top-0 z-10 hidden justify-center md:flex">
        <div className="pointer-events-auto relative flex items-start">
          {/* Concave Left MacBook Notch Shoulder Ear */}
          <svg
            width="12"
            height="12"
            viewBox="0 0 12 12"
            fill="none"
            aria-hidden="true"
            className="pointer-events-none shrink-0 transition-colors duration-200"
            style={{ color: expanded ? (notchLight ? "#F1F5FA" : "#0D111A") : "#000000" }}
          >
            <path d="M12 0H0C6.627 0 12 5.373 12 12V0Z" fill="currentColor" />
          </svg>

          <div className="relative">
          <CaptureFxCanvas
            trigger={fxTrigger}
            style="aurora"
            palette={CAPTURE_PALETTES[activeTab === "vault" ? "vault" : "code"]}
            notchWidth={shellW}
            notchHeight={shellH}
          />

          <motion.div
            animate={{ width: shellW, height: shellH }}
            transition={{ type: "spring", stiffness: 310, damping: 26, mass: 0.85 }}
            style={{
              backgroundColor: expanded
                ? notchLight
                  ? "#F1F5FA"
                  : "#0D111A"
                : "#000000",
            }}
            className={`relative overflow-hidden transition-colors duration-200 ${
              expanded
                ? notchLight
                  ? "rounded-b-[24px] shadow-[0_26px_64px_-16px_rgba(15,23,42,0.34)] ring-1 ring-slate-300/80"
                  : "rounded-b-[24px] shadow-[0_28px_70px_-14px_rgba(0,0,0,0.82)] ring-1 ring-white/15"
                : "rounded-b-[16px] shadow-[0_6px_18px_-6px_rgba(0,0,0,0.55)]"
            }`}
          >
            {/* Collapsed Hardware Notch Ears */}
            {!expanded && (
              <button
                type="button"
                onClick={() => setExpanded(true)}
                aria-expanded={expanded}
                aria-label="Expand live NotchVault preview shelf"
                className="group flex h-9 w-full items-center justify-between px-5 text-white transition-transform hover:scale-[1.01]"
              >
                <span className="flex items-center gap-2">
                  <Image
                    src="/images/notchvault-icon-256.webp"
                    alt=""
                    width={17}
                    height={17}
                    className="rounded-[4.5px] ring-1 ring-white/20"
                  />
                </span>
                <span className="flex h-3 w-3 items-center justify-center rounded-full bg-[#151821] ring-1 ring-white/10">
                  <span className="h-[4px] w-[4px] rounded-full bg-[#1D4ED8]/70" />
                </span>
                <span className="flex items-center gap-1.5">
                  {paused ? (
                    <Pause size={10} className="text-amber-400" aria-hidden="true" />
                  ) : (
                    <span className="rounded-full bg-white/15 px-1.5 py-[1px] font-mono text-[10px] font-semibold tabular-nums text-white/90 group-hover:bg-[#2563EB]">
                      14
                    </span>
                  )}
                </span>
              </button>
            )}

            {/* Expanded Live Notch Shelf */}
            <AnimatePresence>
              {expanded && (
                <motion.div
                  initial={{ opacity: 0, y: -10 }}
                  animate={{ opacity: 1, y: 0 }}
                  exit={{ opacity: 0, y: -8 }}
                  transition={{ duration: 0.2 }}
                  className="flex h-full flex-col px-6 pb-4"
                >
                  {/* Hardware bezel cutout in Light mode */}
                  <div className="mb-3 flex h-[22px] shrink-0 items-start justify-center">
                    {notchLight && <CameraBezel width={132} height={22} />}
                  </div>

                  {/* Segmented Tab Bar + Utility Controls */}
                  <div className="mb-3 flex items-center justify-between gap-2">
                    <div
                      className={`inline-flex items-center gap-0.5 rounded-full p-0.5 ${
                        notchLight ? "bg-slate-200/85" : "bg-white/10"
                      }`}
                    >
                      {(["recent", "pinned", "vault"] as ShelfTab[]).map((tab) => {
                        const isActive = activeTab === tab;
                        const label =
                          tab === "recent"
                            ? "Recent"
                            : tab === "pinned"
                              ? "Pinned"
                              : "Vault";
                        return (
                          <button
                            key={tab}
                            type="button"
                            onClick={() => setActiveTab(tab)}
                            className={`relative flex items-center gap-1.5 rounded-full px-2.5 py-1 text-[11px] font-semibold transition-colors ${
                              isActive
                                ? notchLight
                                  ? "bg-white text-slate-900 shadow-sm"
                                  : "bg-[#232C40] text-white shadow-sm"
                                : notchLight
                                  ? "text-slate-600 hover:text-slate-900"
                                  : "text-white/60 hover:text-white"
                            }`}
                          >
                            {isActive && (
                              <span
                                className={`h-1.5 w-1.5 rounded-full ${
                                  tab === "vault" ? "bg-[#10B981]" : "bg-[#2563EB]"
                                }`}
                              />
                            )}
                            <span>{label}</span>
                            {tab === "vault" && (
                              <Lock
                                size={9}
                                className={isActive ? "text-[#10B981]" : ""}
                                aria-hidden="true"
                              />
                            )}
                          </button>
                        );
                      })}
                    </div>

                    <div className="flex items-center gap-1">
                      <button
                        type="button"
                        onClick={() => setNotchLight((v) => !v)}
                        aria-label={notchLight ? "Switch notch to dark theme" : "Switch notch to light theme"}
                        className={`inline-flex h-6 w-6 items-center justify-center rounded-md transition-colors ${
                          notchLight
                            ? "text-slate-600 hover:bg-slate-200"
                            : "text-white/70 hover:bg-white/10"
                        }`}
                      >
                        {notchLight ? <Moon size={12} /> : <Sun size={12} />}
                      </button>
                      <button
                        type="button"
                        onClick={() => setPaused((v) => !v)}
                        aria-label={paused ? "Resume clipboard monitoring" : "Pause clipboard monitoring"}
                        className={`inline-flex h-6 w-6 items-center justify-center rounded-md transition-colors ${
                          paused
                            ? "text-amber-400 hover:bg-amber-400/10"
                            : notchLight
                              ? "text-slate-600 hover:bg-slate-200"
                              : "text-white/70 hover:bg-white/10"
                        }`}
                      >
                        {paused ? <Play size={11} /> : <Pause size={11} />}
                      </button>
                      <button
                        type="button"
                        onClick={() => setExpanded(false)}
                        aria-label="Collapse notch shelf"
                        className={`inline-flex h-6 w-6 items-center justify-center rounded-md transition-colors ${
                          notchLight
                            ? "text-slate-600 hover:bg-slate-200"
                            : "text-white/70 hover:bg-white/10"
                        }`}
                      >
                        <X size={12} />
                      </button>
                    </div>
                  </div>

                  {/* Shelf Rows */}
                  <div className="flex-1 space-y-1.5 overflow-hidden">
                    {activeTab === "vault"
                      ? DEMO_VAULT_SECRETS.slice(0, 3).map((sec) => (
                          <button
                            key={sec.id}
                            type="button"
                            onClick={() => triggerCopy(sec.id)}
                            className={`flex w-full items-center gap-2.5 rounded-xl border px-2.5 py-2 text-left transition-all ${
                              notchLight
                                ? "border-slate-200/90 bg-white hover:border-[#10B981]/50"
                                : "border-white/10 bg-[#171D2B] hover:border-[#10B981]/45"
                            }`}
                          >
                            <ProviderBadge query={sec.title} size={30} />
                            <div className="min-w-0 flex-1">
                              <div
                                className={`truncate text-[11.5px] font-semibold ${
                                  notchLight ? "text-slate-900" : "text-white"
                                }`}
                              >
                                {sec.title}
                              </div>
                              <div className="truncate font-mono text-[10px] text-[#10B981]">
                                {sec.masked}
                              </div>
                            </div>
                            {copiedId === sec.id ? (
                              <span className="inline-flex items-center gap-1 rounded-full bg-[#10B981]/15 px-2 py-0.5 text-[10px] font-semibold text-[#10B981]">
                                <Check size={10} /> 30s
                              </span>
                            ) : (
                              <Lock
                                size={12}
                                className={notchLight ? "text-slate-400" : "text-white/40"}
                                aria-hidden="true"
                              />
                            )}
                          </button>
                        ))
                      : (activeTab === "pinned" ? pinnedClips : recentClips).map((clip) => (
                          <button
                            key={clip.id}
                            type="button"
                            onClick={() => triggerCopy(clip.id)}
                            className={`flex w-full items-center gap-2.5 rounded-xl border px-2.5 py-2 text-left transition-all ${
                              notchLight
                                ? "border-slate-200/90 bg-white hover:border-[#2563EB]/40"
                                : "border-white/10 bg-[#171D2B] hover:border-white/20"
                            }`}
                          >
                            <span
                              style={{ backgroundColor: `${clip.color}22`, color: clip.color }}
                              className="inline-flex h-7 w-7 shrink-0 items-center justify-center rounded-lg font-mono text-[8.5px] font-bold"
                            >
                              {clip.badge.slice(0, 4)}
                            </span>
                            <div className="min-w-0 flex-1">
                              <div
                                className={`truncate font-mono text-[11.5px] font-medium ${
                                  notchLight ? "text-slate-900" : "text-white"
                                }`}
                              >
                                {clip.title}
                              </div>
                              <div
                                className={`truncate text-[10px] ${
                                  notchLight ? "text-slate-500" : "text-white/50"
                                }`}
                              >
                                {clip.app} · {clip.time}
                              </div>
                            </div>
                            {copiedId === clip.id ? (
                              <span className="inline-flex items-center gap-1 text-[10px] font-semibold text-[#10B981]">
                                <Check size={11} /> Copied
                              </span>
                            ) : (
                              <span className="flex items-center gap-1.5 opacity-70">
                                {clip.pinned && (
                                  <Pin size={10} className="text-[#2563EB]" aria-hidden="true" />
                                )}
                                <Copy
                                  size={11}
                                  className={notchLight ? "text-slate-500" : "text-white/60"}
                                  aria-hidden="true"
                                />
                              </span>
                            )}
                          </button>
                        ))}
                  </div>

                  {/* Subtle action bar */}
                  <div className="mt-2.5 flex items-center justify-between">
                    <button
                      type="button"
                      onClick={() => setFxTrigger((n) => n + 1)}
                      className="inline-flex items-center gap-1.5 rounded-full bg-[#2563EB] px-2.5 py-1 text-[10.5px] font-semibold text-white transition-colors hover:bg-[#1D4ED8]"
                    >
                      <Sparkles size={10} aria-hidden="true" />
                      Fire Aurora FX
                    </button>
                    <Link
                      href="/#download"
                      onClick={(e) => handleSectionClick("/#download", e, () => setExpanded(false))}
                      className={`text-[10.5px] font-semibold ${
                        notchLight ? "text-slate-600 hover:text-slate-900" : "text-white/60 hover:text-white"
                      }`}
                    >
                      Get macOS app →
                    </Link>
                  </div>
                </motion.div>
              )}
            </AnimatePresence>
          </motion.div>
          </div>

          {/* Concave Right MacBook Notch Shoulder Ear */}
          <svg
            width="12"
            height="12"
            viewBox="0 0 12 12"
            fill="none"
            aria-hidden="true"
            className="pointer-events-none shrink-0 transition-colors duration-200"
            style={{ color: expanded ? (notchLight ? "#F1F5FA" : "#0D111A") : "#000000" }}
          >
            <path d="M0 0H12C5.373 0 0 5.373 0 12V0Z" fill="currentColor" />
          </svg>
        </div>
      </div>

      {/* Mobile Dropdown Navigation */}
      <AnimatePresence>
        {mobileMenuOpen && (
          <motion.nav
            aria-label="Mobile"
            initial={{ opacity: 0, y: -8 }}
            animate={{ opacity: 1, y: 0 }}
            exit={{ opacity: 0, y: -8 }}
            transition={{ duration: 0.18 }}
            className="max-h-[calc(100dvh-2.75rem)] overflow-y-auto border-b border-slate-200 bg-white/95 px-4 py-3 shadow-lg backdrop-blur-xl md:hidden"
          >
            <ul className="space-y-1 text-sm font-medium text-slate-800">
              {[
                { href: "/#videos", label: "Trailer & Walkthrough" },
                { href: "/#motion", label: "Notch FX Studio" },
                { href: "/#vault", label: "Secrets Vault" },
                { href: "/#inspector", label: "Type Inspector" },
                { href: "/#polish", label: "Text Polish" },
                { href: "/#workspace", label: "Workspace & Popup" },
                { href: "/security", label: "Security" },
                { href: "/privacy", label: "Privacy" },
                { href: "/terms", label: "Terms" },
                { href: "/changelog", label: "Changelog" },
                { href: "/#contact", label: "Contact" },
                { href: "/#download", label: "Download" },
              ].map((item) => (
                <li key={item.href}>
                  <Link
                    href={item.href}
                    onClick={(e) => handleSectionClick(item.href, e, () => setMobileMenuOpen(false))}
                    className="block rounded-lg px-3 py-2 hover:bg-slate-100"
                  >
                    {item.label}
                  </Link>
                </li>
              ))}
            </ul>
          </motion.nav>
        )}
      </AnimatePresence>
    </header>
  );
}
