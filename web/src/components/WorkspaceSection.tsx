"use client";

import { useState } from "react";
import { AnimatePresence, motion } from "framer-motion";
import {
  Clock,
  Folder,
  Home,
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
  const [activeGroup, setActiveGroup] = useState("All");
  const [selectedPopupId, setSelectedPopupId] = useState(DEMO_CLIPS[0].id);

  const profile = PROFILES.find((p) => p.id === profileId) ?? PROFILES[0];
  const maxColCount = Math.max(1, ...profile.collections.map((c) => c.count));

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
              className="nv-card-light mx-auto grid max-w-5xl overflow-hidden rounded-[26px] md:grid-cols-[216px_minmax(0,1fr)]"
            >
              {/* Authentic macOS Sidebar */}
              <aside
                aria-label="Workspace sidebar preview"
                className="border-b border-slate-200/80 bg-[#F8FAFE] p-3.5 md:border-b-0 md:border-r"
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
                    <span className="inline-flex items-center gap-2"><Home size={13} /> Dashboard</span>
                  </li>
                  <li className="flex items-center justify-between rounded-lg px-2.5 py-1.5">
                    <span className="inline-flex items-center gap-2"><Clock size={13} className="text-[#0EA5E9]" /> All History</span>
                    <span className="font-mono text-[10px] text-slate-400">127</span>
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
                  <span>{profile.name}</span>
                  <span>Auto</span>
                </div>
                <ul className="space-y-0.5 text-[11.5px] font-medium text-slate-600">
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

              {/* Main Dashboard Canvas */}
              <div className="bg-[#F2F6FC] p-5 sm:p-6">
                <div className="mb-4 flex flex-wrap items-center justify-between gap-2">
                  <div>
                    <h3 className="text-lg font-bold text-slate-900">Dashboard · {profile.name}</h3>
                    <p className="text-xs text-slate-500">{profile.tagline}</p>
                  </div>
                  <span className="inline-flex items-center gap-1.5 rounded-full border border-slate-200 bg-white px-3 py-1 text-[11px] font-semibold text-slate-700">
                    <ShieldCheck size={12} className="text-[#10B981]" aria-hidden="true" />
                    Empty collections hidden
                  </span>
                </div>

                {/* 4-Card KPI Strip */}
                <div className="grid grid-cols-2 gap-2.5 sm:grid-cols-4">
                  {[
                    { label: "All Clips", val: "127", sub: "+19 today", color: "#2563EB" },
                    { label: "Pinned", val: "14", sub: "Quick access", color: "#F59E0B" },
                    { label: "Vault", val: "8", sub: "AES-256-GCM", color: "#10B981" },
                    { label: "Collections", val: String(profile.collections.length), sub: "Active", color: "#4F46E5" },
                  ].map((kpi) => (
                    <div key={kpi.label} className="rounded-xl border border-slate-200/80 bg-white p-3">
                      <div className="flex items-center gap-2">
                        <span
                          style={{ backgroundColor: `${kpi.color}1C`, color: kpi.color }}
                          className="h-2 w-2 rounded-full"
                          aria-hidden="true"
                        />
                        <span className="text-[11px] font-medium text-slate-500">{kpi.label}</span>
                      </div>
                      <div className="mt-1 font-mono text-xl font-bold text-slate-900">{kpi.val}</div>
                      <div className="text-[10px] text-slate-400">{kpi.sub}</div>
                    </div>
                  ))}
                </div>

                {/* Top Collections Progress Bars */}
                <div className="mt-4 rounded-xl border border-slate-200/80 bg-white p-4">
                  <div className="mb-3 flex items-center justify-between text-xs font-bold text-slate-900">
                    <span>Top {profile.name} Collections</span>
                    <LayoutGrid size={13} className="text-slate-400" aria-hidden="true" />
                  </div>
                  <div className="grid gap-3 sm:grid-cols-2">
                    {profile.collections.map((col) => (
                      <div key={col.name}>
                        <div className="mb-1 flex items-center justify-between text-[11.5px]">
                          <span className="font-medium text-slate-800">{col.name}</span>
                          <span className="font-mono text-[10.5px] font-semibold text-slate-500">
                            {col.count}
                          </span>
                        </div>
                        <div className="h-1.5 overflow-hidden rounded-full bg-slate-100">
                          <motion.div
                            initial={{ width: 0 }}
                            animate={{ width: `${Math.round((col.count / maxColCount) * 100)}%` }}
                            transition={{ duration: 0.45, ease: [0.22, 1, 0.36, 1] }}
                            style={{ backgroundColor: col.color }}
                            className="h-full rounded-full"
                          />
                        </div>
                      </div>
                    ))}
                  </div>
                </div>

                {/* Clipboard Breakdown Stacked Bar */}
                <div className="mt-4 rounded-xl border border-slate-200/80 bg-white p-4">
                  <div className="mb-2 text-xs font-bold text-slate-900">Clipboard Breakdown</div>
                  <div className="flex h-2.5 gap-0.5 overflow-hidden rounded-full">
                    <div className="w-[34%] bg-[#5E5CE6]" />
                    <div className="w-[22%] bg-[#30D158]" />
                    <div className="w-[18%] bg-[#0A84FF]" />
                    <div className="w-[14%] bg-[#FF375F]" />
                    <div className="w-[12%] bg-[#FF9F0A]" />
                  </div>
                  <div className="mt-2.5 flex flex-wrap gap-x-4 gap-y-1 text-[11px] font-medium text-slate-600">
                    <span className="inline-flex items-center gap-1.5"><i className="h-2 w-2 rounded-full bg-[#5E5CE6]" />Code 34%</span>
                    <span className="inline-flex items-center gap-1.5"><i className="h-2 w-2 rounded-full bg-[#30D158]" />Data 22%</span>
                    <span className="inline-flex items-center gap-1.5"><i className="h-2 w-2 rounded-full bg-[#0A84FF]" />Web 18%</span>
                    <span className="inline-flex items-center gap-1.5"><i className="h-2 w-2 rounded-full bg-[#FF375F]" />Media 14%</span>
                    <span className="inline-flex items-center gap-1.5"><i className="h-2 w-2 rounded-full bg-[#FF9F0A]" />Files 12%</span>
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
              <div className="grid border-t border-white/10 md:grid-cols-[320px_minmax(0,1fr)]">
                <div className="max-h-[280px] space-y-1 overflow-y-auto border-b border-white/10 p-3 md:border-b-0 md:border-r">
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
