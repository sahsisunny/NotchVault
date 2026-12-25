# Third-Party Notices

**NotchVault** has **zero third-party runtime or build dependencies**.

## Apple Platform Frameworks

NotchVault builds directly against system frameworks provided by Apple Inc. under the macOS SDK:

- SwiftUI
- AppKit
- Foundation
- CryptoKit
- Security
- LocalAuthentication
- Carbon (HIToolbox global hotkey registration)
- Vision (on-device OCR)
- PDFKit (on-device PDF thumbnails & text extraction)
- CoreImage (on-device QR code generation)
- UniformTypeIdentifiers
- Combine
- AVFoundation

SF Symbols and system sound assets (`/System/Library/Sounds/*.aiff`) are used at runtime directly from macOS and remain the property of Apple Inc.

## Trademark Notices

All company names, product names, and brand marks referenced by the Secrets Vault provider-recognition badges (e.g., Anthropic, OpenAI, AWS, Google, Azure, GitHub, GitLab, Stripe, Cloudflare, Vercel, Supabase, Slack, Discord, Docker, and others) are trademarks or registered trademarks of their respective owners. Their inclusion is strictly for local visual identification of user-stored API keys and tokens and implies no affiliation, sponsorship, or endorsement.
