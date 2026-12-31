# NotchVault

A local-first, native macOS clipboard manager and AES-256-GCM encrypted secrets vault built around the MacBook notch.

**Version:** `1.2.0` · **License:** [MIT](LICENSE) · **Dependencies:** Zero third-party dependencies · **Website:** [notchvault.sunnysahsi.com](https://notchvault.sunnysahsi.com) · **Demos:** [Trailer & Walkthrough](https://notchvault.sunnysahsi.com/#videos) · **Repo:** [github.com/sahsisunny/NotchVault](https://github.com/sahsisunny/NotchVault)

## Highlights

- **MacBook Notch Shelf** — Compact shelf tucked beneath the notch with **Recent**, **Pinned**, **Vault**, **Tray** (drag-and-drop file parking), and **Notes** (multiple notes with bullet/numbered lists & inline on-device rephrase) tabs, 5 dimension presets (`Mini` to `Wide`), independent light/dark theme, inline search, and `⌘1–⌘9` quick copy.
- **Paste Queue (`⌥⌘V`), Quick Transforms & Burn Clips** — Queue up to 20 clips for sequential pasting, open one-click format/color/case transforms and **Rephrase & Auto-Queue** right from any notch row, trigger contextual copy-banner action chips, and set `30s`–`15m` self-destructing burn timers.
- **Optional Animations (Off by Default)** — Dedicated **Animations** tab in Settings combining Reduce Animation with optional Copy Capture, Notch Opening, and Deletion animations (`None` by default).
- **In-App Auto-Updates** — Built-in zero-dependency updater in **About** and the menu bar backed by GitHub Releases with SHA-256 and code signature verification, readable What's New release notes, and automatic relaunch.
- **Encrypted Secrets Vault** — Automatically detects passwords, API keys, and tokens, encrypts them with **AES-256-GCM** using a 256-bit key stored in macOS Keychain (`kSecAttrAccessibleWhenUnlockedThisDeviceOnly`), masks previews, supports inline renaming with 40+ brand provider icons, and gates reveal with Touch ID / device authentication.
- **Type-Aware Inspector** — Dedicated preview cards and quick actions for URLs (including domain copy, tracking removal, query stripping, Markdown, QR code), code & snippets, JSON trees & model generation, JWT decoding (with expiry and unsigned-verification warning), Base64, UUID, Unix timestamps, shell commands, images (with OCR), PDFs, files, colors, and plain text.
- **On-Device Text Polish (`⌘⇧P`)** — Refines copied plain text from any app (Slack, WhatsApp, email, browser) into polite, formal, human-sounding writing with proper capitalisation via Apple Intelligence (`FoundationModels`). Zero em-dashes, double hyphens, or added emojis. Suggests your macOS system language first with a custom dropdown covering **19 Apple Intelligence–supported languages** plus **Hindi & Hinglish (Beta)**. Runs non-destructively (**Suggest on Copy** pill with **Use & Copy** and **Undo**) or on demand via `⌘⇧P` — no Accessibility permission required, and strictly skips code, URLs, short text, excluded apps, and Vault secrets.
- **On-Device Intelligence** — Smart local categorization, tagging, and organization across customizable multi-profile collection catalogs with zero cloud uploads or telemetry.
- **Multi-Select, Pagination & Recovery** — Bulk pin/delete (with optional particle vanish effect), incremental pagination for large/unlimited histories, versioned history storage with automatic migration, and corrupt-file backup recovery.
- **Customizable Global Shortcuts** — Interactive shortcut recorders with tactile high-contrast keycaps plus duplicate and macOS system-shortcut conflict detection.
- **Type-Based Sounds** — Optional subtle macOS sound cues by clip type (off by default).

## Requirements

- macOS 14.0 (Sonoma) or later
- Swift 6.0+ / Xcode 16+

## Build, Test & Package

```bash
# Clone the repository
git clone https://github.com/sahsisunny/NotchVault.git
cd NotchVault

# Run unit tests
swift test

# Debug build & run
swift build
.build/debug/NotchVault

# Release build & signed .app bundle (outputs dist/NotchVault.app)
./scripts/package-app.sh
```

To publish a GitHub Release automatically (ad-hoc signed, **no Apple Developer account required**):

```bash
git tag v1.2.0
git push origin v1.2.0
```

You can also trigger the `Release` workflow manually from the **Actions** tab on GitHub. It runs tests, builds the release `.app`, packages both `.dmg` and `.zip` plus `SHA256SUMS.txt`, and publishes them to GitHub Releases.

For users installing an ad-hoc signed release from GitHub, remove quarantine once after moving `NotchVault.app` into `/Applications`:

```bash
xattr -dr com.apple.quarantine /Applications/NotchVault.app
```

## Storage & Privacy

- Clipboard history, collections, settings, and images stay strictly on disk under `~/Library/Application Support/NotchVault`.
- Vault encryption keys live in macOS Keychain under service `com.notchvault.clipboard.vault` (`kSecAttrAccessibleWhenUnlockedThisDeviceOnly`).
- Zero analytics, telemetry, ads, or clipboard cloud uploads. Optional update checks contact GitHub Releases over HTTPS only and can be turned off in **About**.
- Zero Accessibility or input-monitoring permissions required — all global hotkeys (including `⌘⇧P` for Text Polish) use Carbon `RegisterEventHotKey`.

## Project Structure

- `Sources/NotchVaultCore/` — Models, storage schema & recovery, clipboard intelligence, privacy detection, smart collections, and AES-256-GCM vault.
- `Sources/NotchVault/` — SwiftUI + AppKit interface, notch panel, quick popup, global hotkeys, sound cues, animations, and bundled icons.
- `Tests/NotchVaultCoreTests/` — Core unit tests.
- `Packaging/` — macOS `Info.plist` and entitlements.
- `scripts/package-app.sh` — Release `.app` bundle builder and signer.
- `web/` — Next.js landing page deployed at [notchvault.sunnysahsi.com](https://notchvault.sunnysahsi.com).

## Open Source & Credits

- Built and maintained by [Sunny Sahsi](https://sunnysahsi.com) ([GitHub](https://github.com/sahsisunny)).
- Released under the [MIT License](LICENSE).
- See [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md) for framework and trademark notices.
- See [SECURITY.md](SECURITY.md) for security details and vulnerability reporting.
