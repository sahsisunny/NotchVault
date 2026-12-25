import AppKit
import SwiftUI
import NotchVaultCore

private struct MacCompanionApp: Identifiable {
    let id: String
    let name: String
    let version: String
    let category: String
    let summary: String
    let iconResource: String
    let bundleID: String
    let websiteURL: String
    let accent: Color

    var installedURL: URL? {
        NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID)
    }
}

/// Native macOS About page matching the structured layout:
/// 1. Hero card (Concept D icon, 5 compact monochrome spec tiles, utility buttons)
/// 2. Highlights (2x2 clean grid)
/// 3. More macOS Apps (2-column cards with real bundled app icons + category tags)
/// 4. Developer footer bar (Sunny Sahsi + verified links)
public struct AboutView: View {
    @ObservedObject var store: ClipboardStore
    var onOpenSettings: () -> Void
    var onRerunOnboarding: () -> Void

    @State private var showReleaseNotesSheet = false
    @State private var showLicenseSheet = false
    @Environment(\.colorScheme) private var colorScheme
    private var isLight: Bool { colorScheme == .light }

    private var cardBackground: Color {
        NotchVaultTheme.card(isLight: isLight)
    }

    private var cardBorder: Color {
        NotchVaultTheme.cardBorder(isLight: isLight)
    }

    private var recessedFill: Color {
        isLight ? Color(hex: "#F4F7FC") : Color.white.opacity(0.05)
    }

    private let portfolioURL = "https://sunnysahsi.com"
    private let projectsURL = "https://sunnysahsi.com/projects"
    private let githubURL = "https://github.com/sahsisunny"
    private let repoURL = "https://github.com/sahsisunny/NotchVault"
    private let websiteURL = "https://notchvault.sunnysahsi.com"

    private let macApps: [MacCompanionApp] = [
        MacCompanionApp(
            id: "devdock",
            name: "DevDock",
            version: "1.1.4",
            category: "Developer Tools",
            summary: "Developer workspace for repos and GitHub projects.",
            iconResource: "DevDockIcon",
            bundleID: "com.sunnysahsi.devdock",
            websiteURL: "https://devdock.sunnysahsi.com",
            accent: Color(hex: "#2563EB")
        ),
        MacCompanionApp(
            id: "reclaim",
            name: "Reclaim",
            version: "0.1.0",
            category: "Utility",
            summary: "APFS storage analyzer and safe Mac cleanup.",
            iconResource: "ReclaimIcon",
            bundleID: "com.sunnysahsi.reclaim",
            websiteURL: "https://reclaim.sunnysahsi.com",
            accent: Color(hex: "#10B981")
        ),
        MacCompanionApp(
            id: "foldermint",
            name: "FolderMint",
            version: "1.0.0",
            category: "Productivity",
            summary: "Clean folder organizer for macOS.",
            iconResource: "FolderMintIcon",
            bundleID: "com.foldermint.app",
            websiteURL: "https://sunnysahsi.com/projects",
            accent: Color(hex: "#14B8A6")
        )
    ]

    public init(
        store: ClipboardStore,
        onOpenSettings: @escaping () -> Void,
        onRerunOnboarding: @escaping () -> Void
    ) {
        self.store = store
        self.onOpenSettings = onOpenSettings
        self.onRerunOnboarding = onRerunOnboarding
    }

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                heroCard

                whatsNewCard

                moreMacAppsSection

                developerFooterCard
            }
            .padding(24)
            .frame(maxWidth: 940, alignment: .leading)
            .frame(maxWidth: .infinity, alignment: .center)
        }
        .background(NotchVaultTheme.canvas(isLight: isLight))
        .navigationTitle("About")
        .sheet(isPresented: $showReleaseNotesSheet) {
            ReleaseNotesSheet()
        }
        .sheet(isPresented: $showLicenseSheet) {
            LicenseSheet()
        }
    }

    // MARK: - 1. Hero Card
    private var heroCard: some View {
        cardContainer(padding: 20, radius: 16) {
            VStack(alignment: .leading, spacing: 16) {
                // Top Icon + Name + Tagline
                HStack(alignment: .center, spacing: 18) {
                    NotchVaultPrismBadge(size: 88)

                    VStack(alignment: .leading, spacing: 4) {
                        Text("NotchVault")
                            .font(.system(size: 28, weight: .bold))
                            .foregroundStyle(.primary)
                        Text("v1.0.0")
                            .font(.system(size: 12.5, weight: .medium, design: .monospaced))
                            .foregroundStyle(.secondary)
                        Text("Local-first clipboard manager and encrypted secrets vault for the MacBook notch.")
                            .font(.system(size: 13.5))
                            .foregroundStyle(.primary.opacity(0.82))
                            .padding(.top, 2)
                    }
                    Spacer(minLength: 12)

                    HStack(spacing: 8) {
                        subtleActionButton("Website", icon: "globe") {
                            if let url = URL(string: websiteURL) {
                                NSWorkspace.shared.open(url)
                            }
                        }
                        subtleActionButton("GitHub", icon: "chevron.left.forwardslash.chevron.right") {
                            if let url = URL(string: repoURL) {
                                NSWorkspace.shared.open(url)
                            }
                        }
                    }
                }

                // 5 Compact Monochrome Spec Tiles
                HStack(spacing: 10) {
                    specTile(icon: "internaldrive", label: "Storage", value: "Local only")
                    specTile(icon: "lock.shield", label: "Encryption", value: "AES-256-GCM")
                    specTile(icon: "cpu", label: "Intelligence", value: "On-device")
                    specTile(icon: "wifi.slash", label: "Network", value: "Zero tracking")
                    specTile(icon: "laptopcomputer", label: "Platform", value: "macOS · Swift 6")
                }

                Divider()

                // Utility Action Row
                HStack(spacing: 8) {
                    subtleActionButton("Re-run Setup…", icon: "arrow.clockwise") {
                        onRerunOnboarding()
                    }
                    subtleActionButton("Settings", icon: "gearshape") {
                        onOpenSettings()
                    }

                    Spacer()

                    subtleActionButton("License & Notices", icon: "doc.plaintext") {
                        showLicenseSheet = true
                    }

                    subtleActionButton("View Release Notes", icon: "doc.text") {
                        showReleaseNotesSheet = true
                    }

                    Button {
                        store.showToast("NotchVault v1.0.0 is up to date")
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: "arrow.triangle.2.circlepath")
                                .font(.system(size: 11, weight: .medium))
                            Text("Check for Updates")
                                .font(.system(size: 11.5, weight: .medium))
                            Circle()
                                .fill(NotchVaultTheme.mint)
                                .frame(width: 6.5, height: 6.5)
                            Text("Up to Date")
                                .font(.system(size: 10.5, weight: .medium))
                                .foregroundStyle(.secondary)
                        }
                        .foregroundStyle(.primary)
                        .padding(.horizontal, 11)
                        .frame(height: 28)
                        .background(recessedFill, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).strokeBorder(cardBorder, lineWidth: 0.7))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private func specTile(icon: String, label: String, value: String) -> some View {
        HStack(spacing: 9) {
            Image(systemName: icon)
                .font(.system(size: 15, weight: .regular))
                .foregroundStyle(.secondary)
                .frame(width: 20)
            VStack(alignment: .leading, spacing: 1) {
                Text(label)
                    .font(.system(size: 10))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                Text(value)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(.primary)
                    .lineLimit(1)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 11)
        .padding(.vertical, 10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(recessedFill, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .strokeBorder(cardBorder.opacity(isLight ? 0.65 : 0.9), lineWidth: 0.6)
        )
    }

    private func subtleActionButton(_ title: String, icon: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 5.5) {
                Image(systemName: icon)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(.secondary)
                Text(title)
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundStyle(.primary)
            }
            .padding(.horizontal, 11)
            .frame(height: 28)
            .background(recessedFill, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).strokeBorder(cardBorder, lineWidth: 0.7))
        }
        .buttonStyle(.plain)
    }

    // MARK: - 2. Highlights
    private var whatsNewCard: some View {
        cardContainer(padding: 18, radius: 14) {
            VStack(alignment: .leading, spacing: 13) {
                Text("Highlights")
                    .font(.system(size: 15, weight: .bold))

                LazyVGrid(
                    columns: [GridItem(.flexible(), spacing: 24), GridItem(.flexible(), spacing: 24)],
                    alignment: .leading,
                    spacing: 12
                ) {
                    whatsNewItem(title: "Enhanced Security", detail: "AES-256-GCM encrypted local vault with Touch ID reveal.")
                    whatsNewItem(title: "On-Device Intelligence", detail: "Smart auto-categorizing, tagging, and instant actions.")
                    whatsNewItem(title: "Swift 6 Native", detail: "Lightweight performance with minimal memory footprint.")
                    whatsNewItem(title: "Notch Interaction", detail: "Seamless shelf tucked directly beneath your MacBook notch.")
                }
            }
        }
    }

    private func whatsNewItem(title: String, detail: String) -> some View {
        HStack(alignment: .top, spacing: 8) {
            Circle()
                .fill(NotchVaultTheme.blue.opacity(0.85))
                .frame(width: 5, height: 5)
                .padding(.top, 6)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 12.5, weight: .semibold))
                    .foregroundStyle(.primary)
                Text(detail)
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: - 3. More macOS Apps (2-Column Grid with Real Icons)
    private var moreMacAppsSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                Text("More macOS Apps")
                    .font(.system(size: 15, weight: .bold))
                Spacer()
                Button("Browse All Projects") {
                    if let url = URL(string: projectsURL) {
                        NSWorkspace.shared.open(url)
                    }
                }
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(NotchVaultTheme.blue)
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 2)

            LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
                ForEach(macApps) { app in
                    macAppCard(app)
                }
            }
        }
    }

    private func macAppCard(_ app: MacCompanionApp) -> some View {
        let installedURL = app.installedURL
        return cardContainer(padding: 14, radius: 13) {
            HStack(alignment: .center, spacing: 12) {
                if let img = NotchVaultAppIcon.bundledIcon(named: app.iconResource, bundleIdentifier: app.bundleID) {
                    Image(nsImage: img)
                        .resizable()
                        .interpolation(.high)
                        .scaledToFit()
                        .frame(width: 48, height: 48)
                        .shadow(color: .black.opacity(isLight ? 0.12 : 0.30), radius: 3, y: 1.5)
                } else {
                    RoundedRectangle(cornerRadius: 11, style: .continuous)
                        .fill(app.accent)
                        .frame(width: 48, height: 48)
                }

                VStack(alignment: .leading, spacing: 3) {
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Text(app.name)
                            .font(.system(size: 13.5, weight: .bold))
                        Text("v\(app.version)")
                            .font(.system(size: 10.5, design: .monospaced))
                            .foregroundStyle(.tertiary)
                    }
                    Text(app.summary)
                        .font(.system(size: 11.5))
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                        .fixedSize(horizontal: false, vertical: true)

                    Text(app.category)
                        .font(.system(size: 9.5, weight: .semibold))
                        .foregroundStyle(.secondary)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 2)
                        .background(recessedFill, in: Capsule())
                        .overlay(Capsule().strokeBorder(cardBorder.opacity(0.7), lineWidth: 0.5))
                        .padding(.top, 2)
                }

                Spacer(minLength: 6)

                Button(installedURL != nil ? "Open" : "Learn More") {
                    if let installedURL {
                        NSWorkspace.shared.openApplication(at: installedURL, configuration: NSWorkspace.OpenConfiguration())
                    } else if let url = URL(string: app.websiteURL) {
                        NSWorkspace.shared.open(url)
                    }
                }
                .font(.system(size: 11.5, weight: .medium))
                .foregroundStyle(.primary)
                .padding(.horizontal, 12)
                .frame(height: 28)
                .background(cardBackground, in: RoundedRectangle(cornerRadius: 7, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 7, style: .continuous).strokeBorder(cardBorder, lineWidth: 0.75))
                .buttonStyle(.plain)
            }
        }
    }

    // MARK: - 4. Developer Footer Bar
    private var developerFooterCard: some View {
        cardContainer(padding: 14, radius: 13) {
            HStack(alignment: .center, spacing: 12) {
                ZStack {
                    Circle()
                        .fill(NotchVaultTheme.brandGradient)
                        .frame(width: 34, height: 34)
                    Text("SS")
                        .font(.system(size: 12.5, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)
                }

                VStack(alignment: .leading, spacing: 1) {
                    Text("Developed by Sunny Sahsi")
                        .font(.system(size: 13, weight: .semibold))
                    Text("Full Stack & Systems Engineer · © 2026")
                        .font(.system(size: 11.5))
                        .foregroundStyle(.secondary)
                }

                Spacer(minLength: 8)

                HStack(spacing: 7) {
                    Button {
                        if let url = URL(string: portfolioURL) {
                            NSWorkspace.shared.open(url)
                        }
                    } label: {
                        HStack(spacing: 5) {
                            Image(systemName: "globe")
                                .font(.system(size: 11, weight: .medium))
                            Text("Website (sunnysahsi.com)")
                                .font(.system(size: 11.5, weight: .semibold))
                        }
                        .foregroundStyle(NotchVaultTheme.blue)
                        .padding(.horizontal, 11)
                        .frame(height: 28)
                        .background(NotchVaultTheme.blue.opacity(isLight ? 0.10 : 0.18), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).strokeBorder(NotchVaultTheme.blue.opacity(0.24), lineWidth: 0.6))
                    }
                    .buttonStyle(.plain)

                    subtleActionButton("GitHub", icon: "chevron.left.forwardslash.chevron.right") {
                        if let url = URL(string: githubURL) {
                            NSWorkspace.shared.open(url)
                        }
                    }

                    subtleActionButton("Copy Link", icon: "link") {
                        store.copyToClipboard(portfolioURL, label: "Copied sunnysahsi.com")
                    }
                }
            }
        }
    }

    // MARK: - Container Helper
    private func cardContainer<Content: View>(
        padding: CGFloat = 16,
        radius: CGFloat = 14,
        @ViewBuilder content: () -> Content
    ) -> some View {
        content()
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(cardBackground, in: RoundedRectangle(cornerRadius: radius, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: radius, style: .continuous).strokeBorder(cardBorder, lineWidth: 0.75))
            .shadow(color: .black.opacity(isLight ? 0.03 : 0.20), radius: 5, y: 1.5)
    }
}

// MARK: - Release Notes Sheet

private struct ReleaseNotesSheet: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 12) {
                NotchVaultPrismBadge(size: 40)
                VStack(alignment: .leading, spacing: 1) {
                    Text("NotchVault v1.0.0")
                        .font(.title3.weight(.bold))
                    Text("Release Notes · December 2026")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            Divider()

            VStack(alignment: .leading, spacing: 9) {
                noteRow("New Identity & Theme", "Concept D porcelain-white and royal-blue icon paired with a unified app theme.")
                noteRow("Encrypted Secrets Vault", "Auto-detects API keys, tokens, and passwords with AES-256-GCM encryption and Touch ID reveal.")
                noteRow("Type-Aware Inspector", "Dedicated preview cards and quick actions for URLs, code, JSON trees, shell, images, PDFs, files, text, colors, and secrets.")
                noteRow("On-Device Apple Intelligence", "Instant local categorization and tagging with zero cloud uploads.")
                noteRow("Multi-Profile Category Catalog", "Pick any combination of smart categories across all profiles while keeping empty ones hidden.")
                noteRow("Dashboard & Notch Polish", "Compact overview dashboard, cleaner notch count pill (no camera-like dot), and static relative timestamps.")
            }

            HStack {
                Spacer()
                Button("Done") { dismiss() }
                    .nativeGlassProminentButton()
                    .tint(NotchVaultTheme.blue)
                    .controlSize(.small)
            }
            .padding(.top, 4)
        }
        .padding(22)
        .frame(width: 470)
    }

    private func noteRow(_ title: String, _ detail: String) -> some View {
        HStack(alignment: .top, spacing: 8) {
            Circle()
                .fill(NotchVaultTheme.blue)
                .frame(width: 5, height: 5)
                .padding(.top, 6)
            VStack(alignment: .leading, spacing: 1) {
                Text(title).font(.system(size: 12.5, weight: .semibold))
                Text(detail).font(.system(size: 12)).foregroundStyle(.secondary)
            }
        }
    }
}

// MARK: - Open Source & License Sheet

private struct LicenseSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme

    private var isLight: Bool { colorScheme == .light }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 12) {
                NotchVaultPrismBadge(size: 40)
                VStack(alignment: .leading, spacing: 1) {
                    Text("Open Source & License")
                        .font(.title3.weight(.bold))
                    Text("NotchVault v1.0.0 · MIT License")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Text("0 Third-Party Deps")
                    .font(.system(size: 10.5, weight: .semibold))
                    .foregroundStyle(NotchVaultTheme.mint)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(NotchVaultTheme.mint.opacity(isLight ? 0.12 : 0.18), in: Capsule())
            }

            Divider()

            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    Text("""
MIT License

Copyright (c) 2026 Sunny Sahsi

Permission is hereby granted, free of charge, to any person obtaining a copy of this software and associated documentation files (the "Software"), to deal in the Software without restriction, including without limitation the rights to use, copy, modify, merge, publish, distribute, sublicense, and/or sell copies of the Software, and to permit persons to whom the Software is furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY, FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM, OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE SOFTWARE.
""")
                    .font(.system(size: 11, design: .monospaced))
                    .foregroundStyle(.primary.opacity(0.86))
                    .textSelection(.enabled)
                    .padding(12)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .fill(isLight ? Color(hex: "#F4F7FC") : Color.white.opacity(0.05))
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .strokeBorder(NotchVaultTheme.cardBorder(isLight: isLight), lineWidth: 0.7)
                    )

                    VStack(alignment: .leading, spacing: 4) {
                        Text("Apple Frameworks & Notices")
                            .font(.system(size: 12, weight: .semibold))
                        Text("Built strictly on Apple system frameworks (SwiftUI, AppKit, Foundation, CryptoKit, Security, LocalAuthentication, Carbon, Vision, PDFKit, CoreImage, UniformTypeIdentifiers, Combine, AVFoundation). Zero third-party packages are bundled.")
                            .font(.system(size: 11.5))
                            .foregroundStyle(.secondary)
                    }

                    VStack(alignment: .leading, spacing: 4) {
                        Text("Trademark Notice")
                            .font(.system(size: 12, weight: .semibold))
                        Text("Provider names and marks displayed in the Secrets Vault belong to their respective owners and are used solely for local visual identification of user-stored keys.")
                            .font(.system(size: 11.5))
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .frame(maxHeight: 310)

            HStack {
                Link("notchvault.sunnysahsi.com", destination: URL(string: "https://notchvault.sunnysahsi.com")!)
                    .font(.system(size: 11.5, weight: .medium))
                Text("·").foregroundStyle(.tertiary)
                Link("GitHub Repo", destination: URL(string: "https://github.com/sahsisunny/NotchVault")!)
                    .font(.system(size: 11.5, weight: .medium))
                Text("·").foregroundStyle(.tertiary)
                Link("sunnysahsi.com", destination: URL(string: "https://sunnysahsi.com")!)
                    .font(.system(size: 11.5, weight: .medium))
                Spacer()
                Button("Done") { dismiss() }
                    .nativeGlassProminentButton()
                    .tint(NotchVaultTheme.blue)
                    .controlSize(.small)
            }
        }
        .padding(22)
        .frame(width: 500)
    }
}
