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

private struct ProjectResourceLink: Identifiable {
    let id: String
    let title: String
    let subtitle: String
    let detail: String
    let icon: String
    let url: String
}

/// Native macOS About page matching the structured layout:
/// 1. Hero card (Concept D icon, Website/Releases/GitHub links, 5 compact spec tiles)
/// 2. Highlights (2x2 clean grid)
/// 3. Resources & Links (balanced 3x2 grid: landing page, releases, changelog, security, privacy, terms)
/// 4. More macOS Apps (balanced 3-column equal-height grid with real bundled app icons)
/// 5. Developer footer bar (Sunny Sahsi + verified links)
public struct AboutView: View {
    @ObservedObject var store: ClipboardStore
    var onOpenSettings: () -> Void
    var onRerunOnboarding: () -> Void

    @Environment(\.colorScheme) private var colorScheme
    private var isLight: Bool { colorScheme == .light }

    private var appVersion: String {
        (Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String) ?? "1.0.0"
    }

    private var appBuild: String {
        (Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String) ?? "1"
    }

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
    private let releasesURL = "https://github.com/sahsisunny/NotchVault/releases"
    private let websiteURL = "https://notchvault.sunnysahsi.com"
    private let changelogURL = "https://notchvault.sunnysahsi.com/changelog"
    private let securityURL = "https://notchvault.sunnysahsi.com/security"
    private let privacyURL = "https://notchvault.sunnysahsi.com/privacy"
    private let termsURL = "https://notchvault.sunnysahsi.com/terms"

    private var resourceLinks: [ProjectResourceLink] {
        [
            ProjectResourceLink(
                id: "landing",
                title: "Landing Page",
                subtitle: "notchvault.sunnysahsi.com",
                detail: "Interactive tour, trailer, and feature demos.",
                icon: "globe",
                url: websiteURL
            ),
            ProjectResourceLink(
                id: "releases",
                title: "GitHub Releases",
                subtitle: "v\(appVersion) · DMG & ZIP",
                detail: "Download builds and verify SHA-256 checksums.",
                icon: "arrow.down.circle",
                url: releasesURL
            ),
            ProjectResourceLink(
                id: "changelog",
                title: "Changelog",
                subtitle: "Release history",
                detail: "Version notes, fixes, and shipped improvements.",
                icon: "list.bullet.rectangle",
                url: changelogURL
            ),
            ProjectResourceLink(
                id: "security",
                title: "Security",
                subtitle: "Encryption & Vault",
                detail: "How AES-256-GCM and Keychain protect secrets.",
                icon: "lock.shield",
                url: securityURL
            ),
            ProjectResourceLink(
                id: "privacy",
                title: "Privacy Policy",
                subtitle: "notchvault.sunnysahsi.com/privacy",
                detail: "Zero telemetry, local storage, and app exclusions.",
                icon: "hand.raised",
                url: privacyURL
            ),
            ProjectResourceLink(
                id: "terms",
                title: "Terms & License",
                subtitle: "notchvault.sunnysahsi.com/terms",
                detail: "MIT open-source license and distribution terms.",
                icon: "doc.plaintext",
                url: termsURL
            )
        ]
    }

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

                resourcesLinksSection

                moreMacAppsSection

                developerFooterCard
            }
            .padding(24)
            .frame(maxWidth: 940, alignment: .leading)
            .frame(maxWidth: .infinity, alignment: .center)
        }
        .background(NotchVaultTheme.canvas(isLight: isLight))
        .navigationTitle("About")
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
                        Text("v\(appVersion) (Build \(appBuild))")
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
                            openExternal(websiteURL)
                        }
                        subtleActionButton("Releases", icon: "arrow.down.circle") {
                            openExternal(releasesURL)
                        }
                        subtleActionButton("GitHub", icon: "chevron.left.forwardslash.chevron.right") {
                            openExternal(repoURL)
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

    // MARK: - 3. Resources & Links (Landing Page, Releases, Security, Privacy, Issues)
    private var resourcesLinksSection: some View {
        let rows: [[ProjectResourceLink]] = stride(from: 0, to: resourceLinks.count, by: 3).map {
            Array(resourceLinks[$0..<min($0 + 3, resourceLinks.count)])
        }

        return VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                Text("Resources & Links")
                    .font(.system(size: 15, weight: .bold))
                Spacer()
                Button("Open Releases") {
                    openExternal(releasesURL)
                }
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(NotchVaultTheme.blue)
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 2)

            Grid(horizontalSpacing: 12, verticalSpacing: 12) {
                ForEach(Array(rows.enumerated()), id: \.offset) { _, row in
                    GridRow {
                        ForEach(row) { link in
                            resourceLinkCard(link)
                        }
                    }
                }
            }
            .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func resourceLinkCard(_ link: ProjectResourceLink) -> some View {
        Button {
            openExternal(link.url)
        } label: {
            cardContainer(padding: 13, radius: 12, fillHeight: true) {
                VStack(alignment: .leading, spacing: 7) {
                    HStack(spacing: 8) {
                        Image(systemName: link.icon)
                            .font(.system(size: 12.5, weight: .semibold))
                            .foregroundStyle(NotchVaultTheme.blue)
                            .frame(width: 26, height: 26)
                            .background(NotchVaultTheme.blue.opacity(isLight ? 0.10 : 0.18), in: RoundedRectangle(cornerRadius: 7, style: .continuous))

                        VStack(alignment: .leading, spacing: 1) {
                            Text(link.title)
                                .font(.system(size: 12.5, weight: .semibold))
                                .foregroundStyle(.primary)
                                .lineLimit(1)
                            Text(link.subtitle)
                                .font(.system(size: 10, design: .monospaced))
                                .foregroundStyle(.tertiary)
                                .lineLimit(1)
                        }

                        Spacer(minLength: 4)

                        Image(systemName: "arrow.up.right")
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundStyle(.tertiary)
                    }

                    Text(link.detail)
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .buttonStyle(.plain)
        .help("Open \(link.url)")
    }

    private func openExternal(_ rawURL: String) {
        if let url = URL(string: rawURL) {
            NSWorkspace.shared.open(url)
        }
    }

    // MARK: - 4. More macOS Apps (Balanced 3-Column Equal-Height Grid with Real Icons)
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

            Grid(horizontalSpacing: 12, verticalSpacing: 12) {
                GridRow {
                    ForEach(macApps) { app in
                        macAppCard(app)
                    }
                }
            }
            .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func macAppCard(_ app: MacCompanionApp) -> some View {
        let installedURL = app.installedURL
        return cardContainer(padding: 14, radius: 13, fillHeight: true) {
            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .center, spacing: 10) {
                    if let img = NotchVaultAppIcon.bundledIcon(named: app.iconResource, bundleIdentifier: app.bundleID) {
                        Image(nsImage: img)
                            .resizable()
                            .interpolation(.high)
                            .scaledToFit()
                            .frame(width: 42, height: 42)
                            .shadow(color: .black.opacity(isLight ? 0.12 : 0.30), radius: 3, y: 1.5)
                    } else {
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .fill(app.accent)
                            .frame(width: 42, height: 42)
                    }

                    VStack(alignment: .leading, spacing: 2) {
                        Text(app.name)
                            .font(.system(size: 13.5, weight: .bold))
                            .lineLimit(1)
                        Text("v\(app.version)")
                            .font(.system(size: 10.5, design: .monospaced))
                            .foregroundStyle(.tertiary)
                            .lineLimit(1)
                    }
                    Spacer(minLength: 0)
                }

                Text(app.summary)
                    .font(.system(size: 11.5))
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)

                Spacer(minLength: 2)

                HStack(alignment: .center, spacing: 8) {
                    Text(app.category)
                        .font(.system(size: 9.5, weight: .semibold))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 3)
                        .background(recessedFill, in: Capsule())
                        .overlay(Capsule().strokeBorder(cardBorder.opacity(0.7), lineWidth: 0.5))

                    Spacer(minLength: 4)

                    Button(installedURL != nil ? "Open" : "Learn More") {
                        if let installedURL {
                            NSWorkspace.shared.openApplication(at: installedURL, configuration: NSWorkspace.OpenConfiguration())
                        } else if let url = URL(string: app.websiteURL) {
                            NSWorkspace.shared.open(url)
                        }
                    }
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundStyle(.primary)
                    .fixedSize()
                    .padding(.horizontal, 12)
                    .frame(height: 26)
                    .background(cardBackground, in: RoundedRectangle(cornerRadius: 7, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 7, style: .continuous).strokeBorder(cardBorder, lineWidth: 0.75))
                    .buttonStyle(.plain)
                }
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
        fillHeight: Bool = false,
        @ViewBuilder content: () -> Content
    ) -> some View {
        content()
            .padding(padding)
            .frame(maxWidth: .infinity, maxHeight: fillHeight ? .infinity : nil, alignment: fillHeight ? .topLeading : .leading)
            .background(cardBackground, in: RoundedRectangle(cornerRadius: radius, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: radius, style: .continuous).strokeBorder(cardBorder, lineWidth: 0.75))
            .shadow(color: .black.opacity(isLight ? 0.03 : 0.20), radius: 5, y: 1.5)
    }
}
