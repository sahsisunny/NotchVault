import AppKit
import NotchVaultCore
import SwiftUI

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
/// 1. Hero card (Concept D icon, Website/Releases/GitHub links, 5 compact spec tiles)
/// 2. Highlights (2x2 clean grid)
/// 3. More macOS Apps (balanced 3-column equal-height grid with real bundled app icons)
/// 4. Developer footer bar (Sunny Sahsi + verified links)
public struct AboutView: View {
    @ObservedObject var store: ClipboardStore
    @ObservedObject private var updateManager = UpdateManager.shared
    @State private var showReleaseNotes = true

    @Environment(\.colorScheme) private var colorScheme
    private var isLight: Bool { colorScheme == .light }

    private var appVersion: String {
        (Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String)
            ?? "1.1.0"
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
        ),
    ]

    public init(store: ClipboardStore) {
        self.store = store
    }

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                heroCard

                softwareUpdatesCard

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
                        Text(
                            "Local-first clipboard manager and encrypted secrets vault for the MacBook notch."
                        )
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
                        subtleActionButton(
                            "GitHub", icon: "chevron.left.forwardslash.chevron.right"
                        ) {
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

    private func subtleActionButton(_ title: String, icon: String, action: @escaping () -> Void)
        -> some View
    {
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
            .overlay(
                RoundedRectangle(cornerRadius: 8, style: .continuous).strokeBorder(
                    cardBorder, lineWidth: 0.7))
        }
        .buttonStyle(.plain)
    }

    // MARK: - 1.5 Software Updates
    private var softwareUpdatesCard: some View {
        let accentAndIcon: (color: Color, icon: String, title: String, subtitle: String) = {
            switch updateManager.status {
            case .idle:
                return (
                    NotchVaultTheme.blue, "arrow.triangle.2.circlepath", "Software Updates",
                    "Check GitHub Releases for new versions of NotchVault."
                )
            case .checking:
                return (
                    NotchVaultTheme.blue, "arrow.triangle.2.circlepath", "Checking for Updates…",
                    "Contacting GitHub Releases for the latest version."
                )
            case .upToDate(let version):
                return (
                    NotchVaultTheme.mint, "checkmark.seal.fill", "You're Up to Date",
                    "NotchVault v\(version) (Build \(appBuild)) is the latest release."
                )
            case .updateAvailable(let release):
                return (
                    NotchVaultTheme.blue, "arrow.down.circle.fill",
                    "Update Available · \(release.tagName)",
                    "A newer version is ready to download, verify, and install inside the app."
                )
            case .downloading(let release, let progress):
                return (
                    NotchVaultTheme.blue, "arrow.down.circle", "Downloading \(release.tagName)…",
                    "\(Int((progress * 100).rounded()))% complete · verified with SHA-256 before install."
                )
            case .verifying(let release):
                return (
                    NotchVaultTheme.indigo, "checkmark.shield.fill",
                    "Verifying \(release.tagName)…",
                    "Checking SHA-256 hash, bundle ID, and code signature."
                )
            case .installing(let release):
                return (
                    NotchVaultTheme.mint, "arrow.clockwise.circle.fill",
                    "Installing \(release.tagName)…",
                    "Replacing app bundle and relaunching NotchVault."
                )
            case .failed(let message):
                return (
                    NotchVaultTheme.coral, "exclamationmark.triangle.fill", "Update Issue", message
                )
            }
        }()

        let lastCheckedLabel: String = {
            guard let date = updateManager.lastCheckedAt else { return "Never checked" }
            let formatter = RelativeDateTimeFormatter()
            formatter.unitsStyle = .full
            return "Last checked \(formatter.localizedString(for: date, relativeTo: Date()))"
        }()

        return cardContainer(padding: 18, radius: 14) {
            VStack(alignment: .leading, spacing: 14) {
                HStack(alignment: .center, spacing: 12) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .fill(accentAndIcon.color.opacity(isLight ? 0.12 : 0.20))
                            .frame(width: 36, height: 36)
                        if case .checking = updateManager.status {
                            ProgressView()
                                .controlSize(.small)
                        } else if case .verifying = updateManager.status {
                            ProgressView()
                                .controlSize(.small)
                        } else if case .installing = updateManager.status {
                            ProgressView()
                                .controlSize(.small)
                        } else {
                            Image(systemName: accentAndIcon.icon)
                                .font(.system(size: 16, weight: .semibold))
                                .foregroundStyle(accentAndIcon.color)
                        }
                    }

                    VStack(alignment: .leading, spacing: 2) {
                        Text(accentAndIcon.title)
                            .font(.system(size: 14.5, weight: .bold))
                            .foregroundStyle(.primary)
                        Text(accentAndIcon.subtitle)
                            .font(.system(size: 12))
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }

                    Spacer(minLength: 10)

                    HStack(spacing: 8) {
                        if let release = updateManager.availableRelease {
                            if updateManager.canSelfUpdate {
                                Button {
                                    updateManager.installAvailableUpdate()
                                } label: {
                                    HStack(spacing: 5.5) {
                                        Image(systemName: "arrow.down.to.line")
                                            .font(.system(size: 11, weight: .semibold))
                                        Text(
                                            updateManager.isBusy
                                                ? "Updating…" : "Install & Relaunch"
                                        )
                                        .font(.system(size: 12, weight: .semibold))
                                    }
                                    .foregroundStyle(.white)
                                    .padding(.horizontal, 13)
                                    .frame(height: 30)
                                    .background(
                                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                                            .fill(
                                                updateManager.isBusy
                                                    ? NotchVaultTheme.blue.opacity(0.55)
                                                    : NotchVaultTheme.blue)
                                    )
                                    .shadow(
                                        color: NotchVaultTheme.blue.opacity(0.24), radius: 4, y: 1.5
                                    )
                                }
                                .buttonStyle(.plain)
                                .disabled(updateManager.isBusy)
                            } else {
                                subtleActionButton("Open Releases", icon: "arrow.up.right.square") {
                                    openExternal(release.releaseURL.absoluteString)
                                }
                            }
                        }

                        Button {
                            updateManager.checkForUpdates(userInitiated: true, autoInstall: false)
                        } label: {
                            HStack(spacing: 5.5) {
                                Image(systemName: "arrow.clockwise")
                                    .font(.system(size: 11, weight: .semibold))
                                Text("Check for Updates")
                                    .font(.system(size: 12, weight: .medium))
                            }
                            .foregroundStyle(.primary)
                            .padding(.horizontal, 12)
                            .frame(height: 30)
                            .background(
                                recessedFill,
                                in: RoundedRectangle(cornerRadius: 8, style: .continuous)
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 8, style: .continuous).strokeBorder(
                                    cardBorder, lineWidth: 0.75))
                        }
                        .buttonStyle(.plain)
                        .disabled(updateManager.isBusy)
                    }
                }

                if case .downloading(_, let progress) = updateManager.status {
                    VStack(alignment: .leading, spacing: 4) {
                        ProgressView(value: progress)
                            .progressViewStyle(.linear)
                            .tint(NotchVaultTheme.blue)
                    }
                }

                if let release = updateManager.availableRelease ?? updateManager.latestReleaseInfo {
                    let isUpdateAvailable = updateManager.availableRelease != nil
                    let groups =
                        release.noteGroups.isEmpty
                        ? (release.notes.isEmpty
                            ? [] : [AppReleaseNoteGroup(title: "Highlights", items: release.notes)])
                        : release.noteGroups

                    VStack(alignment: .leading, spacing: 8) {
                        HStack(spacing: 10) {
                            Button {
                                showReleaseNotes.toggle()
                            } label: {
                                HStack(spacing: 4.5) {
                                    Image(
                                        systemName: showReleaseNotes
                                            ? "chevron.down" : "chevron.right"
                                    )
                                    .font(.system(size: 9.5, weight: .bold))
                                    Text(
                                        showReleaseNotes
                                            ? "Hide What's New"
                                            : "What's New in \(release.tagName)"
                                    )
                                    .font(.system(size: 11.5, weight: .semibold))
                                }
                                .foregroundStyle(NotchVaultTheme.blue)
                            }
                            .buttonStyle(.plain)

                            if isUpdateAvailable && release.zipSizeBytes > 0 {
                                Text(
                                    ByteCountFormatter.string(
                                        fromByteCount: release.zipSizeBytes, countStyle: .file)
                                )
                                .font(.system(size: 10.5, weight: .medium))
                                .foregroundStyle(.secondary)
                            }
                            Spacer()
                            if isUpdateAvailable,
                                let reason = updateManager.selfUpdateUnavailableReason
                            {
                                Text(reason)
                                    .font(.system(size: 10.5))
                                    .foregroundStyle(.secondary)
                            }
                        }

                        if showReleaseNotes {
                            VStack(alignment: .leading, spacing: 10) {
                                if groups.isEmpty {
                                    Text("No release notes were provided for \(release.tagName).")
                                        .font(.system(size: 11.5))
                                        .foregroundStyle(.secondary)
                                } else {
                                    ForEach(groups, id: \.title) { group in
                                        let tint = releaseSectionTint(for: group.title)
                                        VStack(alignment: .leading, spacing: 5) {
                                            Text(group.title)
                                                .font(.system(size: 10.5, weight: .bold))
                                                .foregroundStyle(tint)
                                                .padding(.horizontal, 7)
                                                .padding(.vertical, 2)
                                                .background(
                                                    tint.opacity(isLight ? 0.10 : 0.18),
                                                    in: Capsule()
                                                )

                                            VStack(alignment: .leading, spacing: 4) {
                                                ForEach(group.items, id: \.self) { note in
                                                    HStack(alignment: .top, spacing: 7) {
                                                        Circle()
                                                            .fill(tint.opacity(0.85))
                                                            .frame(width: 4.5, height: 4.5)
                                                            .padding(.top, 6)
                                                        Text(note)
                                                            .font(.system(size: 12))
                                                            .foregroundStyle(.primary.opacity(0.88))
                                                            .fixedSize(
                                                                horizontal: false, vertical: true)
                                                    }
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                            .padding(12)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(
                                recessedFill,
                                in: RoundedRectangle(cornerRadius: 10, style: .continuous)
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(
                                    cardBorder.opacity(0.75), lineWidth: 0.65))
                        }
                    }
                }

                Divider().opacity(isLight ? 0.6 : 0.35)

                HStack(spacing: 18) {
                    HStack(spacing: 10) {
                        NotchVaultToggle(
                            isOn: Binding(
                                get: { store.settings.autoCheckUpdates },
                                set: { val in store.updateSettings { $0.autoCheckUpdates = val } }
                            ),
                            tint: NotchVaultTheme.blue,
                            isLight: isLight,
                            compact: true
                        )
                        VStack(alignment: .leading, spacing: 1) {
                            Text("Check automatically")
                                .font(.system(size: 12, weight: .semibold))
                            Text("Check GitHub Releases on launch and every 6 hours")
                                .font(.system(size: 10.5))
                                .foregroundStyle(.secondary)
                        }
                    }

                    Spacer(minLength: 8)

                    HStack(spacing: 10) {
                        NotchVaultToggle(
                            isOn: Binding(
                                get: { store.settings.autoInstallUpdates },
                                set: { val in store.updateSettings { $0.autoInstallUpdates = val } }
                            ),
                            tint: NotchVaultTheme.mint,
                            isLight: isLight,
                            compact: true
                        )
                        VStack(alignment: .leading, spacing: 1) {
                            Text("Auto-install updates")
                                .font(.system(size: 12, weight: .semibold))
                            Text("Download, verify SHA-256, and relaunch automatically")
                                .font(.system(size: 10.5))
                                .foregroundStyle(.secondary)
                        }
                    }
                }

                HStack(spacing: 6) {
                    Text(lastCheckedLabel)
                        .font(.system(size: 10.5))
                        .foregroundStyle(.tertiary)
                    Text("·")
                        .font(.system(size: 10.5))
                        .foregroundStyle(.tertiary)
                    Text("SHA-256 verified · GitHub Releases")
                        .font(.system(size: 10.5))
                        .foregroundStyle(.tertiary)
                    Spacer()
                }
            }
        }
    }

    private func releaseSectionTint(for title: String) -> Color {
        switch title.lowercased() {
        case "new": return NotchVaultTheme.mint
        case "fixed": return NotchVaultTheme.coral
        case "improved": return NotchVaultTheme.blue
        case "security": return NotchVaultTheme.indigo
        case "removed": return NotchVaultTheme.amber
        default: return NotchVaultTheme.blue
        }
    }

    private func openExternal(_ rawURL: String) {
        if let url = URL(string: rawURL) {
            NSWorkspace.shared.open(url)
        }
    }

    // MARK: - 3. More macOS Apps (Balanced 3-Column Equal-Height Grid with Real Icons)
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
                    if let img = NotchVaultAppIcon.bundledIcon(
                        named: app.iconResource, bundleIdentifier: app.bundleID)
                    {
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
                            NSWorkspace.shared.openApplication(
                                at: installedURL, configuration: NSWorkspace.OpenConfiguration())
                        } else if let url = URL(string: app.websiteURL) {
                            NSWorkspace.shared.open(url)
                        }
                    }
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundStyle(.primary)
                    .fixedSize()
                    .padding(.horizontal, 12)
                    .frame(height: 26)
                    .background(
                        cardBackground, in: RoundedRectangle(cornerRadius: 7, style: .continuous)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 7, style: .continuous).strokeBorder(
                            cardBorder, lineWidth: 0.75)
                    )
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
                        .background(
                            NotchVaultTheme.blue.opacity(isLight ? 0.10 : 0.18),
                            in: RoundedRectangle(cornerRadius: 8, style: .continuous)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 8, style: .continuous).strokeBorder(
                                NotchVaultTheme.blue.opacity(0.24), lineWidth: 0.6))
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
            .frame(
                maxWidth: .infinity, maxHeight: fillHeight ? .infinity : nil,
                alignment: fillHeight ? .topLeading : .leading
            )
            .background(
                cardBackground, in: RoundedRectangle(cornerRadius: radius, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: radius, style: .continuous).strokeBorder(
                    cardBorder, lineWidth: 0.75)
            )
            .shadow(color: .black.opacity(isLight ? 0.03 : 0.20), radius: 5, y: 1.5)
    }
}
