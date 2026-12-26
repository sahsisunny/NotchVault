# Security Policy

## Local-First Architecture

- **No clipboard uploads or telemetry:** NotchVault performs zero cloud uploads, analytics, or tracking.
- **Verified in-app updates:** Optional update checks make read-only HTTPS requests to GitHub Releases only (restricted to official GitHub asset hosts, toggleable in **About**). Downloads must pass `SHA256SUMS.txt` hash verification, bundle identifier/version checks, and `codesign --verify --deep --strict` before replacing the app.
- **Storage:** History, collections, settings, and images are saved locally in `~/Library/Application Support/NotchVault`.
- **Secrets Vault:** Detected credentials and manually added secrets are encrypted with **AES-256-GCM** using a 256-bit symmetric key stored in macOS Keychain under `com.notchvault.clipboard.vault` with `kSecAttrAccessibleWhenUnlockedThisDeviceOnly`.
- **Zero AI processing on Vault items:** Encrypted secrets and sensitive text are excluded from on-device Text Polish, tagging, categorization, and inspection helpers.
- **Zero Accessibility permissions:** Global shortcuts (including `⌘⇧P` for Text Polish) use Carbon `RegisterEventHotKey` only — NotchVault does not request Accessibility, Input Monitoring, or synthetic keystroke permissions.
- **Reveal & Copy Safety:** Secret previews are masked by default; reveal requires Touch ID / device authentication, and copying a secret schedules a 30-second clipboard auto-clear.
- **JWT Decoding Notice:** JWT inspection decodes Base64URL header/payload fields locally for readability only and does **not** verify cryptographic signatures.

## Reporting a Vulnerability

If you discover a security issue, please avoid opening a public issue containing sensitive exploit details. Contact the maintainer directly via [sunnysahsi.com](https://sunnysahsi.com) or privately through [GitHub](https://github.com/sahsisunny) with:

- A brief description of the issue and affected area.
- Steps to reproduce.
- Any suggested fix (optional).

## Supported Versions

| Version | Supported |
| ------- | --------- |
| 1.0.x   | Yes       |
