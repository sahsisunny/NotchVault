# Changelog

All notable changes to **NotchVault** are documented in this file.
The format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/) and [Semantic Versioning](https://semver.org/).

## [1.2.0] - 2026-12-31

### Added
- **Multiple Notes with Lists & Inline Rephrase** in the Notch **Notes** tab: create up to 30 note tabs (auto-titled from each note's first non-empty line, persisted in `notes.json` with automatic migration from legacy `scratchpad.txt`), toggle bullet and numbered lists with smart Enter continuation and auto-renumbering via a selection-aware AppKit `NSTextView`, and run inline on-device **Rephrase** (**Clear**, **Formal**, **Concise**, **Casual**) with one-click **Undo**.
- **Drag-and-Drop File Tray** in the Notch **Tray** tab: park dropped files, images, links, or text temporarily, preview with Quick Look, drag back out into any app, and persist across restarts in `tray.json` with corrupt-file backup recovery.
- **Sequential Paste Queue (`⌥⌘V`)**: queue up to 20 clips with a live Notch queue bar, step through them in order using the global `⌥⌘V` hotkey (with 4-way conflict detection), and restart or clear anytime.
- **Quick Transforms & Rephrase Popover**: one-click plain-text cleanup, JSON format/minify, SQL format, Base64/JWT decode, URL tracking removal, timestamp conversion, color conversions (RGB, SwiftUI, Hex, HSL), text-case transforms, and on-device **Rephrase & Auto-Queue** (saves a new clip and adds it straight to the Paste Queue).
- **Burn Clips (Self-Destructing Clips)**: assign `30s`, `1m`, `5m`, or `15m` expiry timers with live countdown badges and automatic cleanup.
- **Contextual Action Chips** on the Notch copy banner for instant actions on newly copied colors, URLs, tracking-stripped links, timestamps, image OCR, and JSON.
- **Notch Keyboard Navigation & Inline Search**: `⌘1–⌘9` quick copy, arrow-key navigation with Return to copy, inline search, and layered Escape dismissal.

### Improved
- Dimension changes in **Settings → Notch** save automatically and flush pending writes on quit (`ClipboardStorage.flush()`).
- Removed hardcoded demo seed items so empty clipboard histories start clean.

### Fixed
- Fixed the copy-item capture animation jumping left and sliding back to center by keeping the notch panel width and x-origin constant inside a clipped `NotchCanvasContainerView` with a fixed-frame `PassThroughNotchHostingView`.
- Decoupled copy-item capture animations from the notch opening spring, removed bounce and off-notch particle/stream bleed, and kept all capture effects clipped inside the notch silhouette.
- Fixed the Notch Dimensions preview outline getting stuck open: it now dismisses on clicking outside the Notch Dimensions card, pressing Escape, closing or minimizing the window, switching tabs, or switching apps.

## [1.1.1] - 2026-12-31

### Fixed
- Fixed an infinite loop and unbounded memory spike (96%–99% CPU, multi-GB RAM growth) in `SyntaxHighlighter.tokenizeJSON(_:)` when tokenizing content containing a standalone hyphen (`-`) not followed by a digit.

## [1.1.0] - 2026-12-26

### Added
- **On-Device Text Polish (`⌘⇧P`)** powered by Apple Intelligence (`FoundationModels`): rewrites plain text from any app (including Slack and WhatsApp) into polite, formal, human-sounding prose with proper capitalisation and punctuation while preserving facts, names, URLs, `@mentions`, `#channels`, and inline code.
- Deterministic output guardrails in `TextPolishPolicy`: strips unrequested added emojis, replaces unrequested em-dashes (`—`), spaced en-dashes (`–`), and double hyphens (`--`) with commas, handles CJK text without ASCII word breaks, and skips code, URLs, paths, short text (< 3 words / 10 chars), excluded apps, and Vault secrets.
- **Suggest on Copy** non-destructive Notch banner with live loading spinner, cancel button, **Use & Copy** action (keeps original clipboard untouched until clicked), **Undo** restoration, and row-level **Polish** / **Undo** pills.
- **Communication Language** custom dropdown in Settings suggesting the macOS system language first, followed by 19 languages verified against `SystemLanguageModel.default.supportsLocale(...)` plus **Hindi** and **Hinglish** marked **Beta** (best-effort).
- Global `⌘⇧P` shortcut recorder (with 3-way conflict detection), menu bar item, Clip Inspector **Polish** action (with undo tracking), and optional **Polish** Notch quick action — all without requiring Accessibility permissions.
- Native macOS application main menu bar (App, File, Edit, View, Window, Help) with live-synced Polish Clipboard, Monitoring, Notch Shelf, and Appearance items.

## [1.0.1] - 2026-12-26

### Added
- In-app auto-updater in About and the menu bar with automatic launch/periodic update checks, optional auto-install, SHA-256 checksum verification, signature verification, and automatic relaunch.
- Readable What's New release notes in About, grouped by category with no Markdown syntax, raw links, or code blocks.
- Dedicated Animations tab in Settings combining the Reduce Animation toggle with Copy Capture, Notch Opening, and Deletion animation pickers (plus a live delete sample preview).
- Optional None mode for copy capture, notch open/close, and deletion animations, defaulting to None with sounds off by default.
- Click-outside dismissal for open modal sheets (while keeping confirmation alerts and child popovers protected).

### Improved
- Appearance and Keyboard Shortcuts in Settings now use full-width stacked rows with high-contrast individual shortcut keycaps.
- Polished Manage Collections, Snippet Editor, and Diff modals with unified card styling, headers, close buttons, and action buttons.
- Simplified the Workspace header subtitle (removed clip count and Local text when monitoring is active), removed the redundant Behavior status strip, and removed the About Highlights card.

### Fixed
- Fixed a launch crash in GitHub Actions macOS 15 builds caused by SwiftPM's executable resource bundle lookup missing Contents/Resources/.

## [1.0.0] - 2026-12-25

### Added
- Native macOS 14+ clipboard manager and MacBook notch shelf with customizable presets, themes, copy animations, opening animations, and row quick actions.
- AES-256-GCM encrypted Secrets Vault backed by macOS Keychain with masked previews, Touch ID reveal, inline title editing, and brand provider icons.
- Type-aware inspector for URLs, code/snippets, JSON, JWT, Base64, UUID, Unix timestamps, shell commands, images (OCR), PDFs, files, colors, and plain text.
- On-device categorization, smart tagging, and multi-profile collection catalog (hides empty collections).
- Customizable global shortcuts with interactive recorders and duplicate/system conflict detection.
- Multi-select history actions, bulk delete with particle vanish animation, and incremental pagination.
- Versioned atomic JSON storage (`schemaVersion = 2`) with corrupt-file backup recovery and user-facing error banners.
- Lifecycle resilience across display changes, Spaces, full-screen apps, and wake-from-sleep.
- Optional type-based macOS sound cues (off by default) and smooth toggle switches.
- Release packaging script (`scripts/package-app.sh`), `Info.plist`, entitlements, MIT license, and open-source documentation.
