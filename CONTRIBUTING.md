# Contributing to NotchVault

Thank you for your interest in contributing to **NotchVault**!

## Development Setup

1. Clone [github.com/sahsisunny/NotchVault](https://github.com/sahsisunny/NotchVault) and ensure macOS 14+ with Swift 6.0+ is installed.
2. Run tests and build:
   ```bash
   swift test
   swift build
   ```
3. Run the app:
   ```bash
   .build/debug/NotchVault
   ```

## Guidelines

- **Zero third-party dependencies:** Keep NotchVault built strictly on Apple system frameworks.
- **Privacy first:** Never add network telemetry, analytics, or external AI/cloud calls. Vault plaintext must never touch disk or logs.
- **Swift 6 concurrency:** Keep builds free of warnings and data-race diagnostics.
- **Accessibility:** Add `.accessibilityLabel` / `.accessibilityHint` to icon-only and custom interactive controls.
- **Tests:** Add focused unit tests in `Tests/NotchVaultCoreTests/` for changes in `NotchVaultCore`.

## Submitting Changes

- Keep pull requests focused and describe the user-facing change clearly.
- Verify `swift test && swift build` passes with zero warnings before submitting.
- Contributions are licensed under the project's [MIT License](LICENSE).
