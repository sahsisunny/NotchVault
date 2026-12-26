# Changelog

All notable changes to **NotchVault** are documented in this file.
The format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/) and [Semantic Versioning](https://semver.org/).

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
