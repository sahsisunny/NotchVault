"use client";

import { useState } from "react";
import { AnimatePresence, motion } from "framer-motion";
import {
  Clock,
  Copy,
  Folder,
  LayoutGrid,
  Lock,
  Pin,
  Search,
  Settings,
  ShieldCheck,
  X,
} from "lucide-react";
import { DEMO_CLIPS, PROFILES, type ProfileDef } from "@/lib/data";

export function WorkspaceSection() {
  const [surface, setSurface] = useState<"workspace" | "popup">("workspace");
  const [profileId, setProfileId] = useState<ProfileDef["id"]>("developer");
  const [query, setQuery] = useState("");
  const [workspaceQuery, setWorkspaceQuery] = useState("");
  const [activeGroup, setActiveGroup] = useState("All");
  const [selectedPopupId, setSelectedPopupId] = useState(DEMO_CLIPS[0].id);
  const [selectedWsId, setSelectedWsId] = useState(DEMO_CLIPS[0].id);

  const profile = PROFILES.find((p) => p.id === profileId) ?? PROFILES[0];
  const totalProfileClips = profile.collections.reduce((sum, c) => sum + c.count, 0);

  const workspaceClips = DEMO_CLIPS.filter((c) => {
    const q = workspaceQuery.trim().toLowerCase();
    if (!q) return true;
    return (
      c.title.toLowerCase().includes(q) ||
      c.preview.toLowerCase().includes(q) ||
      c.badge.toLowerCase().includes(q) ||
      c.app.toLowerCase().includes(q)
    );
  });

  const selectedWsClip =
    workspaceClips.find((c) => c.id === selectedWsId) ?? workspaceClips[0] ?? DEMO_CLIPS[0];

  const filteredClips = DEMO_CLIPS.filter((c) => {
    const matchGroup = activeGroup === "All" || c.group === activeGroup;
    const q = query.trim().toLowerCase();
    const matchQuery =
      !q ||
      c.title.toLowerCase().includes(q) ||
      c.preview.toLowerCase().includes(q) ||
      c.badge.toLowerCase().includes(q) ||
      c.app.toLowerCase().includes(q);
    return matchGroup && matchQuery;
  });

  const selectedClip =
    filteredClips.find((c) => c.id === selectedPopupId) ?? filteredClips[0] ?? DEMO_CLIPS[0];

  return (
    <section
      id="workspace"
      className="bg-porcelain-grid scroll-mt-14 overflow-x-clip px-4 py-20 sm:px-6 lg:px-8 lg:py-28"
    >
      <div className="mx-auto max-w-6xl">
        {/* Heading */}
        <div className="scroll-reveal-band mx-auto mb-10 max-w-2xl text-center">
          <p className="mb-3 font-mono text-[11.5px] font-semibold uppercase tracking-[0.16em] text-[#4F46E5]">
            Workspace &amp; Quick Popup
          </p>
          <h2 className="text-[clamp(2rem,4.4vw,3.3rem)] font-extrabold leading-[1.05] tracking-[-0.038em] text-[#0F172A]">
            Two speeds. One library.
          </h2>
          <p className="mt-3 text-base text-slate-600">
            <kbd className="nv-kbd">⌘⇧V</kbd> popup for speed.{" "}
            <kbd className="nv-kbd">⌘⇧Space</kbd> workspace for depth.
          </p>
        </div>

        {/* Surface Switcher + Profile Switcher */}
        <div className="mb-6 flex flex-wrap items-center justify-center gap-3">
          <div className="inline-flex rounded-full border border-slate-200/90 bg-white p-1 shadow-xs">
            {(
              [
                { id: "workspace", label: "Full Workspace" },
                { id: "popup", label: "Quick Popup (⌘⇧V)" },
              ] as const
            ).map((opt) => {
              const active = surface === opt.id;
              return (
                <button
                  key={opt.id}
                  type="button"
                  onClick={() => setSurface(opt.id)}
                  className={`relative rounded-full px-4 py-1.5 text-xs font-semibold transition-colors ${
                    active ? "text-white" : "text-slate-600 hover:text-slate-900"
                  }`}
                >
                  {active && (
                    <motion.span
                      layoutId="workspaceSurfacePill"
                      transition={{ type: "spring", stiffness: 360, damping: 28 }}
                      className="absolute inset-0 rounded-full bg-[#2563EB]"
                    />
                  )}
                  <span className="relative z-10">{opt.label}</span>
                </button>
              );
            })}
          </div>

          <div className="inline-flex flex-wrap items-center gap-1 rounded-full border border-slate-200/90 bg-white p-1 shadow-xs">
            {PROFILES.map((p) => {
              const active = profileId === p.id;
              return (
                <button
                  key={p.id}
                  type="button"
                  onClick={() => {
                    setProfileId(p.id);
                    setActiveGroup("All");
                  }}
                  className={`rounded-full px-3 py-1.5 text-xs font-semibold transition-colors ${
                    active
                      ? "bg-slate-900 text-white"
                      : "text-slate-600 hover:bg-slate-100 hover:text-slate-900"
                  }`}
                >
                  {p.name}
                </button>
              );
            })}
          </div>
        </div>

        {/* Animated Surface Stage */}
        <AnimatePresence mode="wait">
          {surface === "workspace" ? (
            <motion.div
              key="ws"
              initial={{ opacity: 0, y: 14, scale: 0.99 }}
              animate={{ opacity: 1, y: 0, scale: 1 }}
              exit={{ opacity: 0, y: -10, scale: 0.99 }}
              transition={{ duration: 0.25 }}
              className="nv-card-light mx-auto grid max-w-5xl grid-cols-1 overflow-hidden rounded-[26px] md:grid-cols-[216px_minmax(0,1fr)]"
            >
              {/* Authentic macOS Sidebar */}
              <aside
                aria-label="Workspace sidebar preview"
                className="min-w-0 border-b border-slate-200/80 bg-[#F8FAFE] p-3.5 md:border-b-0 md:border-r"
              >
                {/* Traffic Lights */}
                <div className="mb-4 flex items-center gap-1.5 px-1.5" aria-hidden="true">
                  <span className="h-2.5 w-2.5 rounded-full bg-[#FF5F57]" />
                  <span className="h-2.5 w-2.5 rounded-full bg-[#FEBC2E]" />
                  <span className="h-2.5 w-2.5 rounded-full bg-[#28C840]" />
                </div>

                <div className="mb-1 px-2 text-[10px] font-bold uppercase tracking-wider text-slate-400">
                  Library
                </div>
                <ul className="mb-4 space-y-0.5 text-xs font-medium text-slate-700">
                  <li className="flex items-center justify-between rounded-lg bg-[#2563EB] px-2.5 py-1.5 text-white">
                    <span className="inline-flex items-center gap-2"><Clock size={13} /> All History</span>
                    <span className="font-mono text-[10px] text-white/80">{totalProfileClips}</span>
                  </li>
                  <li className="flex items-center justify-between rounded-lg px-2.5 py-1.5">
                    <span className="inline-flex items-center gap-2"><Pin size={13} className="text-[#F59E0B]" /> Pinned</span>
                    <span className="font-mono text-[10px] text-slate-400">14</span>
                  </li>
                  <li className="flex items-center justify-between rounded-lg px-2.5 py-1.5">
                    <span className="inline-flex items-center gap-2"><Lock size={13} className="text-[#10B981]" /> Vault</span>
                    <span className="font-mono text-[10px] text-slate-400">8</span>
                  </li>
                </ul>

                <div className="mb-1 flex items-center justify-between px-2 text-[10px] font-bold uppercase tracking-wider text-slate-400">
                  <span>Collections</span>
                  <span>{profile.name}</span>
                </div>
                <ul className="space-y-0.5 text-[11.5px] font-medium text-slate-600">
                  <li className="flex items-center justify-between rounded-lg px-2.5 py-1">
                    <span className="inline-flex min-w-0 items-center gap-2">
                      <LayoutGrid size={12} className="shrink-0 text-[#4F46E5]" />
                      <span className="truncate">All Collections</span>
                    </span>
                    <span className="font-mono text-[10px] text-slate-400">{profile.collections.length}</span>
                  </li>
                  {profile.collections.slice(0, 5).map((col) => (
                    <li key={col.name} className="flex items-center justify-between rounded-lg px-2.5 py-1">
                      <span className="inline-flex min-w-0 items-center gap-2">
                        <Folder size={12} style={{ color: col.color }} className="shrink-0" />
                        <span className="truncate">{col.name}</span>
                      </span>
                      <span className="font-mono text-[10px] text-slate-400">{col.count}</span>
                    </li>
                  ))}
                </ul>

                <div className="mt-5 flex items-center justify-between border-t border-slate-200/80 pt-3 text-[11px] text-slate-500">
                  <span className="inline-flex items-center gap-1.5 font-medium">
                    <span className="h-2 w-2 rounded-full bg-[#10B981]" /> Monitoring
                  </span>
                  <Settings size={13} aria-hidden="true" />
                </div>
              </aside>

              {/* Main All History Split View */}
              <div className="min-w-0 bg-[#F2F6FC] p-4 sm:p-5">
                <div className="mb-3.5 flex flex-wrap items-center justify-between gap-2">
                  <div>
                    <h3 className="text-base font-bold text-slate-900">All History</h3>
                    <p className="text-xs text-slate-500">
                      {profile.name} profile · {profile.tagline}
                    </p>
                  </div>
                  <span className="inline-flex items-center gap-1.5 rounded-full border border-slate-200 bg-white px-3 py-1 text-[11px] font-semibold text-slate-700">
                    <ShieldCheck size={12} className="text-[#10B981]" aria-hidden="true" />
                    Empty collections hidden
                  </span>
                </div>

                <div className="grid grid-cols-1 gap-3 lg:grid-cols-[minmax(0,260px)_minmax(0,1fr)]">
                  {/* Scoped Search + History List */}
                  <div className="min-w-0 rounded-xl border border-slate-200/80 bg-white p-2.5">
                    <div className="mb-2 flex items-center gap-2 rounded-lg border border-slate-200 bg-[#F8FAFE] px-2.5 py-1.5">
                      <Search size={12} className="shrink-0 text-slate-400" aria-hidden="true" />
                      <input
                        type="search"
                        value={workspaceQuery}
                        onChange={(e) => setWorkspaceQuery(e.target.value)}
                        aria-label="Search within All History"
                        placeholder="Search within All History…"
                        className="w-full min-w-0 bg-transparent text-[11.5px] text-slate-800 placeholder:text-slate-400 focus:outline-none"
                      />
                      {workspaceQuery ? (
                        <button
                          type="button"
                          onClick={() => setWorkspaceQuery("")}
                          aria-label="Clear history search"
                          className="text-slate-400 hover:text-slate-700"
                        >
                          <X size={12} />
                        </button>
                      ) : (
                        <kbd className="nv-kbd shrink-0 text-[9px]">⌘F</kbd>
                      )}
                    </div>

                    <div className="max-h-[268px] space-y-1 overflow-y-auto">
                      {workspaceClips.length === 0 ? (
                        <p className="py-8 text-center text-[11.5px] text-slate-400">
                          No matching clips.
                        </p>
                      ) : (
                        workspaceClips.slice(0, 6).map((clip) => {
                          const active = selectedWsClip.id === clip.id;
                          return (
                            <button
                              key={clip.id}
                              type="button"
                              onClick={() => setSelectedWsId(clip.id)}
                              className={`flex w-full items-center gap-2.5 rounded-lg border px-2 py-2 text-left transition-colors ${
                                active
                                  ? "border-[#2563EB]/45 bg-[#2563EB]/[0.08]"
                                  : "border-transparent hover:bg-slate-50"
                              }`}
                            >
                              <span
                                style={{ backgroundColor: `${clip.color}1C`, color: clip.color }}
                                className="inline-flex h-7 w-7 shrink-0 items-center justify-center rounded-lg font-mono text-[8px] font-bold"
                              >
                                {clip.badge.slice(0, 4)}
                              </span>
                              <div className="min-w-0 flex-1">
                                <div className="truncate font-mono text-[11px] font-semibold text-slate-900">
                                  {clip.title}
                                </div>
                                <div className="truncate text-[10px] text-slate-500">
                                  {clip.app} · {clip.time}
                                </div>
                              </div>
                            </button>
                          );
                        })
                      )}
                    </div>
                  </div>

                  {/* Type-Aware Inspector Preview */}
                  <div className="flex min-w-0 flex-col justify-between rounded-xl border border-slate-200/80 bg-white p-4">
                    <div>
                      <div className="flex flex-wrap items-start justify-between gap-2">
                        <div className="flex min-w-0 items-center gap-2.5">
                          <span
                            style={{ backgroundColor: `${selectedWsClip.color}1C`, color: selectedWsClip.color }}
                            className="inline-flex h-9 w-9 shrink-0 items-center justify-center rounded-lg font-mono text-[9px] font-bold"
                          >
                            {selectedWsClip.badge.slice(0, 4)}
                          </span>
                          <div className="min-w-0">
                            <div className="truncate text-sm font-bold text-slate-900">
                              {selectedWsClip.title}
                            </div>
                            <div className="text-[11px] text-slate-500">
                              {selectedWsClip.app} · {selectedWsClip.time} · {selectedWsClip.group}
                            </div>
                          </div>
                        </div>

                        <span className="inline-flex shrink-0 items-center gap-1 rounded-lg bg-[#2563EB] px-2.5 py-1 text-[11px] font-semibold text-white">
                          <Copy size={11} aria-hidden="true" />
                          <span>Copy</span>
                          <span className="font-mono text-[9.5px] opacity-80">⌘C</span>
                        </span>
                      </div>

                      <pre className="mt-3.5 overflow-x-auto rounded-xl bg-[#0F172A] p-3.5 font-mono text-[11.5px] leading-relaxed text-slate-100">
                        <code>{selectedWsClip.preview}</code>
                      </pre>
                    </div>

                    <div className="mt-4 flex flex-wrap items-center justify-between gap-2 border-t border-slate-100 pt-3 text-[11px] text-slate-500">
                      <span>Sample library · Local storage only</span>
                      <span className="font-mono text-[10px] text-slate-400">
                        {workspaceClips.length} clips
                      </span>
                    </div>
                  </div>
                </div>
              </div>
            </motion.div>
          ) : (
            <motion.div
              key="popup"
              initial={{ opacity: 0, y: 14, scale: 0.985 }}
              animate={{ opacity: 1, y: 0, scale: 1 }}
              exit={{ opacity: 0, y: -10, scale: 0.985 }}
              transition={{ duration: 0.25 }}
              className="nv-card-dark mx-auto max-w-4xl overflow-hidden rounded-[24px] text-white"
            >
              {/* Search Bar */}
              <div className="p-4 pb-3">
                <search>
                  <label htmlFor="popup-search-demo" className="visually-hidden">
                    Search demo clipboard history
                  </label>
                  <div className="flex items-center gap-2.5 rounded-xl border border-white/15 bg-white/[0.06] px-3.5 py-2.5">
                    <Search size={15} className="text-slate-400" aria-hidden="true" />
                    <input
                      id="popup-search-demo"
                      type="search"
                      value={query}
                      onChange={(e) => setQuery(e.target.value)}
                      placeholder="Search clips, types (json, sql, jwt), or apps…"
                      className="w-full bg-transparent text-sm text-white placeholder:text-slate-400 focus:outline-none"
                    />
                    {query && (
                      <button
                        type="button"
                        onClick={() => setQuery("")}
                        aria-label="Clear search"
                        className="text-slate-400 hover:text-white"
                      >
                        <X size={14} />
                      </button>
                    )}
                    <kbd className="nv-kbd-dark">ESC</kbd>
                  </div>
                </search>

                {/* Profile-scoped filter chips */}
                <div className="mt-3 flex flex-wrap gap-1.5">
                  {profile.filters.map((group) => {
                    const active = activeGroup === group;
                    return (
                      <button
                        key={group}
                        type="button"
                        onClick={() => setActiveGroup(group)}
                        className={`rounded-full border px-3 py-1 text-[11px] font-semibold transition-colors ${
                          active
                            ? "border-[#2563EB] bg-[#2563EB]/30 text-white"
                            : "border-white/10 bg-white/[0.04] text-slate-300 hover:border-white/25"
                        }`}
                      >
                        {group}
                      </button>
                    );
                  })}
                </div>
              </div>

              {/* Split Pane List + Live Preview */}
              <div className="grid grid-cols-1 border-t border-white/10 md:grid-cols-[320px_minmax(0,1fr)]">
                <div className="min-w-0 max-h-[280px] space-y-1 overflow-y-auto border-b border-white/10 p-3 md:border-b-0 md:border-r">
                  {filteredClips.length === 0 ? (
                    <p className="py-10 text-center text-xs text-slate-400">
                      No matching clips. Clear filters to reset.
                    </p>
                  ) : (
                    filteredClips.map((clip) => {
                      const active = selectedClip.id === clip.id;
                      return (
                        <button
                          key={clip.id}
                          type="button"
                          onClick={() => setSelectedPopupId(clip.id)}
                          className={`flex w-full items-center gap-2.5 rounded-xl border px-2.5 py-2 text-left transition-colors ${
                            active
                              ? "border-[#2563EB]/60 bg-[#2563EB]/25"
                              : "border-transparent hover:bg-white/[0.05]"
                          }`}
                        >
                          <span
                            style={{ backgroundColor: `${clip.color}28`, color: clip.color }}
                            className="inline-flex h-7 w-7 shrink-0 items-center justify-center rounded-lg font-mono text-[8.5px] font-bold"
                          >
                            {clip.badge.slice(0, 4)}
                          </span>
                          <div className="min-w-0 flex-1">
                            <div className="truncate font-mono text-[11.5px] font-medium text-white">
                              {clip.title}
                            </div>
                            <div className="text-[10px] text-slate-400">
                              {clip.app} · {clip.time}
                            </div>
                          </div>
                        </button>
                      );
                    })
                  )}
                </div>

                <div className="flex flex-col justify-between p-4">
                  <div>
                    <div className="mb-3 flex items-center gap-2">
                      <span
                        style={{ backgroundColor: `${selectedClip.color}25`, color: selectedClip.color }}
                        className="rounded-full px-2.5 py-0.5 font-mono text-[10px] font-bold"
                      >
                        {selectedClip.badge}
                      </span>
                      <span className="text-xs text-slate-400">{selectedClip.app}</span>
                    </div>
                    <pre className="overflow-x-auto rounded-xl border border-white/10 bg-black/40 p-4 font-mono text-xs leading-relaxed text-slate-100">
                      <code>{selectedClip.preview}</code>
                    </pre>
                  </div>
                </div>
              </div>

              {/* Footer Shortcut Hints */}
              <div className="flex flex-wrap items-center justify-between gap-3 border-t border-white/10 bg-black/35 px-4 py-2.5 text-[11px] text-slate-400">
                <div className="flex flex-wrap items-center gap-3.5">
                  <span><kbd className="nv-kbd-dark mr-1">↵</kbd>Copy</span>
                  <span><kbd className="nv-kbd-dark mr-1">⇧↵</kbd>Transform</span>
                  <span><kbd className="nv-kbd-dark mr-1">↑↓</kbd>Navigate</span>
                  <span><kbd className="nv-kbd-dark mr-1">⌘P</kbd>Pin</span>
                  <span><kbd className="nv-kbd-dark mr-1">⌘⌫</kbd>Delete</span>
                </div>
                <span className="font-mono text-[10.5px]">{filteredClips.length} items</span>
              </div>
            </motion.div>
          )}
        </AnimatePresence>
      </div>
    </section>
  );
}
