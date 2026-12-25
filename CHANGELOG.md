# Changelog

All notable changes to **NotchVault** are documented in this file.
The format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/) and [Semantic Versioning](https://semver.org/).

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
