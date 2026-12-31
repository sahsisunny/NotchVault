import AppKit
import SwiftUI
import UniformTypeIdentifiers
import NotchVaultCore

/// Card-based Settings page matching AboutView's Porcelain + Royal Blue design language:
/// distinct rounded cards for General, Notch Dimensions, Behavior & Intelligence,
/// Privacy & Retention, Storage, and Data Management.
public struct SettingsView: View {
    @ObservedObject var store: ClipboardStore
    var onRerunOnboarding: () -> Void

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

    private enum SettingsTab: String, CaseIterable, Identifiable {
        case general = "General"
        case notch = "Notch"
        case animations = "Animations"
        case behavior = "Behavior"
        case privacy = "Privacy"
        case storage = "Storage & Data"

        var id: String { rawValue }

        var icon: String {
            switch self {
            case .general: return "gearshape"
            case .notch: return "macbook.gen2"
            case .animations: return "wand.and.stars"
            case .behavior: return "sparkles"
            case .privacy: return "lock.shield"
            case .storage: return "internaldrive"
            }
        }
    }

    @State private var activeTab: SettingsTab = .general
    @Namespace private var tabNamespace
    @StateObject private var shortcutRecorder = ShortcutRecorderController()
    @ObservedObject private var launchAtLogin = LaunchAtLoginManager.shared
    @State private var showFactoryResetAlert = false
    @State private var isPreviewingDelete = false
    @State private var deletePreviewTask: Task<Void, Never>?

    public init(store: ClipboardStore, onRerunOnboarding: @escaping () -> Void) {
        self.store = store
        self.onRerunOnboarding = onRerunOnboarding
    }

    public var body: some View {
        VStack(spacing: 0) {
            // Centered sticky top category tab bar
            HStack {
                Spacer(minLength: 0)
                settingsTabBar
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 28)
            .padding(.top, 16)
            .padding(.bottom, 12)
            .frame(maxWidth: 1120, alignment: .center)
            .frame(maxWidth: .infinity, alignment: .center)

            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    switch activeTab {
                    case .general:
                        generalCard
                            .transition(.opacity)
                    case .notch:
                        notchDimensionsCard
                            .transition(.opacity)
                    case .animations:
                        animationsCard
                            .transition(.opacity)
                    case .behavior:
                        behaviorCard
                            .transition(.opacity)
                    case .privacy:
                        privacyCard
                            .transition(.opacity)
                    case .storage:
                        storageCard
                            .transition(.opacity)
                        dataManagementCard
                            .transition(.opacity)
                        factoryResetCard
                            .transition(.opacity)
                    }
                }
                .padding(.horizontal, 28)
                .padding(.bottom, 28)
                .padding(.top, 4)
                .frame(maxWidth: 1120, alignment: .leading)
                .frame(maxWidth: .infinity, alignment: .center)
                .animation(.easeOut(duration: 0.18), value: activeTab)
            }
        }
        .background(NotchVaultTheme.canvas(isLight: isLight))
        .navigationTitle("Settings")
        .onAppear {
            store.refreshStorageUsage()
            launchAtLogin.refresh()
        }
        .onChange(of: activeTab) { _, newTab in
            if newTab != .general {
                shortcutRecorder.stop()
            }
            if newTab != .notch && store.isPreviewingNotchSize {
                store.endNotchSizePreview()
            }
            if newTab != .animations {
                deletePreviewTask?.cancel()
                isPreviewingDelete = false
            }
            if newTab == .storage {
                store.refreshStorageUsage()
            }
        }
        .onDisappear {
            shortcutRecorder.stop()
            store.endNotchSizePreview()
        }
        .alert("Factory Reset NotchVault?", isPresented: $showFactoryResetAlert) {
            Button("Cancel", role: .cancel) {}
            Button("Reset Everything", role: .destructive) {
                store.factoryReset()
                onRerunOnboarding()
            }
        } message: {
            Text("This permanently deletes all clipboard history, encrypted Vault secrets, the Keychain encryption key, saved images, and collections, and resets every setting (including shortcuts and Launch at Login) to defaults. This cannot be undone.")
        }
    }

    private var settingsTabBar: some View {
        HStack(spacing: 4) {
            ForEach(SettingsTab.allCases) { tab in
                let isSelected = activeTab == tab
                Button {
                    withAnimation(.spring(response: 0.28, dampingFraction: 0.85)) {
                        activeTab = tab
                    }
                } label: {
                    HStack(spacing: 6.5) {
                        Image(systemName: tab.icon)
                            .font(.system(size: 12, weight: isSelected ? .semibold : .medium))
                        Text(tab.rawValue)
                            .font(.system(size: 12.5, weight: isSelected ? .semibold : .medium))
                            .lineLimit(1)
                    }
                    .foregroundStyle(isSelected ? .white : .primary.opacity(0.78))
                    .padding(.horizontal, 14)
                    .frame(height: 31)
                    .background {
                        if isSelected {
                            Capsule(style: .continuous)
                                .fill(NotchVaultTheme.blue)
                                .shadow(color: NotchVaultTheme.blue.opacity(isLight ? 0.24 : 0.35), radius: 5, y: 1.5)
                                .matchedGeometryEffect(id: "settingsActiveTab", in: tabNamespace)
                        }
                    }
                    .contentShape(Capsule(style: .continuous))
                }
                .buttonStyle(.plain)
            }
        }
        .padding(4)
        .background(
            Capsule(style: .continuous)
                .fill(cardBackground)
        )
        .overlay(
            Capsule(style: .continuous)
                .strokeBorder(cardBorder, lineWidth: 0.75)
        )
        .shadow(color: Color.black.opacity(isLight ? 0.04 : 0.20), radius: 5, y: 1.5)
    }

    // MARK: - 1. General Tab (Balanced Full-Space Bento Grid)
    private var generalCard: some View {
        let recommended = store.activeProfile.profileSpecificCollections
        return VStack(alignment: .leading, spacing: 14) {
            // Row 1: Full-width Hero Profile Card with recommended collection chips
            cardContainer {
                VStack(alignment: .leading, spacing: 14) {
                    HStack(alignment: .center, spacing: 14) {
                        ZStack {
                            RoundedRectangle(cornerRadius: 11, style: .continuous)
                                .fill(
                                    LinearGradient(
                                        colors: [NotchVaultTheme.blue, NotchVaultTheme.indigo],
                                        startPoint: .topLeading,
                                        endPoint: .bottomTrailing
                                    )
                                )
                                .frame(width: 44, height: 44)
                                .shadow(color: NotchVaultTheme.blue.opacity(0.28), radius: 6, y: 2)
                            Image(systemName: store.activeProfile.systemImage)
                                .font(.system(size: 19, weight: .semibold))
                                .foregroundStyle(.white)
                        }
                        VStack(alignment: .leading, spacing: 3) {
                            HStack(spacing: 8) {
                                Text("Profile")
                                    .font(.system(size: 16, weight: .bold))
                                Text(store.activeProfile.rawValue)
                                    .font(.system(size: 11, weight: .semibold))
                                    .foregroundStyle(NotchVaultTheme.blue)
                                    .padding(.horizontal, 9)
                                    .padding(.vertical, 2.5)
                                    .background(NotchVaultTheme.blue.opacity(isLight ? 0.10 : 0.20), in: Capsule())
                            }
                            Text(store.activeProfile.subtitle)
                                .font(.system(size: 12.5))
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        subtleButton("Re-run Setup…", icon: "arrow.clockwise") {
                            onRerunOnboarding()
                        }
                    }

                    // Active profile's recommended category preview pills
                    VStack(alignment: .leading, spacing: 7) {
                        Text("RECOMMENDED COLLECTIONS")
                            .font(.system(size: 9.5, weight: .bold))
                            .tracking(0.5)
                            .foregroundStyle(.tertiary)
                        LazyVGrid(columns: [GridItem(.adaptive(minimum: 140), spacing: 8)], alignment: .leading, spacing: 8) {
                            ForEach(recommended) { col in
                                HStack(spacing: 6) {
                                    Image(systemName: col.icon)
                                        .font(.system(size: 10.5, weight: .semibold))
                                        .foregroundStyle(Color(hex: col.colorHex))
                                    Text(col.name)
                                        .font(.system(size: 11, weight: .medium))
                                        .foregroundStyle(.primary)
                                        .lineLimit(1)
                                    Spacer(minLength: 0)
                                }
                                .padding(.horizontal, 9)
                                .padding(.vertical, 6)
                                .background(recessedFill, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                                .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).strokeBorder(cardBorder.opacity(0.65), lineWidth: 0.6))
                            }
                        }
                    }
                }
            }

            // Row 2: Full-Width Appearance Card
            cardContainer {
                VStack(alignment: .leading, spacing: 14) {
                    HStack(spacing: 11) {
                        ZStack {
                            RoundedRectangle(cornerRadius: 9, style: .continuous)
                                .fill(NotchVaultTheme.indigo.opacity(isLight ? 0.13 : 0.22))
                                .frame(width: 34, height: 34)
                            Image(systemName: "sun.max.fill")
                                .font(.system(size: 15, weight: .semibold))
                                .foregroundStyle(NotchVaultTheme.indigo)
                        }
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Appearance")
                                .font(.system(size: 14.5, weight: .bold))
                            Text("Match macOS or choose Light / Dark mode.")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }

                    HStack(spacing: 14) {
                        ForEach(AppearanceMode.allCases) { mode in
                            appearanceThumbnailCard(mode)
                                .frame(maxWidth: .infinity)
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }

            // Row 3: Full-Width Keyboard Shortcuts Card
            cardContainer {
                let quickBinding = store.settings.quickPopupShortcut
                let workspaceBinding = store.settings.workspaceShortcut
                let polishBinding = store.settings.polishTextShortcut
                let hasCustomShortcuts = quickBinding != .defaultQuickPopup
                    || workspaceBinding != .defaultWorkspace
                    || polishBinding != .defaultPolishText
                let quickDup = quickBinding.conflicts(with: workspaceBinding) || quickBinding.conflicts(with: polishBinding)
                let workspaceDup = workspaceBinding.conflicts(with: quickBinding) || workspaceBinding.conflicts(with: polishBinding)
                let polishDup = polishBinding.conflicts(with: quickBinding) || polishBinding.conflicts(with: workspaceBinding)
                let hasDuplicateShortcut = quickDup || workspaceDup || polishDup

                VStack(alignment: .leading, spacing: 12) {
                    HStack(spacing: 11) {
                        ZStack {
                            RoundedRectangle(cornerRadius: 9, style: .continuous)
                                .fill(NotchVaultTheme.amber.opacity(isLight ? 0.14 : 0.22))
                                .frame(width: 34, height: 34)
                            Image(systemName: "command")
                                .font(.system(size: 15, weight: .semibold))
                                .foregroundStyle(NotchVaultTheme.amber)
                        }
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Keyboard Shortcuts")
                                .font(.system(size: 14.5, weight: .bold))
                            Text("Click a global shortcut row to record a new key combo.")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Spacer(minLength: 6)
                        if hasCustomShortcuts {
                            subtleButton("Reset", icon: "arrow.counterclockwise") {
                                shortcutRecorder.stop()
                                store.updateSettings {
                                    $0.quickPopupShortcut = .defaultQuickPopup
                                    $0.workspaceShortcut = .defaultWorkspace
                                    $0.polishTextShortcut = .defaultPolishText
                                }
                            }
                            .accessibilityLabel("Reset global shortcuts to defaults")
                            .accessibilityHint("Restores Quick Search to ⌘⇧V, Open Workspace to ⌘⇧Space, and Polish Clipboard to ⌘⇧P")
                        }
                    }

                    VStack(spacing: 8) {
                        shortcutRecorderRow(
                            title: "Quick Search",
                            subtitle: "Toggle the floating quick search popup anywhere",
                            icon: "magnifyingglass",
                            iconTint: NotchVaultTheme.blue,
                            target: .quickPopup,
                            binding: quickBinding,
                            isDuplicate: quickDup
                        )
                        shortcutRecorderRow(
                            title: "Open Workspace",
                            subtitle: "Bring the full NotchVault workspace window forward",
                            icon: "macwindow",
                            iconTint: NotchVaultTheme.indigo,
                            target: .workspace,
                            binding: workspaceBinding,
                            isDuplicate: workspaceDup
                        )
                        shortcutRecorderRow(
                            title: "Polish Clipboard",
                            subtitle: "Rewrite politely in \(store.settings.textPolishLanguage.resolved().rawValue) via Apple Intelligence",
                            icon: "character.bubble",
                            iconTint: NotchVaultTheme.violet,
                            target: .polishText,
                            binding: polishBinding,
                            isDuplicate: polishDup
                        )

                        if hasDuplicateShortcut {
                            shortcutDuplicateBanner("Duplicate shortcut — two global actions share the same keys")
                        }

                        Divider()
                            .opacity(isLight ? 0.55 : 0.35)
                            .padding(.vertical, 2)

                        shortcutMiniRow(
                            "Search List",
                            subtitle: "Focus the search bar in Workspace or Quick Search",
                            icon: "text.magnifyingglass",
                            keys: "⌘F"
                        )
                        shortcutMiniRow(
                            "Delete Clip",
                            subtitle: "Delete the selected clip from history",
                            icon: "trash",
                            keys: "⌘⌫"
                        )
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .animation(.easeOut(duration: 0.15), value: shortcutRecorder.recordingTarget)
                .animation(.easeOut(duration: 0.15), value: shortcutRecorder.validationHint)
                .animation(.easeOut(duration: 0.15), value: hasDuplicateShortcut)
            }

            // Row 3: Startup & Background Card
            startupAndBackgroundCard
        }
    }

    private var startupAndBackgroundCard: some View {
        let badgeInfo: (text: String, color: Color) = {
            switch launchAtLogin.status {
            case .enabled: return ("Enabled", NotchVaultTheme.mint)
            case .requiresApproval: return ("Needs Approval", NotchVaultTheme.amber)
            case .notRegistered, .notFound: return ("Off", .secondary)
            case .unavailable: return ("App Bundle Only", .secondary)
            }
        }()

        return cardContainer {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 12) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 9, style: .continuous)
                            .fill(NotchVaultTheme.mint.opacity(isLight ? 0.13 : 0.22))
                            .frame(width: 36, height: 36)
                        Image(systemName: "sunrise.fill")
                            .font(.system(size: 15.5, weight: .semibold))
                            .foregroundStyle(NotchVaultTheme.mint)
                    }
                    VStack(alignment: .leading, spacing: 2) {
                        HStack(spacing: 8) {
                            Text("Launch at Login")
                                .font(.system(size: 14, weight: .bold))
                            Text(badgeInfo.text)
                                .font(.system(size: 10.5, weight: .semibold))
                                .foregroundStyle(badgeInfo.color)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 2)
                                .background(badgeInfo.color.opacity(isLight ? 0.11 : 0.20), in: Capsule())
                        }
                        Text("Start NotchVault silently in the notch and menu bar when you sign in.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer(minLength: 10)
                    if launchAtLogin.status == .requiresApproval {
                        subtleButton("Open Login Items…", icon: "gearshape") {
                            launchAtLogin.openSystemSettings()
                        }
                    }
                    NotchVaultToggle(
                        isOn: Binding(
                            get: { launchAtLogin.isEnabled },
                            set: { enabled in launchAtLogin.setEnabled(enabled) }
                        ),
                        tint: NotchVaultTheme.mint,
                        isLight: isLight
                    )
                    .disabled(!launchAtLogin.isBundledApp)
                    .opacity(launchAtLogin.isBundledApp ? 1.0 : 0.5)
                    .accessibilityLabel("Launch at Login")
                }

                if let message = launchAtLogin.errorMessage ?? {
                    if case .unavailable(let reason) = launchAtLogin.status { return reason }
                    return nil
                }() {
                    HStack(spacing: 7) {
                        Image(systemName: "info.circle.fill")
                            .font(.system(size: 11.5))
                            .foregroundStyle(NotchVaultTheme.amber)
                        Text(message)
                            .font(.system(size: 11.5))
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 7)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(NotchVaultTheme.amber.opacity(isLight ? 0.08 : 0.14), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                } else if launchAtLogin.status == .requiresApproval {
                    HStack(spacing: 7) {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .font(.system(size: 11.5))
                            .foregroundStyle(NotchVaultTheme.amber)
                        Text("Approve NotchVault in System Settings → General → Login Items to finish enabling startup.")
                            .font(.system(size: 11.5))
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 7)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(NotchVaultTheme.amber.opacity(isLight ? 0.08 : 0.14), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                }

                HStack(spacing: 8) {
                    Image(systemName: "bolt.shield.fill")
                        .font(.system(size: 11.5))
                        .foregroundStyle(NotchVaultTheme.blue)
                    Text("Runs in the background until you quit — closing the window keeps clipboard monitoring, hotkeys, and the notch active. Use Quit NotchVault (⌘Q) in the menu bar to exit.")
                        .font(.system(size: 11.5))
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 8)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(recessedFill, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).strokeBorder(cardBorder.opacity(0.65), lineWidth: 0.6))
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func shortcutRecorderRow(
        title: String,
        subtitle: String,
        icon: String,
        iconTint: Color,
        target: ShortcutRecorderTarget,
        binding: ShortcutBinding,
        isDuplicate: Bool
    ) -> some View {
        let isRecording = shortcutRecorder.recordingTarget == target
        let hintText = isRecording ? (shortcutRecorder.validationHint ?? "Press modifier + key, or Esc to cancel") : nil
        let systemWarning = binding.systemConflictWarning
        let capBorderOverride: Color? = {
            if isDuplicate { return NotchVaultTheme.coral.opacity(0.75) }
            if systemWarning != nil { return NotchVaultTheme.amber.opacity(0.80) }
            return nil
        }()

        return VStack(alignment: .leading, spacing: 4) {
            Button {
                shortcutRecorder.toggleRecording(for: target) { newBinding in
                    store.updateSettings { settings in
                        switch target {
                        case .quickPopup:
                            settings.quickPopupShortcut = newBinding
                        case .workspace:
                            settings.workspaceShortcut = newBinding
                        case .polishText:
                            settings.polishTextShortcut = newBinding
                        }
                    }
                }
            } label: {
                HStack(spacing: 12) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .fill(iconTint.opacity(isLight ? 0.12 : 0.20))
                            .frame(width: 30, height: 30)
                        Image(systemName: icon)
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(iconTint)
                    }

                    VStack(alignment: .leading, spacing: 1.5) {
                        HStack(spacing: 6) {
                            Text(title)
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundStyle(.primary)
                                .lineLimit(1)
                            Text("Global")
                                .font(.system(size: 9.5, weight: .semibold))
                                .foregroundStyle(iconTint)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(iconTint.opacity(isLight ? 0.11 : 0.18), in: Capsule())
                        }
                        Text(subtitle)
                            .font(.system(size: 11))
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }

                    Spacer(minLength: 10)

                    if isRecording {
                        HStack(spacing: 5) {
                            Image(systemName: "record.circle")
                                .font(.system(size: 11, weight: .semibold))
                            Text("Press shortcut…")
                                .font(.system(size: 11.5, weight: .semibold))
                        }
                        .foregroundStyle(NotchVaultTheme.blue)
                        .padding(.horizontal, 12)
                        .frame(height: 28)
                        .background(
                            RoundedRectangle(cornerRadius: 7.5, style: .continuous)
                                .fill(NotchVaultTheme.blue.opacity(isLight ? 0.10 : 0.20))
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 7.5, style: .continuous)
                                .strokeBorder(NotchVaultTheme.blue, lineWidth: 1.5)
                        )
                        .shadow(color: NotchVaultTheme.blue.opacity(isLight ? 0.18 : 0.30), radius: 5, y: 1)
                    } else {
                        HStack(spacing: 8) {
                            shortcutKeycapsView(binding.displayString, borderOverride: capBorderOverride)
                            Image(systemName: "pencil")
                                .font(.system(size: 10.5, weight: .semibold))
                                .foregroundStyle(.secondary.opacity(0.85))
                                .frame(width: 18, height: 18)
                        }
                    }
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 9)
                .background(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(isRecording ? NotchVaultTheme.blue.opacity(isLight ? 0.06 : 0.12) : recessedFill.opacity(0.75))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .strokeBorder(
                            isRecording ? NotchVaultTheme.blue.opacity(0.55) : cardBorder.opacity(0.75),
                            lineWidth: isRecording ? 1.1 : 0.75
                        )
                )
                .contentShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            }
            .buttonStyle(.plain)
            .help(isRecording ? "Press a shortcut with ⌘, ⌥, or ⌃ (Esc to cancel)" : "Click to record a new shortcut for \(title)")
            .accessibilityLabel(isRecording ? "\(title) shortcut recorder, listening" : "\(title) global shortcut, \(binding.displayString)")
            .accessibilityHint(isRecording ? "Press a key combination including Command, Option, or Control, or press Escape to cancel" : "Click to record a new global keyboard shortcut")

            if let hintText {
                let isValidationHint = shortcutRecorder.validationHint != nil
                HStack(spacing: 4) {
                    Image(systemName: isValidationHint ? "exclamationmark.circle.fill" : "keyboard")
                        .font(.system(size: 9.5, weight: .semibold))
                    Text(hintText)
                        .font(.system(size: 10, weight: .medium))
                }
                .foregroundStyle(isValidationHint ? (isLight ? Color(hex: "#B45309") : NotchVaultTheme.amber) : NotchVaultTheme.blue)
                .padding(.leading, 8)
            } else if let systemWarning {
                shortcutSystemWarningPill(systemWarning)
            }
        }
    }

    private func shortcutDuplicateBanner(_ message: String) -> some View {
        let ink = isLight ? Color(hex: "#B91C1C") : NotchVaultTheme.coral
        return HStack(spacing: 6) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.system(size: 10.5, weight: .semibold))
                .foregroundStyle(ink)
            Text(message)
                .font(.system(size: 10.5, weight: .medium))
                .foregroundStyle(ink)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 9)
        .padding(.vertical, 6)
        .background(NotchVaultTheme.coral.opacity(isLight ? 0.10 : 0.16), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).strokeBorder(NotchVaultTheme.coral.opacity(0.36), lineWidth: 0.7))
        .accessibilityElement(children: .combine)
    }

    private func shortcutSystemWarningPill(_ message: String) -> some View {
        let ink = isLight ? Color(hex: "#B45309") : NotchVaultTheme.amber
        return HStack(spacing: 5) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.system(size: 9.5, weight: .semibold))
                .foregroundStyle(ink)
            Text(message)
                .font(.system(size: 10, weight: .medium))
                .foregroundStyle(ink)
                .lineLimit(2)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 3.5)
        .background(NotchVaultTheme.amber.opacity(isLight ? 0.12 : 0.18), in: Capsule())
        .overlay(Capsule().strokeBorder(NotchVaultTheme.amber.opacity(0.35), lineWidth: 0.65))
        .padding(.leading, 4)
        .accessibilityElement(children: .combine)
    }

    private func shortcutMiniRow(
        _ title: String,
        subtitle: String,
        icon: String,
        keys: String
    ) -> some View {
        HStack(spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(isLight ? Color.black.opacity(0.055) : Color.white.opacity(0.09))
                    .frame(width: 30, height: 30)
                Image(systemName: icon)
                    .font(.system(size: 12.5, weight: .semibold))
                    .foregroundStyle(.primary.opacity(0.75))
            }

            VStack(alignment: .leading, spacing: 1.5) {
                HStack(spacing: 6) {
                    Text(title)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(.primary)
                        .lineLimit(1)
                    Text("In-App")
                        .font(.system(size: 9.5, weight: .semibold))
                        .foregroundStyle(.secondary)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(
                            isLight ? Color.black.opacity(0.055) : Color.white.opacity(0.09),
                            in: Capsule()
                        )
                }
                Text(subtitle)
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }

            Spacer(minLength: 10)

            shortcutKeycapsView(keys)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 9)
        .background(recessedFill.opacity(0.55), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(cardBorder.opacity(0.65), lineWidth: 0.7))
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(title) in-app shortcut, \(keys)")
    }

    private func shortcutKeyTokens(_ display: String) -> [String] {
        let modifierSymbols: Set<Character> = ["⌃", "⌥", "⇧", "⌘"]
        var tokens: [String] = []
        var remainder = Substring(display)
        while let first = remainder.first, modifierSymbols.contains(first) {
            tokens.append(String(first))
            remainder = remainder.dropFirst()
        }
        let keyPart = remainder.trimmingCharacters(in: .whitespaces)
        if !keyPart.isEmpty {
            tokens.append(keyPart)
        }
        return tokens.isEmpty ? [display] : tokens
    }

    private func shortcutKeycapsView(_ display: String, borderOverride: Color? = nil) -> some View {
        let tokens = shortcutKeyTokens(display)
        return HStack(spacing: 4.5) {
            ForEach(Array(tokens.enumerated()), id: \.offset) { _, token in
                shortcutKeycapToken(token, borderOverride: borderOverride)
            }
        }
    }

    private func shortcutKeycapToken(_ token: String, borderOverride: Color?) -> some View {
        let fg: Color = isLight ? Color(hex: "#0F172A") : Color.white
        let gradientColors: [Color] = isLight
            ? [Color.white, Color(hex: "#F1F5F9")]
            : [Color(hex: "#2D374B"), Color(hex: "#1F2737")]
        let defaultBorder: Color = isLight
            ? Color(hex: "#94A3B8").opacity(0.65)
            : Color.white.opacity(0.30)
        let strokeColor: Color = borderOverride ?? defaultBorder
        let shadowColor: Color = isLight ? Color.black.opacity(0.08) : Color.black.opacity(0.45)
        let shape = RoundedRectangle(cornerRadius: 6.5, style: .continuous)
        let fillGradient = LinearGradient(colors: gradientColors, startPoint: .top, endPoint: .bottom)
        let horizontalPadding: CGFloat = token.count > 1 ? 9 : 7

        return Text(token)
            .font(.system(size: 12, weight: .bold, design: .rounded))
            .foregroundStyle(fg)
            .lineLimit(1)
            .padding(.horizontal, horizontalPadding)
            .frame(minWidth: 26, minHeight: 26)
            .background(shape.fill(fillGradient))
            .overlay(shape.strokeBorder(strokeColor, lineWidth: 0.9))
            .shadow(color: shadowColor, radius: 1.5, x: 0, y: 1.5)
    }

    // MARK: - 2. Notch Tab (Dimensions · Theme · Quick Actions as Separate Cards)
    private var notchDimensionsCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            // Card 1: Dimensions Blueprint + Presets + Sliders
            cardContainer {
                VStack(alignment: .leading, spacing: 14) {
                    // Header row with elevated "Show Outline on Display" pill button
                    HStack(alignment: .center, spacing: 12) {
                        cardHeader(
                            title: "Notch Dimensions",
                            subtitle: "Pick a preset or fine-tune width and height. Changes save automatically."
                        )
                        Spacer()
                        Button {
                            if store.isPreviewingNotchSize {
                                store.endNotchSizePreview()
                            } else {
                                store.isPreviewingNotchSize = true
                                store.isNotchExpanded = true
                            }
                        } label: {
                            HStack(spacing: 7) {
                                Image(systemName: store.isPreviewingNotchSize ? "checkmark" : "eye")
                                    .font(.system(size: 12, weight: .semibold))
                                    .foregroundStyle(store.isPreviewingNotchSize ? .white : NotchVaultTheme.blue)
                                Text(store.isPreviewingNotchSize ? "Done Previewing" : "Show Outline on Display")
                                    .font(.system(size: 12, weight: .semibold))
                                    .foregroundStyle(store.isPreviewingNotchSize ? .white : .primary)
                            }
                            .padding(.horizontal, 14)
                            .frame(height: 32)
                            .background(
                                Capsule()
                                    .fill(store.isPreviewingNotchSize ? NotchVaultTheme.blue : cardBackground)
                            )
                            .overlay(
                                Capsule()
                                    .strokeBorder(
                                        store.isPreviewingNotchSize ? NotchVaultTheme.blue : cardBorder,
                                        lineWidth: 0.85
                                    )
                            )
                            .shadow(
                                color: store.isPreviewingNotchSize
                                    ? NotchVaultTheme.blue.opacity(0.28)
                                    : Color.black.opacity(isLight ? 0.06 : 0.24),
                                radius: 6,
                                y: 2
                            )
                        }
                        .buttonStyle(.plain)
                    }

                    // Blueprint preview banner with MacBook lid, translucent notch outline, and W × H dimension arrows
                    miniMacBookNotchPreview

                    // 5 tall porcelain preset cards
                    HStack(spacing: 10) {
                        ForEach(Self.notchPresets) { preset in
                            notchPresetCard(preset)
                        }
                    }

                    // Ruler sliders + stepper readout boxes inside recessed panel
                    VStack(spacing: 14) {
                        NotchRulerSlider(
                            label: "Width",
                            value: store.settings.notchExpandedWidth,
                            range: 400...680,
                            isLight: isLight,
                            cardBackground: cardBackground,
                            cardBorder: cardBorder
                        ) { newVal in
                            store.isPreviewingNotchSize = true
                            store.isNotchExpanded = true
                            store.updateSettings { $0.notchExpandedWidth = newVal }
                        }

                        NotchRulerSlider(
                            label: "Height",
                            value: store.settings.notchExpandedHeight,
                            range: 240...520,
                            isLight: isLight,
                            cardBackground: cardBackground,
                            cardBorder: cardBorder
                        ) { newVal in
                            store.isPreviewingNotchSize = true
                            store.isNotchExpanded = true
                            store.updateSettings { $0.notchExpandedHeight = newVal }
                        }
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 13)
                    .background(recessedFill, in: RoundedRectangle(cornerRadius: 11, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 11, style: .continuous).strokeBorder(cardBorder.opacity(0.7), lineWidth: 0.65))
                }
            }
            .background(NotchDimensionsCardAnchorView(store: store))

            // Card 2: Independent Notch Theme
            cardContainer {
                HStack(spacing: 12) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 9, style: .continuous)
                            .fill(recessedFill)
                            .frame(width: 34, height: 34)
                            .overlay(
                                RoundedRectangle(cornerRadius: 9, style: .continuous)
                                    .strokeBorder(cardBorder, lineWidth: 0.7)
                            )
                        Image(systemName: "circle.lefthalf.filled")
                            .font(.system(size: 15, weight: .medium))
                            .foregroundStyle(.primary.opacity(0.85))
                    }
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Notch Theme")
                            .font(.system(size: 14, weight: .bold))
                        Text("Set the expanded notch theme independently from the app.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Spacer(minLength: 12)
                    notchThemeSegmentedControl
                }
            }

            // Card 3: Quick Actions on Notch Items
            cardContainer {
                VStack(alignment: .leading, spacing: 12) {
                    HStack(alignment: .center) {
                        cardHeader(
                            title: "Quick Actions on Notch Items",
                            subtitle: "Choose which buttons appear on every clip row in the notch (AI & Vault actions respect item privacy)."
                        )
                        Spacer()
                        if store.settings.notchQuickActions != NotchQuickAction.defaults {
                            subtleButton("Reset", icon: "arrow.counterclockwise") {
                                store.updateSettings { $0.notchQuickActions = NotchQuickAction.defaults }
                            }
                            .accessibilityLabel("Reset notch quick actions")
                            .accessibilityHint("Restores the default quick action buttons on notch items")
                        }
                    }

                    // Live miniature preview row showing selected actions in exact order
                    HStack(spacing: 10) {
                        Image(systemName: "doc.plaintext")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(.secondary)
                            .frame(width: 28, height: 28)
                            .background(cardBackground, in: RoundedRectangle(cornerRadius: 7, style: .continuous))
                        VStack(alignment: .leading, spacing: 1) {
                            Text("Preview Clip Title")
                                .font(.system(size: 11.5, weight: .medium))
                                .foregroundStyle(.primary)
                            Text("Live notch row preview")
                                .font(.system(size: 9.5))
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        if store.settings.notchQuickActions.isEmpty {
                            Text("No buttons")
                                .font(.caption2)
                                .foregroundStyle(.tertiary)
                        } else {
                            HStack(spacing: 3) {
                                ForEach(store.settings.notchQuickActions) { action in
                                    Image(systemName: action.systemImage)
                                        .font(.system(size: 11, weight: .medium))
                                        .foregroundStyle(actionTint(for: action))
                                        .frame(width: 24, height: 24)
                                }
                            }
                        }
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 7)
                    .background(recessedFill, in: RoundedRectangle(cornerRadius: 9, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 9, style: .continuous).strokeBorder(cardBorder, lineWidth: 0.65))

                    // Toggle Grid for all available actions
                    LazyVGrid(
                        columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)],
                        spacing: 8
                    ) {
                        ForEach(NotchQuickAction.allCases) { action in
                            let index = store.settings.notchQuickActions.firstIndex(of: action)
                            let isEnabled = index != nil
                            Button {
                                store.updateSettings { settings in
                                    if let idx = settings.notchQuickActions.firstIndex(of: action) {
                                        settings.notchQuickActions.remove(at: idx)
                                    } else {
                                        settings.notchQuickActions.append(action)
                                    }
                                }
                            } label: {
                                HStack(spacing: 9) {
                                    Image(systemName: action.systemImage)
                                        .font(.system(size: 12.5, weight: .semibold))
                                        .foregroundStyle(isEnabled ? actionTint(for: action) : .secondary)
                                        .frame(width: 20)
                                    VStack(alignment: .leading, spacing: 1) {
                                        Text(action.rawValue)
                                            .font(.system(size: 12, weight: .semibold))
                                            .foregroundStyle(.primary)
                                            .lineLimit(1)
                                        Text(action.subtitle)
                                            .font(.system(size: 10))
                                            .foregroundStyle(.secondary)
                                            .lineLimit(1)
                                    }
                                    Spacer(minLength: 2)
                                    if let index {
                                        Text("\(index + 1)")
                                            .font(.system(size: 9.5, weight: .bold, design: .rounded))
                                            .foregroundStyle(.white)
                                            .frame(width: 17, height: 17)
                                            .background(Circle().fill(NotchVaultTheme.blue))
                                    } else {
                                        Image(systemName: "plus.circle")
                                            .font(.system(size: 13))
                                            .foregroundStyle(Color.secondary.opacity(0.5))
                                    }
                                }
                                .padding(.horizontal, 10)
                                .padding(.vertical, 8)
                                .background(
                                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                                        .fill(isEnabled ? NotchVaultTheme.blue.opacity(isLight ? 0.08 : 0.16) : recessedFill)
                                )
                                .overlay(
                                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                                        .strokeBorder(isEnabled ? NotchVaultTheme.blue.opacity(0.45) : cardBorder.opacity(0.75), lineWidth: 0.75)
                                )
                            }
                            .buttonStyle(.plain)
                        }
                    }

                    if store.settings.notchQuickActions.count > 4 {
                        Text("Tip: 2–4 quick actions keep titles spacious on narrower notch presets.")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                }
            }
        }
    }

    // MARK: - 3. Behavior Tab (Full-Width Behavior Cards)
    private var behaviorCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            // Single-Column Full-Width Behavior Rows
            VStack(spacing: 12) {
                behaviorVisualCard(
                    title: "Show MacBook Notch Shelf",
                    subtitle: "Keep the collapsed shelf flush with your MacBook camera notch.",
                    icon: "macbook.gen2",
                    iconColor: NotchVaultTheme.blue,
                    tint: NotchVaultTheme.blue,
                    visualHeight: 102,
                    isOn: Binding(
                        get: { store.settings.showNotchPill },
                        set: { val in store.updateSettings { $0.showNotchPill = val } }
                    )
                ) {
                    notchShelfVisual(isOn: store.settings.showNotchPill)
                }

                behaviorVisualCard(
                    title: "Expand Notch on Hover",
                    subtitle: "Automatically open the shelf when your pointer rests on the notch.",
                    icon: "cursorarrow.motionlines",
                    iconColor: NotchVaultTheme.cyan,
                    tint: NotchVaultTheme.blue,
                    visualHeight: 102,
                    isOn: Binding(
                        get: { store.settings.expandNotchOnHover },
                        set: { val in store.updateSettings { $0.expandNotchOnHover = val } }
                    )
                ) {
                    hoverExpandVisual(isOn: store.settings.expandNotchOnHover)
                }

                behaviorVisualCard(
                    title: "Apple Intelligence Tagging",
                    subtitle: AppleIntelligenceService.shared.status.label,
                    icon: "sparkles",
                    iconColor: NotchVaultTheme.violet,
                    tint: NotchVaultTheme.indigo,
                    visualHeight: 102,
                    isOn: Binding(
                        get: { store.settings.enableAppleIntelligence },
                        set: { val in store.updateSettings { $0.enableAppleIntelligence = val } }
                    )
                ) {
                    intelligenceVisual(isOn: store.settings.enableAppleIntelligence)
                }

                // Text Polish Card (Language + Trigger Mode)
                cardContainer {
                    VStack(alignment: .leading, spacing: 12) {
                        HStack(spacing: 11) {
                            ZStack {
                                RoundedRectangle(cornerRadius: 9, style: .continuous)
                                    .fill(NotchVaultTheme.violet.opacity(isLight ? 0.12 : 0.22))
                                    .frame(width: 34, height: 34)
                                Image(systemName: "character.bubble.fill")
                                    .font(.system(size: 15, weight: .semibold))
                                    .foregroundStyle(NotchVaultTheme.violet)
                            }
                            VStack(alignment: .leading, spacing: 2) {
                                HStack(spacing: 6) {
                                    Text("Text Polish")
                                        .font(.system(size: 14, weight: .bold))
                                    Text(store.settings.textPolishLanguage.shortCode)
                                        .font(.system(size: 10, weight: .semibold, design: .rounded))
                                        .foregroundStyle(NotchVaultTheme.violet)
                                        .padding(.horizontal, 6.5)
                                        .padding(.vertical, 2)
                                        .background(NotchVaultTheme.violet.opacity(isLight ? 0.10 : 0.18), in: Capsule())
                                    Text(store.settings.polishTextShortcutDisplay)
                                        .font(.system(size: 10, weight: .semibold, design: .rounded))
                                        .foregroundStyle(.secondary)
                                        .padding(.horizontal, 6.5)
                                        .padding(.vertical, 2)
                                        .background(recessedFill, in: Capsule())
                                }
                                Text("Rewrites plain text from all apps politely and naturally with proper capitalisation via on-device Apple Intelligence.")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer(minLength: 8)
                        }

                        let suggestedLang = TextPolishLanguage.systemSuggested()
                        let isSystemSelected = store.settings.textPolishLanguage == .system
                        let activeLang = store.settings.textPolishLanguage.resolved()
                        HStack(alignment: .center, spacing: 12) {
                            VStack(alignment: .leading, spacing: 2.5) {
                                HStack(spacing: 6) {
                                    Text("Communication Language")
                                        .font(.system(size: 12, weight: .semibold))
                                        .foregroundStyle(.primary)
                                    if isSystemSelected {
                                        Text("SYSTEM")
                                            .font(.system(size: 8.5, weight: .bold, design: .rounded))
                                            .foregroundStyle(NotchVaultTheme.violet)
                                            .padding(.horizontal, 5.5)
                                            .padding(.vertical, 1.5)
                                            .background(NotchVaultTheme.violet.opacity(isLight ? 0.11 : 0.20), in: Capsule())
                                    }
                                }
                                Text(
                                    isSystemSelected
                                        ? "Suggested from macOS · \(suggestedLang.rawValue) (\(suggestedLang.shortCode)) · On-device"
                                        : "On-device Apple Intelligence · System suggestion: \(suggestedLang.rawValue)"
                                )
                                .font(.system(size: 10.5))
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                            }

                            Spacer(minLength: 10)

                            PolishLanguageDropdown(
                                selection: Binding(
                                    get: { store.settings.textPolishLanguage },
                                    set: { lang in store.updateSettings { $0.textPolishLanguage = lang } }
                                ),
                                suggestedLanguage: suggestedLang,
                                activeLanguage: activeLang,
                                isLight: isLight,
                                cardBorder: cardBorder
                            )
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 9.5)
                        .background(recessedFill, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .strokeBorder(cardBorder.opacity(0.75), lineWidth: 0.75)
                        )

                        HStack(spacing: 8) {
                            ForEach(TextPolishMode.allCases) { mode in
                                let selected = store.settings.textPolishMode == mode
                                Button {
                                    store.updateSettings { $0.textPolishMode = mode }
                                } label: {
                                    VStack(alignment: .leading, spacing: 2.5) {
                                        HStack(spacing: 5) {
                                            Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                                                .font(.system(size: 11.5, weight: .semibold))
                                                .foregroundStyle(selected ? NotchVaultTheme.violet : .secondary)
                                            Text(mode.rawValue)
                                                .font(.system(size: 12, weight: .semibold))
                                                .foregroundStyle(.primary)
                                        }
                                        Text(mode.subtitle)
                                            .font(.system(size: 10.5))
                                            .foregroundStyle(.secondary)
                                            .fixedSize(horizontal: false, vertical: true)
                                    }
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .padding(.horizontal, 11)
                                    .padding(.vertical, 9)
                                    .background(
                                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                                            .fill(selected ? NotchVaultTheme.violet.opacity(isLight ? 0.08 : 0.16) : recessedFill)
                                    )
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                                            .strokeBorder(selected ? NotchVaultTheme.violet.opacity(0.55) : cardBorder.opacity(0.75), lineWidth: 0.85)
                                    )
                                }
                                .buttonStyle(.plain)
                            }
                        }

                        Text("All apps enabled (including Slack & WhatsApp). Skips code, URLs, short text (< 3 words / 10 chars), excluded apps, and Vault secrets. In Suggest on Copy mode, your clipboard stays untouched until you click Use & Copy.")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                }
            }

            // Type-Based Sound Effects Card
            soundEffectsCard
        }
    }

    // MARK: - 2.5 Animations Tab (All Animation Controls & Styles in One Place)
    private var animationsCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            // Card 1: Reduce Animation Toggle
            cardContainer {
                HStack(spacing: 12) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 9, style: .continuous)
                            .fill(NotchVaultTheme.violet.opacity(isLight ? 0.13 : 0.22))
                            .frame(width: 36, height: 36)
                        Image(systemName: "figure.walk.motion")
                            .font(.system(size: 15.5, weight: .semibold))
                            .foregroundStyle(NotchVaultTheme.violet)
                    }
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Reduce Animation")
                            .font(.system(size: 14, weight: .bold))
                        Text("Override enabled animations with quick, calm fades.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer(minLength: 10)
                    NotchVaultToggle(
                        isOn: Binding(
                            get: { store.settings.reduceMotionOverride },
                            set: { val in store.updateSettings { $0.reduceMotionOverride = val } }
                        ),
                        tint: NotchVaultTheme.violet,
                        isLight: isLight
                    )
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }

            // Card 2: Copy Capture Animation Style Picker
            cardContainer {
                VStack(alignment: .leading, spacing: 12) {
                    HStack(alignment: .center, spacing: 12) {
                        cardHeader(
                            title: "Copy Capture Animation",
                            subtitle: "Choose how the notch reacts when you copy anything. Click any style to preview it live."
                        )
                        Spacer()
                        Button {
                            store.previewNotchCaptureAnimation()
                        } label: {
                            HStack(spacing: 6) {
                                Image(systemName: "play.fill")
                                    .font(.system(size: 10.5, weight: .bold))
                                    .foregroundStyle(NotchVaultTheme.blue)
                                Text("Test on Notch")
                                    .font(.system(size: 11.5, weight: .semibold))
                                    .foregroundStyle(.primary)
                            }
                            .padding(.horizontal, 13)
                            .frame(height: 30)
                            .background(Capsule().fill(cardBackground))
                            .overlay(Capsule().strokeBorder(cardBorder, lineWidth: 0.75))
                            .shadow(color: Color.black.opacity(isLight ? 0.04 : 0.22), radius: 3, y: 1)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Test copy capture animation")
                        .accessibilityHint("Previews the selected capture animation on the notch")
                    }

                    LazyVGrid(
                        columns: [
                            GridItem(.flexible(), spacing: 10),
                            GridItem(.flexible(), spacing: 10),
                            GridItem(.flexible(), spacing: 10),
                            GridItem(.flexible(), spacing: 10),
                            GridItem(.flexible(), spacing: 10)
                        ],
                        spacing: 10
                    ) {
                        ForEach(NotchCopyAnimationStyle.allCases) { style in
                            copyAnimationStyleCard(style)
                        }
                    }
                }
            }

            // Card 3: Notch Opening Animation Style Picker
            cardContainer {
                VStack(alignment: .leading, spacing: 12) {
                    HStack(alignment: .center, spacing: 12) {
                        cardHeader(
                            title: "Notch Opening Animation",
                            subtitle: "Pick how the shelf expands and closes from the notch. Click any style to feel it live."
                        )
                        Spacer()
                        Button {
                            store.previewNotchOpenAnimation()
                        } label: {
                            HStack(spacing: 6) {
                                Image(systemName: "arrow.up.and.down")
                                    .font(.system(size: 10.5, weight: .bold))
                                    .foregroundStyle(NotchVaultTheme.indigo)
                                Text("Test Open")
                                    .font(.system(size: 11.5, weight: .semibold))
                                    .foregroundStyle(.primary)
                            }
                            .padding(.horizontal, 13)
                            .frame(height: 30)
                            .background(Capsule().fill(cardBackground))
                            .overlay(Capsule().strokeBorder(cardBorder, lineWidth: 0.75))
                            .shadow(color: Color.black.opacity(isLight ? 0.04 : 0.22), radius: 3, y: 1)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Test notch opening animation")
                        .accessibilityHint("Previews the selected opening animation on the notch")
                    }

                    LazyVGrid(
                        columns: [
                            GridItem(.flexible(), spacing: 10),
                            GridItem(.flexible(), spacing: 10),
                            GridItem(.flexible(), spacing: 10)
                        ],
                        spacing: 10
                    ) {
                        ForEach(NotchOpenAnimationStyle.allCases) { style in
                            openAnimationStyleCard(style)
                        }
                    }
                }
            }

            // Card 4: Deletion Animation Style Picker
            deleteAnimationCard
        }
    }

    private var deleteAnimationCard: some View {
        cardContainer {
            VStack(alignment: .leading, spacing: 12) {
                HStack(alignment: .center, spacing: 12) {
                    cardHeader(
                        title: "Deletion Animation",
                        subtitle: "Choose how items disappear when deleted. Click any style to preview it."
                    )
                    Spacer()
                    Button {
                        triggerDeletePreview()
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: "play.fill")
                                .font(.system(size: 10.5, weight: .bold))
                                .foregroundStyle(NotchVaultTheme.coral)
                            Text("Test Delete")
                                .font(.system(size: 11.5, weight: .semibold))
                                .foregroundStyle(.primary)
                        }
                        .padding(.horizontal, 13)
                        .frame(height: 30)
                        .background(Capsule().fill(cardBackground))
                        .overlay(Capsule().strokeBorder(cardBorder, lineWidth: 0.75))
                        .shadow(color: Color.black.opacity(isLight ? 0.04 : 0.22), radius: 3, y: 1)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Test deletion animation")
                    .accessibilityHint("Previews the selected deletion animation on the sample clip below")
                }

                HStack(spacing: 10) {
                    ForEach(DeleteAnimationStyle.allCases) { style in
                        deleteAnimationStyleCard(style)
                    }
                }

                // Live miniature sample row to preview the selected delete animation
                HStack(spacing: 10) {
                    Image(systemName: "doc.on.clipboard")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(NotchVaultTheme.coral)
                        .frame(width: 28, height: 28)
                        .background(NotchVaultTheme.coral.opacity(isLight ? 0.12 : 0.20), in: RoundedRectangle(cornerRadius: 7, style: .continuous))
                    VStack(alignment: .leading, spacing: 1) {
                        Text("Sample Clip Preview")
                            .font(.system(size: 11.5, weight: .semibold))
                            .foregroundStyle(.primary)
                        Text(store.settings.deleteAnimationStyle == .none
                             ? "Instant removal · 0 ms delay"
                             : (store.settings.deleteAnimationStyle == .fadeOut ? "Calm opacity fade · 160 ms" : "Particle dust sweep · 760 ms"))
                            .font(.system(size: 10))
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Image(systemName: "trash")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(NotchVaultTheme.coral.opacity(0.85))
                }
                .padding(.horizontal, 11)
                .padding(.vertical, 8)
                .background(recessedFill, in: RoundedRectangle(cornerRadius: 9, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 9, style: .continuous).strokeBorder(cardBorder.opacity(0.75), lineWidth: 0.65))
                .opacity(isPreviewingDelete && store.settings.deleteAnimationStyle == .none ? 0 : 1)
                .vanishOnDelete(
                    isDeleting: isPreviewingDelete,
                    style: store.settings.deleteAnimationStyle,
                    reduceMotion: store.settings.reduceMotionOverride,
                    accentColor: NotchVaultTheme.coral,
                    seed: 4242
                )
            }
        }
    }

    private var soundEffectsCard: some View {
        let enabled = store.settings.enableCopySounds
        return cardContainer {
            VStack(alignment: .leading, spacing: 14) {
                HStack(alignment: .center, spacing: 12) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 9, style: .continuous)
                            .fill(
                                LinearGradient(
                                    colors: [NotchVaultTheme.cyan.opacity(enabled ? 0.92 : 0.45), NotchVaultTheme.blue.opacity(enabled ? 1.0 : 0.55)],
                                    startPoint: .top,
                                    endPoint: .bottom
                                )
                            )
                            .frame(width: 34, height: 34)
                        Image(systemName: enabled ? "speaker.wave.2.fill" : "speaker.slash.fill")
                            .font(.system(size: 14.5, weight: .semibold))
                            .foregroundStyle(.white)
                    }
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Type-Based Sounds")
                            .font(.system(size: 14.5, weight: .bold))
                        Text("Play subtle macOS audio cues tailored to each copied type and delete. Click any tile to audition.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Spacer(minLength: 10)
                    NotchVaultToggle(
                        isOn: Binding(
                            get: { store.settings.enableCopySounds },
                            set: { val in store.updateSettings { $0.enableCopySounds = val } }
                        ),
                        tint: NotchVaultTheme.blue,
                        isLight: isLight
                    )
                }

                // Volume Slider Row
                HStack(spacing: 12) {
                    Image(systemName: "speaker.fill")
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                    Slider(
                        value: Binding(
                            get: { store.settings.soundVolume },
                            set: { val in store.updateSettings { $0.soundVolume = val } }
                        ),
                        in: 0.05...1.0
                    )
                    .disabled(!enabled)
                    Image(systemName: "speaker.wave.3.fill")
                        .font(.system(size: 11.5))
                        .foregroundStyle(.secondary)
                    Text("\(Int((store.settings.soundVolume * 100).rounded()))%")
                        .font(.system(size: 11.5, weight: .semibold).monospacedDigit())
                        .foregroundStyle(enabled ? .primary : .tertiary)
                        .frame(width: 38, alignment: .trailing)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 9)
                .background(recessedFill, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(cardBorder.opacity(0.65), lineWidth: 0.6))
                .opacity(enabled ? 1.0 : 0.55)

                // Interactive 5×2 Sound Audition Grid
                LazyVGrid(
                    columns: [
                        GridItem(.flexible(), spacing: 8),
                        GridItem(.flexible(), spacing: 8),
                        GridItem(.flexible(), spacing: 8),
                        GridItem(.flexible(), spacing: 8),
                        GridItem(.flexible(), spacing: 8)
                    ],
                    spacing: 8
                ) {
                    ForEach(NotchSoundCategory.allCases) { category in
                        let tint = Color(hex: category.colorHex)
                        Button {
                            SoundEffectsManager.shared.preview(category, volume: store.settings.soundVolume)
                        } label: {
                            HStack(spacing: 8) {
                                ZStack {
                                    RoundedRectangle(cornerRadius: 6.5, style: .continuous)
                                        .fill(tint.opacity(isLight ? 0.13 : 0.22))
                                        .frame(width: 24, height: 24)
                                    Image(systemName: category.systemImage)
                                        .font(.system(size: 11, weight: .semibold))
                                        .foregroundStyle(tint)
                                }
                                VStack(alignment: .leading, spacing: 0.5) {
                                    Text(category.rawValue)
                                        .font(.system(size: 11, weight: .semibold))
                                        .foregroundStyle(.primary)
                                        .lineLimit(1)
                                    Text(category.soundName)
                                        .font(.system(size: 9.5, design: .monospaced))
                                        .foregroundStyle(.secondary)
                                        .lineLimit(1)
                                }
                                Spacer(minLength: 2)
                                Image(systemName: "play.fill")
                                    .font(.system(size: 8.5))
                                    .foregroundStyle(.tertiary)
                            }
                            .padding(.horizontal, 8)
                            .padding(.vertical, 7)
                            .background(recessedFill, in: RoundedRectangle(cornerRadius: 9, style: .continuous))
                            .overlay(RoundedRectangle(cornerRadius: 9, style: .continuous).strokeBorder(cardBorder.opacity(0.65), lineWidth: 0.6))
                            .contentShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                        }
                        .buttonStyle(.plain)
                        .help("Play \(category.soundName) sound for \(category.rawValue)")
                        .accessibilityLabel("Preview \(category.rawValue) sound")
                        .accessibilityHint("Plays the \(category.soundName) audio cue")
                    }
                }
                .opacity(enabled ? 1.0 : 0.6)
            }
        }
    }

    private func behaviorVisualCard<Visual: View>(
        title: String,
        subtitle: String,
        icon: String,
        iconColor: Color,
        tint: Color,
        visualHeight: CGFloat = 90,
        isOn: Binding<Bool>,
        @ViewBuilder visual: () -> Visual
    ) -> some View {
        HStack(alignment: .center, spacing: 16) {
            // Left live-reactive illustration stage (single-row full-width layout)
            ZStack {
                RoundedRectangle(cornerRadius: 11, style: .continuous)
                    .fill(isLight ? Color(hex: "#F1F5FB") : Color.white.opacity(0.04))
                RoundedRectangle(cornerRadius: 11, style: .continuous)
                    .strokeBorder(cardBorder.opacity(0.65), lineWidth: 0.6)
                visual()
            }
            .frame(width: 296, height: visualHeight)
            .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))

            ZStack {
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [iconColor.opacity(isOn.wrappedValue ? 0.92 : 0.45), iconColor.opacity(isOn.wrappedValue ? 1.0 : 0.55)],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    .frame(width: 34, height: 34)
                Image(systemName: icon)
                    .font(.system(size: 14.5, weight: .semibold))
                    .foregroundStyle(.white)
            }

            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(.primary)
                Text(subtitle)
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Spacer(minLength: 10)

            NotchVaultToggle(isOn: isOn, tint: tint, isLight: isLight)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(cardBackground, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(isOn.wrappedValue ? tint.opacity(isLight ? 0.28 : 0.34) : cardBorder, lineWidth: 0.85)
        )
        .shadow(color: .black.opacity(isLight ? 0.035 : 0.22), radius: 5, y: 1.5)
        .animation(.easeOut(duration: 0.2), value: isOn.wrappedValue)
    }

    // Mini illustration 1: MacBook top bezel + active notch ears
    private func notchShelfVisual(isOn: Bool) -> some View {
        ZStack(alignment: .top) {
            UnevenRoundedRectangle(topLeadingRadius: 12, bottomLeadingRadius: 0, bottomTrailingRadius: 0, topTrailingRadius: 12)
                .fill(Color.black.opacity(isLight ? 0.90 : 0.95))
                .frame(width: 286, height: 92)
                .overlay(alignment: .bottom) {
                    UnevenRoundedRectangle(topLeadingRadius: 7, bottomLeadingRadius: 0, bottomTrailingRadius: 0, topTrailingRadius: 7)
                        .fill(
                            isOn
                                ? AnyShapeStyle(LinearGradient(colors: [NotchVaultTheme.blue, NotchVaultTheme.indigo], startPoint: .topLeading, endPoint: .bottomTrailing))
                                : AnyShapeStyle(isLight ? Color(hex: "#CBD5E1") : Color(hex: "#1E293B"))
                        )
                        .frame(width: 270, height: 84)
                        .overlay(alignment: .bottom) {
                            HStack(spacing: 8) {
                                RoundedRectangle(cornerRadius: 4).fill(Color.white.opacity(isOn ? 0.16 : 0.08)).frame(width: 70, height: 22)
                                RoundedRectangle(cornerRadius: 4).fill(Color.white.opacity(isOn ? 0.16 : 0.08)).frame(width: 70, height: 22)
                                RoundedRectangle(cornerRadius: 4).fill(Color.white.opacity(isOn ? 0.16 : 0.08)).frame(width: 70, height: 22)
                            }
                            .padding(.bottom, 12)
                        }
                }

            // Hardware notch + optional shelf ears
            UnevenRoundedRectangle(topLeadingRadius: 0, bottomLeadingRadius: 9, bottomTrailingRadius: 9, topTrailingRadius: 0)
                .fill(Color.black)
                .frame(width: isOn ? 156 : 74, height: 24)
                .overlay {
                    if isOn {
                        HStack {
                            NotchVaultPrismBadge(size: 14)
                            Spacer()
                            Text("12")
                                .font(.system(size: 9.5, weight: .bold, design: .rounded))
                                .foregroundStyle(.white)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 1.5)
                                .background(Capsule().fill(Color.white.opacity(0.18)))
                        }
                        .padding(.horizontal, 10)
                        .transition(.opacity)
                    }
                }
                .offset(y: 8)
        }
        .frame(maxHeight: .infinity, alignment: .bottom)
    }

    // Mini illustration 2: Cursor hovering notch -> complete unclipped expanded shelf
    private func hoverExpandVisual(isOn: Bool) -> some View {
        ZStack(alignment: .top) {
            UnevenRoundedRectangle(topLeadingRadius: 0, bottomLeadingRadius: 12, bottomTrailingRadius: 12, topTrailingRadius: 0)
                .fill(cardBackground)
                .frame(width: 246, height: isOn ? 98 : 26)
                .overlay(
                    UnevenRoundedRectangle(topLeadingRadius: 0, bottomLeadingRadius: 12, bottomTrailingRadius: 12, topTrailingRadius: 0)
                        .strokeBorder(isOn ? NotchVaultTheme.blue.opacity(0.42) : cardBorder, lineWidth: 0.9)
                )
                .shadow(color: .black.opacity(isOn ? (isLight ? 0.08 : 0.35) : 0), radius: 8, y: 3)
                .overlay(alignment: .top) {
                    VStack(spacing: 6) {
                        Capsule().fill(Color.black).frame(width: 68, height: 11).offset(y: -2)
                        if isOn {
                            HStack(spacing: 6) {
                                Capsule().fill(NotchVaultTheme.blue.opacity(0.15)).frame(width: 44, height: 11)
                                Capsule().fill(Color.primary.opacity(0.06)).frame(width: 38, height: 11)
                                Capsule().fill(Color.primary.opacity(0.06)).frame(width: 34, height: 11)
                                Spacer()
                            }
                            .padding(.horizontal, 12)

                            HStack(spacing: 8) {
                                RoundedRectangle(cornerRadius: 4).fill(NotchVaultTheme.blue.opacity(0.80)).frame(width: 18, height: 18)
                                VStack(alignment: .leading, spacing: 2.5) {
                                    RoundedRectangle(cornerRadius: 1.5).fill(Color.primary.opacity(0.24)).frame(width: 96, height: 4)
                                    RoundedRectangle(cornerRadius: 1.5).fill(Color.primary.opacity(0.10)).frame(width: 64, height: 3)
                                }
                                Spacer()
                            }
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .background(RoundedRectangle(cornerRadius: 6).fill(recessedFill))
                            .padding(.horizontal, 10)

                            HStack(spacing: 8) {
                                RoundedRectangle(cornerRadius: 4).fill(NotchVaultTheme.mint.opacity(0.80)).frame(width: 18, height: 18)
                                VStack(alignment: .leading, spacing: 2.5) {
                                    RoundedRectangle(cornerRadius: 1.5).fill(Color.primary.opacity(0.22)).frame(width: 78, height: 4)
                                    RoundedRectangle(cornerRadius: 1.5).fill(Color.primary.opacity(0.10)).frame(width: 52, height: 3)
                                }
                                Spacer()
                            }
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .background(RoundedRectangle(cornerRadius: 6).fill(recessedFill))
                            .padding(.horizontal, 10)
                        }
                    }
                    .clipped()
                }

            Image(systemName: "cursorarrow.click.2")
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(isOn ? NotchVaultTheme.blue : .secondary.opacity(0.6))
                .shadow(color: cardBackground, radius: 2)
                .offset(x: 68, y: isOn ? 18 : 14)
        }
        .frame(maxHeight: .infinity, alignment: .top)
        .padding(.top, 8)
    }

    // Mini illustration 3: Smart auto-tagging chips lighting up
    private func intelligenceVisual(isOn: Bool) -> some View {
        HStack(spacing: 14) {
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 6) {
                    Image(systemName: "chevron.left.forwardslash.chevron.right")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(isOn ? NotchVaultTheme.violet : .secondary.opacity(0.5))
                    Text("Clip Input")
                        .font(.system(size: 9.5, weight: .semibold))
                        .foregroundStyle(.secondary)
                }
                RoundedRectangle(cornerRadius: 2).fill(Color.primary.opacity(0.22)).frame(width: 72, height: 4.5)
                RoundedRectangle(cornerRadius: 2).fill(Color.primary.opacity(0.12)).frame(width: 54, height: 4.5)
                RoundedRectangle(cornerRadius: 2).fill(Color.primary.opacity(0.12)).frame(width: 64, height: 4.5)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .background(cardBackground, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(cardBorder, lineWidth: 0.7))
            .shadow(color: .black.opacity(isLight ? 0.04 : 0.18), radius: 3, y: 1)

            ZStack {
                Circle()
                    .fill(isOn ? NotchVaultTheme.violet.opacity(isLight ? 0.12 : 0.22) : Color.primary.opacity(0.05))
                    .frame(width: 32, height: 32)
                Image(systemName: isOn ? "sparkles" : "arrow.right")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(isOn ? AnyShapeStyle(NotchVaultTheme.aiGradient) : AnyShapeStyle(Color.secondary.opacity(0.45)))
            }

            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 5) {
                    miniTagChip("Swift", color: NotchVaultTheme.violet, active: isOn)
                    miniTagChip("URL", color: NotchVaultTheme.blue, active: isOn)
                }
                HStack(spacing: 5) {
                    miniTagChip("SQL", color: NotchVaultTheme.mint, active: isOn)
                    miniTagChip("JSON", color: NotchVaultTheme.amber, active: isOn)
                }
            }
        }
    }

    private func miniTagChip(_ text: String, color: Color, active: Bool) -> some View {
        Text(text)
            .font(.system(size: 9, weight: .semibold))
            .foregroundStyle(active ? color : .secondary.opacity(0.55))
            .padding(.horizontal, 6.5)
            .padding(.vertical, 2)
            .background(
                Capsule()
                    .fill(active ? color.opacity(isLight ? 0.13 : 0.22) : Color.primary.opacity(0.05))
            )
            .overlay(
                Capsule()
                    .strokeBorder(active ? color.opacity(0.28) : Color.clear, lineWidth: 0.5)
            )
    }

    // MARK: - 4. Privacy Tab (Individual Floating Cards Directly on Canvas)
    private var privacyCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            // Single-Column Full-Width Privacy Rows
            VStack(spacing: 12) {
                behaviorVisualCard(
                    title: "Encrypted Vault",
                    subtitle: "Mask & encrypt detected secrets with AES-256-GCM.",
                    icon: "key.fill",
                    iconColor: NotchVaultTheme.mint,
                    tint: NotchVaultTheme.mint,
                    isOn: Binding(
                        get: { store.settings.storeSecretsInVault },
                        set: { val in store.updateSettings { $0.storeSecretsInVault = val } }
                    )
                ) {
                    vaultAutoSaveVisual(isOn: store.settings.storeSecretsInVault)
                }

                behaviorVisualCard(
                    title: "Block Unsaved Secrets",
                    subtitle: "Ignore credentials if automatic Vault storage is off.",
                    icon: "lock.shield.fill",
                    iconColor: NotchVaultTheme.indigo,
                    tint: NotchVaultTheme.indigo,
                    isOn: Binding(
                        get: { store.settings.excludeSensitiveContent },
                        set: { val in store.updateSettings { $0.excludeSensitiveContent = val } }
                    )
                ) {
                    blockSecretsVisual(isOn: store.settings.excludeSensitiveContent)
                }

                behaviorVisualCard(
                    title: "Hide in Screen Shares",
                    subtitle: "Exclude windows from Meet, Zoom, Slack & screenshots.",
                    icon: "eye.slash.fill",
                    iconColor: NotchVaultTheme.blue,
                    tint: NotchVaultTheme.blue,
                    isOn: Binding(
                        get: { store.settings.hideFromScreenSharing },
                        set: { val in store.updateSettings { $0.hideFromScreenSharing = val } }
                    )
                ) {
                    screenShareHideVisual(isOn: store.settings.hideFromScreenSharing)
                }
            }

            // Single-Column History Limit & Retention Dropdown Rows
            VStack(spacing: 12) {
                let historyOptions: [(label: String, value: Int)] = [
                    ("100 items", 100),
                    ("250 items", 250),
                    ("500 items", 500),
                    ("1,000 items", 1000),
                    ("2,000 items", 2000),
                    ("5,000 items", 5000),
                    ("No Limit", 0)
                ]
                let historyLabel = historyOptions.first(where: { $0.value == store.settings.historyLimit })?.label
                    ?? (store.settings.historyLimit <= 0 ? "No Limit" : "\(store.settings.historyLimit) items")
                let historyProgress = store.settings.historyLimit <= 0
                    ? 1.0
                    : min(1.0, max(0.06, Double(store.settings.historyLimit) / 5000.0))

                retentionDropdownCard(
                    title: "History Limit",
                    subtitle: store.settings.historyLimit <= 0
                        ? "Keep all unpinned clips with no cap."
                        : "Maximum unpinned clips kept locally.",
                    icon: "tray.full.fill",
                    iconColor: NotchVaultTheme.blue,
                    selectedLabel: historyLabel,
                    selectedValue: store.settings.historyLimit,
                    options: historyOptions,
                    progress: historyProgress
                ) { newLimit in
                    store.updateSettings { $0.historyLimit = newLimit }
                }

                let retentionOptions: [(label: String, value: Int)] = [
                    ("7 days", 7),
                    ("14 days", 14),
                    ("30 days", 30),
                    ("90 days", 90),
                    ("180 days", 180),
                    ("1 year", 365),
                    ("No Limit", 0)
                ]
                let retentionLabel = retentionOptions.first(where: { $0.value == store.settings.retentionDays })?.label
                    ?? (store.settings.retentionDays <= 0 ? "No Limit" : "\(store.settings.retentionDays) days")
                let retentionProgress = store.settings.retentionDays <= 0
                    ? 1.0
                    : min(1.0, max(0.06, Double(store.settings.retentionDays) / 365.0))

                retentionDropdownCard(
                    title: "Retention Window",
                    subtitle: store.settings.retentionDays <= 0
                        ? "Clips are kept forever until deleted."
                        : "Older unpinned clips are pruned automatically.",
                    icon: "calendar",
                    iconColor: NotchVaultTheme.cyan,
                    selectedLabel: retentionLabel,
                    selectedValue: store.settings.retentionDays,
                    options: retentionOptions,
                    progress: retentionProgress
                ) { newDays in
                    store.updateSettings { $0.retentionDays = newDays }
                }
            }

            // Card 3: Excluded Apps — Native Finder /Applications Picker with Real App Icons
            cardContainer {
                VStack(alignment: .leading, spacing: 12) {
                    HStack(spacing: 10) {
                        ZStack {
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .fill(Color(hex: "#64748B"))
                                .frame(width: 30, height: 30)
                            Image(systemName: "app.badge.checkmark")
                                .font(.system(size: 13.5, weight: .semibold))
                                .foregroundStyle(.white)
                        }
                        VStack(alignment: .leading, spacing: 1.5) {
                            HStack(spacing: 6) {
                                Text("Excluded Apps")
                                    .font(.system(size: 14, weight: .bold))
                                Text("\(store.settings.excludedBundleIDs.count)")
                                    .font(.system(size: 10, weight: .semibold, design: .rounded))
                                    .foregroundStyle(.secondary)
                                    .padding(.horizontal, 6.5)
                                    .padding(.vertical, 1)
                                    .background(Capsule().fill(Color.primary.opacity(0.07)))
                            }
                            Text("Copies made inside these apps are never recorded by NotchVault.")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        Button {
                            chooseExcludedAppsFromFinder()
                        } label: {
                            HStack(spacing: 5.5) {
                                Image(systemName: "plus.app")
                                    .font(.system(size: 11.5, weight: .semibold))
                                    .foregroundStyle(NotchVaultTheme.blue)
                                Text("Choose App…")
                                    .font(.system(size: 11.5, weight: .semibold))
                                    .foregroundStyle(.primary)
                            }
                            .padding(.horizontal, 12)
                            .frame(height: 30)
                            .background(Capsule().fill(recessedFill))
                            .overlay(Capsule().strokeBorder(cardBorder, lineWidth: 0.75))
                        }
                        .buttonStyle(.plain)
                        .help("Pick one or more apps from Applications")
                    }

                    if store.settings.excludedBundleIDs.isEmpty {
                        HStack(spacing: 8) {
                            Image(systemName: "folder")
                                .font(.system(size: 12))
                                .foregroundStyle(.tertiary)
                            Text("No apps excluded yet. Click Choose App… to select apps directly from Finder.")
                                .font(.system(size: 11.5))
                                .foregroundStyle(.secondary)
                            Spacer()
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 10)
                        .background(recessedFill, in: RoundedRectangle(cornerRadius: 9, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 9, style: .continuous).strokeBorder(cardBorder.opacity(0.6), lineWidth: 0.6))
                    } else {
                        LazyVGrid(columns: [GridItem(.adaptive(minimum: 190), spacing: 8)], alignment: .leading, spacing: 8) {
                            ForEach(store.settings.excludedBundleIDs, id: \.self) { bid in
                                excludedAppChip(bundleID: bid)
                            }
                        }
                    }
                }
            }
        }
    }

    // Privacy Mini Visual 1: Raw secret -> masked Vault card
    private func vaultAutoSaveVisual(isOn: Bool) -> some View {
        HStack(spacing: 8) {
            Text("sk-9f…")
                .font(.system(size: 9.5, weight: .semibold, design: .monospaced))
                .foregroundStyle(isOn ? .secondary : NotchVaultTheme.coral)
                .padding(.horizontal, 7)
                .padding(.vertical, 5)
                .background(cardBackground, in: RoundedRectangle(cornerRadius: 6))
                .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(isOn ? cardBorder : NotchVaultTheme.coral.opacity(0.45), lineWidth: 0.65))

            Image(systemName: "arrow.right")
                .font(.system(size: 10, weight: .bold))
                .foregroundStyle(isOn ? NotchVaultTheme.mint : .secondary.opacity(0.4))

            HStack(spacing: 4) {
                Image(systemName: isOn ? "lock.fill" : "lock.open")
                    .font(.system(size: 9.5, weight: .bold))
                    .foregroundStyle(isOn ? NotchVaultTheme.mint : .secondary.opacity(0.55))
                Text(isOn ? "••••••" : "plain")
                    .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                    .foregroundStyle(isOn ? (isLight ? Color(hex: "#047857") : Color(hex: "#6EE7B7")) : .secondary)
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 5)
            .background(
                RoundedRectangle(cornerRadius: 6)
                    .fill(isOn ? NotchVaultTheme.mint.opacity(isLight ? 0.14 : 0.22) : Color.primary.opacity(0.05))
            )
            .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(isOn ? NotchVaultTheme.mint.opacity(0.35) : cardBorder, lineWidth: 0.7))
        }
    }

    // Privacy Mini Visual 2: Shield blocking secret flow
    private func blockSecretsVisual(isOn: Bool) -> some View {
        HStack(spacing: 10) {
            Image(systemName: "key.fill")
                .font(.system(size: 13))
                .foregroundStyle(NotchVaultTheme.amber)
                .frame(width: 28, height: 28)
                .background(NotchVaultTheme.amber.opacity(0.14), in: RoundedRectangle(cornerRadius: 7))

            ZStack {
                Circle()
                    .fill(isOn ? NotchVaultTheme.indigo.opacity(isLight ? 0.14 : 0.25) : Color.primary.opacity(0.05))
                    .frame(width: 32, height: 32)
                Image(systemName: isOn ? "shield.slash.fill" : "arrow.right")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(isOn ? NotchVaultTheme.indigo : .secondary.opacity(0.5))
            }

            Image(systemName: isOn ? "nosign" : "tray.full")
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(isOn ? NotchVaultTheme.coral.opacity(0.8) : .secondary)
                .frame(width: 28, height: 28)
                .background(cardBackground, in: RoundedRectangle(cornerRadius: 7))
                .overlay(RoundedRectangle(cornerRadius: 7).strokeBorder(cardBorder, lineWidth: 0.65))
        }
    }

    // Privacy Mini Visual 3: Window masked during screen share
    private func screenShareHideVisual(isOn: Bool) -> some View {
        ZStack {
            RoundedRectangle(cornerRadius: 7, style: .continuous)
                .fill(isLight ? Color(hex: "#E2E8F0").opacity(0.65) : Color.white.opacity(0.08))
                .frame(width: 112, height: 42)
                .overlay(
                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                        .strokeBorder(isOn ? NotchVaultTheme.blue.opacity(0.4) : cardBorder, lineWidth: 0.75)
                )

            HStack(spacing: 5) {
                RoundedRectangle(cornerRadius: 4, style: .continuous)
                    .fill(isOn ? NotchVaultTheme.blue.opacity(0.16) : cardBackground)
                    .frame(width: 54, height: 28)
                    .overlay(
                        Image(systemName: isOn ? "eye.slash.fill" : "macwindow")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(isOn ? NotchVaultTheme.blue : .secondary)
                    )
                VStack(alignment: .leading, spacing: 3) {
                    RoundedRectangle(cornerRadius: 1.5).fill(Color.primary.opacity(0.16)).frame(width: 34, height: 3.5)
                    RoundedRectangle(cornerRadius: 1.5).fill(Color.primary.opacity(0.10)).frame(width: 24, height: 3.5)
                    RoundedRectangle(cornerRadius: 1.5).fill(Color.primary.opacity(0.10)).frame(width: 28, height: 3.5)
                }
            }

            if isOn {
                Circle()
                    .fill(NotchVaultTheme.blue)
                    .frame(width: 14, height: 14)
                    .overlay(
                        Image(systemName: "video.slash.fill")
                            .font(.system(size: 7.5, weight: .bold))
                            .foregroundStyle(.white)
                    )
                    .offset(x: 48, y: -15)
            }
        }
    }

    private func retentionDropdownCard(
        title: String,
        subtitle: String,
        icon: String,
        iconColor: Color,
        selectedLabel: String,
        selectedValue: Int,
        options: [(label: String, value: Int)],
        progress: Double,
        onSelect: @escaping (Int) -> Void
    ) -> some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack(spacing: 10) {
                ZStack {
                    RoundedRectangle(cornerRadius: 7.5, style: .continuous)
                        .fill(iconColor.opacity(isLight ? 0.14 : 0.22))
                        .frame(width: 28, height: 28)
                    Image(systemName: icon)
                        .font(.system(size: 12.5, weight: .semibold))
                        .foregroundStyle(iconColor)
                }
                VStack(alignment: .leading, spacing: 1) {
                    Text(title)
                        .font(.system(size: 12.5, weight: .semibold))
                    Text(subtitle)
                        .font(.system(size: 10))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                Spacer(minLength: 6)

                SettingsDropdownButton(
                    selectedLabel: selectedLabel,
                    selectedValue: selectedValue,
                    options: options,
                    cardBackground: cardBackground,
                    cardBorder: cardBorder,
                    isLight: isLight,
                    onSelect: onSelect
                )
            }

            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(Color.primary.opacity(isLight ? 0.08 : 0.12))
                    Capsule()
                        .fill(selectedValue <= 0 ? NotchVaultTheme.mint : iconColor)
                        .frame(width: max(8, geo.size.width * min(1, max(0, progress))))
                        .animation(.easeOut(duration: 0.2), value: progress)
                }
            }
            .frame(height: 4.5)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(cardBackground, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(cardBorder, lineWidth: 0.75))
        .shadow(color: .black.opacity(isLight ? 0.03 : 0.20), radius: 5, y: 1.5)
    }

    private func excludedAppChip(bundleID: String) -> some View {
        let info = resolveAppInfo(for: bundleID)
        return HStack(spacing: 8) {
            if let icon = info.icon {
                Image(nsImage: icon)
                    .resizable()
                    .interpolation(.high)
                    .frame(width: 24, height: 24)
            } else {
                Image(systemName: "app.fill")
                    .font(.system(size: 16))
                    .foregroundStyle(.secondary)
                    .frame(width: 24, height: 24)
            }

            VStack(alignment: .leading, spacing: 0.5) {
                Text(info.name)
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundStyle(.primary)
                    .lineLimit(1)
                Text(bundleID)
                    .font(.system(size: 9.5, design: .monospaced))
                    .foregroundStyle(.tertiary)
                    .lineLimit(1)
            }

            Spacer(minLength: 4)

            Button {
                store.removeExcludedBundleID(bundleID)
            } label: {
                Image(systemName: "xmark.circle.fill")
                    .font(.system(size: 13))
                    .foregroundStyle(.secondary.opacity(0.65))
            }
            .buttonStyle(.plain)
            .help("Remove \(info.name)")
            .accessibilityLabel("Remove \(info.name) from excluded apps")
            .accessibilityHint("Allows clipboard copies from \(info.name) to be recorded again")
        }
        .padding(.horizontal, 9)
        .padding(.vertical, 6.5)
        .background(cardBackground, in: RoundedRectangle(cornerRadius: 9, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 9, style: .continuous).strokeBorder(cardBorder, lineWidth: 0.7))
    }

    private func resolveAppInfo(for bundleID: String) -> (name: String, icon: NSImage?) {
        if let appURL = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID) {
            let icon = NSWorkspace.shared.icon(forFile: appURL.path)
            let rawName = FileManager.default.displayName(atPath: appURL.path)
            let name = rawName.hasSuffix(".app") ? String(rawName.dropLast(4)) : rawName
            return (name, icon)
        }
        return (friendlyAppName(from: bundleID), nil)
    }

    private func chooseExcludedAppsFromFinder() {
        let panel = NSOpenPanel()
        panel.title = "Choose Apps to Exclude"
        panel.message = "Select one or more applications. Copies made inside them won't be recorded."
        panel.prompt = "Exclude"
        panel.directoryURL = URL(fileURLWithPath: "/Applications")
        panel.allowedContentTypes = [.application]
        panel.allowsMultipleSelection = true
        panel.canChooseFiles = true
        panel.canChooseDirectories = false

        guard panel.runModal() == .OK else { return }
        var addedCount = 0
        for url in panel.urls {
            if let bundleID = Bundle(url: url)?.bundleIdentifier, !bundleID.isEmpty {
                store.addExcludedBundleID(bundleID)
                addedCount += 1
            }
        }
        if addedCount == 0 {
            store.showToast("Could not read bundle ID for selected app")
        } else {
            store.showToast(addedCount == 1 ? "Excluded app added" : "Added \(addedCount) excluded apps")
        }
    }

    // MARK: - 5. Storage Card
    private var storageCard: some View {
        let usage = store.storageUsage
        let totalLabel = Self.formatByteCount(usage.totalBytes)
        let historyItemCount = store.items.count
        let imageItemsByFile: [String: ClipboardItem] = Dictionary(
            store.items.compactMap { item in
                guard let name = item.imageFileName else { return nil }
                return (name, item)
            },
            uniquingKeysWith: { first, _ in first }
        )

        return cardContainer {
            VStack(alignment: .leading, spacing: 14) {
                HStack(alignment: .center) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Storage")
                            .font(.system(size: 15, weight: .bold))
                        Text(store.storage.baseDirectory.path.replacingOccurrences(of: NSHomeDirectory(), with: "~"))
                            .font(.caption.monospaced())
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                            .truncationMode(.middle)
                    }
                    Spacer()
                    if store.isCalculatingStorage && usage == .empty {
                        ProgressView().controlSize(.small)
                    } else {
                        Text(totalLabel)
                            .font(.system(size: 18, weight: .bold, design: .rounded))
                            .foregroundStyle(.primary)
                            .padding(.trailing, 6)
                    }
                    subtleButton("Refresh", icon: "arrow.clockwise") {
                        store.refreshStorageUsage()
                    }
                    .disabled(store.isCalculatingStorage)
                    subtleButton("Show in Finder", icon: "folder") {
                        NSWorkspace.shared.open(store.storage.baseDirectory)
                    }
                }

                // Segmented usage bar + breakdown tiles
                VStack(spacing: 10) {
                    storageUsageBar(usage: usage)

                    HStack(spacing: 8) {
                        storageStatChip(label: "Images", count: "\(usage.imageCount) files", bytes: usage.imagesBytes, color: NotchVaultTheme.coral)
                        storageStatChip(label: "History", count: "\(historyItemCount) items", bytes: usage.historyBytes, color: NotchVaultTheme.blue)
                        storageStatChip(label: "Metadata", count: "collections & prefs", bytes: usage.metadataBytes, color: NotchVaultTheme.indigo)
                        if usage.otherBytes > 0 {
                            storageStatChip(label: "Other", count: "local data", bytes: usage.otherBytes, color: .secondary)
                        }
                    }
                }
                .padding(12)
                .background(recessedFill, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(cardBorder.opacity(0.65), lineWidth: 0.6))

                // Stored Images list
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Text("Stored Images (\(usage.imageCount))")
                            .font(.system(size: 12.5, weight: .semibold))
                        Spacer()
                        Text(Self.formatByteCount(usage.imagesBytes))
                            .font(.caption.monospacedDigit().weight(.medium))
                            .foregroundStyle(.secondary)
                    }

                    if usage.images.isEmpty {
                        Text("No images are currently saved.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .padding(.vertical, 6)
                    } else {
                        ScrollView {
                            LazyVStack(spacing: 0) {
                                ForEach(Array(usage.images.enumerated()), id: \.element.id) { index, info in
                                    let linked = imageItemsByFile[info.fileName]
                                    let isDeleting = linked.map { store.deletingItemIDs.contains($0.id) } ?? false
                                    storedImageRow(info, linkedItem: linked)
                                        .vanishOnDelete(
                                            isDeleting: isDeleting,
                                            reduceMotion: store.settings.reduceMotionOverride,
                                            accentColor: NotchVaultTheme.coral,
                                            seed: linked?.id.hashValue ?? info.id.hashValue
                                        )
                                        .transition(.opacity)
                                    if index < usage.images.count - 1 {
                                        Divider().padding(.leading, 52)
                                    }
                                }
                            }
                        }
                        .frame(height: min(240, CGFloat(usage.images.count) * 48))
                        .background(recessedFill, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(cardBorder.opacity(0.65), lineWidth: 0.6))
                    }
                }
            }
        }
    }

    // MARK: - 6. Data Management Card
    private var dataManagementCard: some View {
        cardContainer {
            HStack(alignment: .center, spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Data Management")
                        .font(.system(size: 15, weight: .bold))
                    Text("Export a local JSON backup or clear stored clipboard entries.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                subtleButton("Export JSON", icon: "square.and.arrow.up") {
                    store.exportHistory()
                }
                subtleButton("Clear Unpinned", icon: "trash") {
                    store.clearAllHistory(keepPinned: true)
                }
                Button(role: .destructive) {
                    store.clearAllHistory(keepPinned: false)
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: "trash.fill")
                            .font(.system(size: 11))
                        Text("Clear All")
                            .font(.system(size: 11.5, weight: .semibold))
                    }
                    .foregroundStyle(NotchVaultTheme.coral)
                    .padding(.horizontal, 11)
                    .frame(height: 28)
                    .background(NotchVaultTheme.coral.opacity(isLight ? 0.08 : 0.16), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).strokeBorder(NotchVaultTheme.coral.opacity(0.28), lineWidth: 0.7))
                }
                .buttonStyle(.plain)
            }
        }
    }

    // MARK: - 7. Factory Reset (Danger Zone)
    private var factoryResetCard: some View {
        cardContainer {
            HStack(alignment: .center, spacing: 14) {
                ZStack {
                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                        .fill(NotchVaultTheme.coral.opacity(isLight ? 0.11 : 0.20))
                        .frame(width: 36, height: 36)
                    Image(systemName: "arrow.counterclockwise.circle.fill")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(NotchVaultTheme.coral)
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text("Factory Reset")
                        .font(.system(size: 15, weight: .bold))
                    Text("Delete all history, encrypted Vault secrets, Keychain key, saved images, collections, and reset every setting to defaults.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 12)
                Button(role: .destructive) {
                    showFactoryResetAlert = true
                } label: {
                    HStack(spacing: 5.5) {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .font(.system(size: 11))
                        Text("Factory Reset…")
                            .font(.system(size: 11.5, weight: .semibold))
                    }
                    .foregroundStyle(.white)
                    .padding(.horizontal, 13)
                    .frame(height: 30)
                    .background(NotchVaultTheme.coral, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                    .shadow(color: NotchVaultTheme.coral.opacity(isLight ? 0.24 : 0.34), radius: 4, y: 1.5)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Factory Reset NotchVault")
                .accessibilityHint("Prompts for confirmation before permanently deleting all data and resetting all settings.")
            }
        }
    }

    // MARK: - Reusable Card Primitives (Matching AboutView)
    private func cardContainer<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        content()
            .padding(18)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(cardBackground, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(cardBorder, lineWidth: 0.75))
            .shadow(color: .black.opacity(isLight ? 0.03 : 0.20), radius: 5, y: 1.5)
    }

    private func cardHeader(title: String, subtitle: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(.system(size: 15, weight: .bold))
            Text(subtitle)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }

    private func subtleButton(
        _ title: String,
        icon: String,
        tint: Color? = nil,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: 5.5) {
                Image(systemName: icon)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(tint ?? .secondary)
                Text(title)
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundStyle(tint ?? .primary)
            }
            .padding(.horizontal, 11)
            .frame(height: 28)
            .background(
                (tint.map { $0.opacity(isLight ? 0.10 : 0.18) }) ?? recessedFill,
                in: RoundedRectangle(cornerRadius: 8, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .strokeBorder((tint?.opacity(0.32)) ?? cardBorder, lineWidth: 0.7)
            )
        }
        .buttonStyle(.plain)
    }

    // MARK: - Storage Subviews
    private func storageStatChip(label: String, count: String, bytes: Int64, color: Color) -> some View {
        HStack(spacing: 8) {
            Circle().fill(color).frame(width: 7.5, height: 7.5)
            VStack(alignment: .leading, spacing: 1) {
                Text(label)
                    .font(.system(size: 10.5, weight: .medium))
                    .foregroundStyle(.secondary)
                Text(Self.formatByteCount(bytes))
                    .font(.system(size: 12, weight: .semibold, design: .monospaced))
                    .foregroundStyle(.primary)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(cardBackground, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).strokeBorder(cardBorder.opacity(0.7), lineWidth: 0.6))
        .help(count)
    }

    private func storageUsageBar(usage: StorageUsage) -> some View {
        let total = max(1, Double(usage.totalBytes))
        let segments: [(Double, Color)] = [
            (Double(usage.imagesBytes) / total, NotchVaultTheme.coral),
            (Double(usage.historyBytes) / total, NotchVaultTheme.blue),
            (Double(usage.metadataBytes) / total, NotchVaultTheme.indigo),
            (Double(usage.otherBytes) / total, Color.secondary.opacity(0.7))
        ].filter { $0.0 > 0 }

        return GeometryReader { geo in
            ZStack(alignment: .leading) {
                RoundedRectangle(cornerRadius: 4, style: .continuous)
                    .fill(Color.primary.opacity(0.08))
                if usage.totalBytes > 0 {
                    HStack(spacing: 1.5) {
                        ForEach(Array(segments.enumerated()), id: \.offset) { _, segment in
                            RoundedRectangle(cornerRadius: 2, style: .continuous)
                                .fill(segment.1)
                                .frame(width: max(3, geo.size.width * segment.0))
                        }
                    }
                    .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
                }
            }
        }
        .frame(height: 9)
    }

    private func storedImageRow(_ info: StoredImageInfo, linkedItem: ClipboardItem?) -> some View {
        let thumbnail = store.loadImage(fileName: info.fileName)
        let dimensionsText: String = {
            if let w = linkedItem?.imageWidth, let h = linkedItem?.imageHeight {
                return "\(w)×\(h) px"
            }
            return "Image"
        }()
        let subtitle: String = {
            var parts: [String] = []
            if let sourceApp = linkedItem?.sourceApp, !sourceApp.isEmpty {
                parts.append(sourceApp)
            } else if linkedItem == nil {
                parts.append("Unreferenced")
            }
            if let date = linkedItem?.timestamp ?? info.modifiedAt {
                parts.append(date.formatted(date: .abbreviated, time: .shortened))
            }
            return parts.joined(separator: " · ")
        }()

        return HStack(spacing: 10) {
            Group {
                if let thumbnail {
                    Image(nsImage: thumbnail)
                        .resizable()
                        .aspectRatio(contentMode: .fill)
                } else {
                    ZStack {
                        Color.primary.opacity(0.06)
                        Image(systemName: "photo")
                            .font(.system(size: 12))
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .frame(width: 34, height: 34)
            .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(cardBorder, lineWidth: 0.5))

            VStack(alignment: .leading, spacing: 1.5) {
                HStack(spacing: 6) {
                    Text(dimensionsText)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(.primary)
                        .lineLimit(1)
                    if linkedItem?.isPinned == true {
                        Image(systemName: "pin.fill")
                            .font(.system(size: 8.5))
                            .foregroundStyle(NotchVaultTheme.amber)
                    }
                }
                Text(subtitle.isEmpty ? info.fileName : subtitle)
                    .font(.system(size: 10.5))
                    .foregroundStyle(linkedItem == nil ? NotchVaultTheme.amber : .secondary)
                    .lineLimit(1)
            }

            Spacer(minLength: 8)

            Text(Self.formatByteCount(info.sizeBytes))
                .font(.system(size: 11, weight: .medium).monospacedDigit())
                .foregroundStyle(.secondary)

            HStack(spacing: 4) {
                Button {
                    NSWorkspace.shared.activateFileViewerSelecting([info.url])
                } label: {
                    Image(systemName: "arrow.up.right.square")
                        .font(.system(size: 11.5))
                        .foregroundStyle(.secondary)
                        .frame(width: 22, height: 22)
                }
                .buttonStyle(.plain)
                .help("Show in Finder")
                .accessibilityLabel("Show \(info.fileName) in Finder")
                .accessibilityHint("Reveals the stored image file in Finder")

                Button {
                    store.deleteStoredImage(info)
                } label: {
                    Image(systemName: "trash")
                        .font(.system(size: 11.5))
                        .foregroundStyle(NotchVaultTheme.coral)
                        .frame(width: 22, height: 22)
                }
                .buttonStyle(.plain)
                .help("Delete image")
                .accessibilityLabel("Delete stored image \(info.fileName)")
                .accessibilityHint("Permanently removes this image file from disk")
            }
        }
        .padding(.horizontal, 12)
        .frame(height: 48)
    }

    // MARK: - Appearance & Notch Visual Previews
    private func appearanceThumbnailCard(_ mode: AppearanceMode) -> some View {
        let isSelected = store.settings.appearanceMode == mode
        return Button {
            store.updateSettings { $0.appearanceMode = mode }
        } label: {
            VStack(spacing: 6) {
                ZStack(alignment: .bottomTrailing) {
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(Color.clear)
                        .frame(maxWidth: .infinity)
                        .frame(height: 66)
                        .overlay {
                            GeometryReader { geo in
                                Group {
                                    switch mode {
                                    case .light: lightThumb
                                    case .dark: darkThumb
                                    case .system:
                                        HStack(spacing: 0) {
                                            lightThumb.frame(width: geo.size.width / 2, height: geo.size.height).clipped()
                                            darkThumb.frame(width: geo.size.width / 2, height: geo.size.height).clipped()
                                        }
                                    }
                                }
                                .frame(width: geo.size.width, height: geo.size.height)
                                .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                            }
                        }
                        .overlay(
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .strokeBorder(isSelected ? NotchVaultTheme.blue : cardBorder, lineWidth: isSelected ? 2 : 0.8)
                        )
                        .shadow(color: isSelected ? NotchVaultTheme.blue.opacity(0.20) : .clear, radius: 6, y: 2)
                    if isSelected {
                        Image(systemName: "checkmark.circle.fill")
                            .font(.system(size: 14))
                            .foregroundStyle(.white, NotchVaultTheme.blue)
                            .offset(x: 4, y: 4)
                    }
                }
                Text(mode.rawValue)
                    .font(.system(size: 11.5, weight: isSelected ? .semibold : .medium))
                    .foregroundStyle(isSelected ? NotchVaultTheme.blue : .secondary)
            }
        }
        .buttonStyle(.plain)
    }

    private var lightThumb: some View {
        ZStack {
            LinearGradient(colors: [Color(hex: "#DBEAFE"), Color(hex: "#E0E7FF"), Color(hex: "#F8FAFC")], startPoint: .topLeading, endPoint: .bottomTrailing)
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 2) {
                    Circle().fill(Color.red.opacity(0.85)).frame(width: 3, height: 3)
                    Circle().fill(Color.yellow.opacity(0.85)).frame(width: 3, height: 3)
                    Circle().fill(Color.green.opacity(0.85)).frame(width: 3, height: 3)
                }
                RoundedRectangle(cornerRadius: 2).fill(Color.white).frame(width: 42, height: 20)
            }
            .padding(5)
            .background(Color.white.opacity(0.88), in: RoundedRectangle(cornerRadius: 4))
            .offset(x: 4, y: 4)
        }
    }

    private var darkThumb: some View {
        ZStack {
            LinearGradient(colors: [Color(hex: "#0D111A"), Color(hex: "#1E293B"), Color(hex: "#1E1B4B")], startPoint: .topLeading, endPoint: .bottomTrailing)
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 2) {
                    Circle().fill(Color.red.opacity(0.9)).frame(width: 3, height: 3)
                    Circle().fill(Color.yellow.opacity(0.9)).frame(width: 3, height: 3)
                    Circle().fill(Color.green.opacity(0.9)).frame(width: 3, height: 3)
                }
                RoundedRectangle(cornerRadius: 2).fill(Color(hex: "#171D2B")).frame(width: 42, height: 20)
            }
            .padding(5)
            .background(Color(hex: "#0F172A").opacity(0.95), in: RoundedRectangle(cornerRadius: 4))
            .offset(x: 4, y: 4)
        }
    }

    private struct NotchDimensionPreset: Identifiable {
        let title: String
        let width: Double
        let height: Double
        let graphicWidth: CGFloat
        let graphicHeight: CGFloat
        let notchRatio: CGFloat
        var id: String { title }
    }

    private static let notchPresets: [NotchDimensionPreset] = [
        NotchDimensionPreset(title: "Mini", width: 400, height: 240, graphicWidth: 28, graphicHeight: 19, notchRatio: 0.42),
        NotchDimensionPreset(title: "Compact", width: 436, height: 280, graphicWidth: 34, graphicHeight: 22, notchRatio: 0.46),
        NotchDimensionPreset(title: "Standard", width: 468, height: 316, graphicWidth: 40, graphicHeight: 24, notchRatio: 0.50),
        NotchDimensionPreset(title: "Large", width: 540, height: 380, graphicWidth: 46, graphicHeight: 25, notchRatio: 0.54),
        NotchDimensionPreset(title: "Wide", width: 620, height: 440, graphicWidth: 52, graphicHeight: 26, notchRatio: 0.58)
    ]

    private var activePresetTitle: String? {
        Self.notchPresets.first {
            abs(store.settings.notchExpandedWidth - $0.width) < 1 &&
            abs(store.settings.notchExpandedHeight - $0.height) < 1
        }?.title
    }

    private var notchThemeSegmentedControl: some View {
        HStack(spacing: 2) {
            ForEach(NotchAppearanceMode.allCases) { mode in
                let isSelected = store.settings.notchAppearanceMode == mode
                let iconName: String = {
                    switch mode {
                    case .matchApp: return "laptopcomputer"
                    case .light: return "sun.max"
                    case .dark: return "moon"
                    }
                }()
                Button {
                    store.updateSettings { $0.notchAppearanceMode = mode }
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: iconName)
                            .font(.system(size: 11, weight: isSelected ? .semibold : .medium))
                        Text(mode.rawValue)
                            .font(.system(size: 11.5, weight: isSelected ? .semibold : .medium))
                            .lineLimit(1)
                    }
                    .foregroundStyle(isSelected ? .white : .primary.opacity(0.8))
                    .padding(.horizontal, 11)
                    .frame(height: 26)
                    .background(
                        RoundedRectangle(cornerRadius: 6.5, style: .continuous)
                            .fill(isSelected ? NotchVaultTheme.blue : Color.clear)
                    )
                    .shadow(color: isSelected ? NotchVaultTheme.blue.opacity(0.28) : .clear, radius: 4, y: 1)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(3)
        .background(
            RoundedRectangle(cornerRadius: 9, style: .continuous)
                .fill(isLight ? Color(hex: "#E8EEF6") : Color.white.opacity(0.08))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 9, style: .continuous)
                .strokeBorder(cardBorder.opacity(0.75), lineWidth: 0.65)
        )
    }

    private var miniMacBookNotchPreview: some View {
        let lidW: CGFloat = 248
        let lidH: CGFloat = 76
        let screenW: CGFloat = lidW - 14
        let screenH: CGFloat = lidH - 7
        let bezelTop: CGFloat = lidH - screenH
        let outlineW = min(screenW - 18, max(98, CGFloat(store.settings.notchExpandedWidth) * 0.285))
        let outlineH = min(screenH - 12, max(24, CGFloat(store.settings.notchExpandedHeight) * 0.105))
        let blueprintInk = isLight ? Color(hex: "#64748B").opacity(0.72) : Color(hex: "#93C5FD").opacity(0.78)
        let blueprintText = isLight ? Color(hex: "#475569") : Color(hex: "#BFDBFE")
        let widthInt = Int(store.settings.notchExpandedWidth.rounded())
        let heightInt = Int(store.settings.notchExpandedHeight.rounded())
        let badgeText = activePresetTitle.map { "\($0) Preset Preview" } ?? "Custom Size Preview"

        return ZStack(alignment: .bottom) {
            miniNotchBlueprint(
                lidW: lidW,
                lidH: lidH,
                screenW: screenW,
                screenH: screenH,
                bezelTop: bezelTop,
                outlineW: outlineW,
                outlineH: outlineH,
                widthInt: widthInt,
                heightInt: heightInt,
                blueprintInk: blueprintInk,
                blueprintText: blueprintText
            )
            miniNotchPreviewBadge(text: badgeText)
        }
        .frame(maxWidth: .infinity)
        .frame(height: 122)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(isLight ? Color(hex: "#F1F5FB") : Color.white.opacity(0.04))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(cardBorder.opacity(0.75), lineWidth: 0.7)
        )
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    private func miniNotchBlueprint(
        lidW: CGFloat,
        lidH: CGFloat,
        screenW: CGFloat,
        screenH: CGFloat,
        bezelTop: CGFloat,
        outlineW: CGFloat,
        outlineH: CGFloat,
        widthInt: Int,
        heightInt: Int,
        blueprintInk: Color,
        blueprintText: Color
    ) -> some View {
        let lidShape = UnevenRoundedRectangle(topLeadingRadius: 12, bottomLeadingRadius: 0, bottomTrailingRadius: 0, topTrailingRadius: 12)
        let screenShape = UnevenRoundedRectangle(topLeadingRadius: 7.5, bottomLeadingRadius: 0, bottomTrailingRadius: 0, topTrailingRadius: 7.5)
        let notchOutline = NotchShape(topShoulderRadius: 4, bottomCornerRadius: 6.5)

        return lidShape
            .fill(Color.black)
            .frame(width: lidW, height: lidH)
            .overlay(alignment: .bottom) {
                screenShape
                    .fill(NotchVaultTheme.brandGradient)
                    .frame(width: screenW, height: screenH)
                    .overlay(alignment: .top) {
                        notchOutline
                            .fill(Color.white.opacity(0.32))
                            .frame(width: outlineW, height: outlineH)
                            .overlay(notchOutline.strokeBorder(Color.white.opacity(0.88), lineWidth: 1.0))
                            .overlay(alignment: .top) {
                                UnevenRoundedRectangle(topLeadingRadius: 0, bottomLeadingRadius: 4, bottomTrailingRadius: 4, topTrailingRadius: 0)
                                    .fill(Color.black)
                                    .frame(width: 48, height: 10)
                            }
                            .overlay(alignment: .top) {
                                miniNotchWidthAnnotation(
                                    outlineW: outlineW,
                                    widthInt: widthInt,
                                    color: blueprintInk,
                                    textColor: blueprintText
                                )
                            }
                            .overlay(alignment: .topTrailing) {
                                miniNotchHeightAnnotation(
                                    lidW: lidW,
                                    outlineW: outlineW,
                                    outlineH: outlineH,
                                    heightInt: heightInt,
                                    color: blueprintInk,
                                    textColor: blueprintText
                                )
                            }
                            .animation(.easeOut(duration: 0.12), value: store.settings.notchExpandedWidth)
                            .animation(.easeOut(duration: 0.12), value: store.settings.notchExpandedHeight)
                    }
            }
            .overlay(alignment: .topTrailing) {
                Color.clear.frame(width: 0, height: bezelTop)
            }
    }

    private func miniNotchWidthAnnotation(
        outlineW: CGFloat,
        widthInt: Int,
        color: Color,
        textColor: Color
    ) -> some View {
        VStack(spacing: 0) {
            HStack(spacing: 4) {
                blueprintTick(vertical: true, color: color)
                blueprintHorizontalLine(color: color)
                Text("← \(widthInt) pt →")
                    .font(.system(size: 10.5, weight: .medium).monospacedDigit())
                    .foregroundStyle(textColor)
                    .fixedSize()
                blueprintHorizontalLine(color: color)
                blueprintTick(vertical: true, color: color)
            }
            .frame(width: outlineW, height: 14)

            HStack {
                dashedVerticalSegment(height: 15, color: color)
                Spacer()
                dashedVerticalSegment(height: 15, color: color)
            }
            .frame(width: outlineW)
        }
        .offset(y: -29)
    }

    private func miniNotchHeightAnnotation(
        lidW: CGFloat,
        outlineW: CGFloat,
        outlineH: CGFloat,
        heightInt: Int,
        color: Color,
        textColor: Color
    ) -> some View {
        let extWidth = ((lidW - outlineW) / 2) + 14
        let labelSpace: CGFloat = 68
        return HStack(spacing: 4) {
            VStack(spacing: 0) {
                dashedHorizontalSegment(width: extWidth, color: color)
                Spacer(minLength: 0)
                dashedHorizontalSegment(width: extWidth, color: color)
            }
            .frame(width: extWidth, height: outlineH)

            HStack(spacing: 4) {
                VStack(spacing: 0) {
                    blueprintTick(vertical: false, color: color)
                    Rectangle()
                        .fill(color)
                        .frame(width: 0.9)
                    blueprintTick(vertical: false, color: color)
                }
                .frame(width: 7, height: outlineH)

                Text("↕ \(heightInt) pt")
                    .font(.system(size: 10.5, weight: .medium).monospacedDigit())
                    .foregroundStyle(textColor)
                    .fixedSize()
            }
            .frame(width: labelSpace, alignment: .leading)
        }
        .offset(x: extWidth + labelSpace + 4)
    }

    private func miniNotchPreviewBadge(text: String) -> some View {
        HStack {
            Spacer()
            Text(text)
                .font(.system(size: 10.5, weight: .medium))
                .foregroundStyle(.secondary)
                .padding(.horizontal, 11)
                .padding(.vertical, 4)
                .background(Capsule().fill(cardBackground))
                .overlay(Capsule().strokeBorder(cardBorder, lineWidth: 0.7))
                .shadow(color: Color.black.opacity(isLight ? 0.05 : 0.25), radius: 4, y: 1)
                .padding(.trailing, 12)
                .padding(.bottom, 10)
        }
    }

    private func blueprintTick(vertical: Bool, color: Color) -> some View {
        Rectangle()
            .fill(color)
            .frame(width: vertical ? 0.9 : 7, height: vertical ? 7 : 0.9)
    }

    private func blueprintHorizontalLine(color: Color) -> some View {
        Rectangle()
            .fill(color)
            .frame(maxWidth: .infinity, maxHeight: 0.9)
    }

    private func dashedVerticalSegment(height: CGFloat, color: Color) -> some View {
        Path { path in
            path.move(to: CGPoint(x: 0.5, y: 0))
            path.addLine(to: CGPoint(x: 0.5, y: height))
        }
        .stroke(color.opacity(0.65), style: StrokeStyle(lineWidth: 0.85, dash: [2.5, 2.5]))
        .frame(width: 1, height: height)
    }

    private func dashedHorizontalSegment(width: CGFloat, color: Color) -> some View {
        Path { path in
            path.move(to: CGPoint(x: 0, y: 0.5))
            path.addLine(to: CGPoint(x: width, y: 0.5))
        }
        .stroke(color.opacity(0.65), style: StrokeStyle(lineWidth: 0.85, dash: [2.5, 2.5]))
        .frame(width: width, height: 1)
    }

    private func notchPresetCard(_ preset: NotchDimensionPreset) -> some View {
        let isMatch = abs(store.settings.notchExpandedWidth - preset.width) < 1 &&
            abs(store.settings.notchExpandedHeight - preset.height) < 1
        let strokeColor = isMatch ? NotchVaultTheme.blue : Color.primary.opacity(isLight ? 0.34 : 0.42)
        let cardFill = isMatch
            ? (isLight ? Color.white : NotchVaultTheme.blue.opacity(0.16))
            : (isLight ? Color(hex: "#F6F8FC") : Color.white.opacity(0.04))

        return Button {
            store.isPreviewingNotchSize = true
            store.isNotchExpanded = true
            store.updateSettings {
                $0.notchExpandedWidth = preset.width
                $0.notchExpandedHeight = preset.height
            }
        } label: {
            ZStack {
                VStack(spacing: 6) {
                    Spacer(minLength: 8)
                    RoundedRectangle(cornerRadius: 4, style: .continuous)
                        .strokeBorder(strokeColor, lineWidth: isMatch ? 1.5 : 1.15)
                        .frame(width: preset.graphicWidth, height: preset.graphicHeight)
                        .background(
                            RoundedRectangle(cornerRadius: 4, style: .continuous)
                                .fill(isMatch ? NotchVaultTheme.blue.opacity(isLight ? 0.06 : 0.14) : Color.clear)
                        )
                        .overlay(alignment: .top) {
                            UnevenRoundedRectangle(topLeadingRadius: 0, bottomLeadingRadius: 2.5, bottomTrailingRadius: 2.5, topTrailingRadius: 0)
                                .fill(strokeColor)
                                .frame(width: preset.graphicWidth * preset.notchRatio, height: 4.5)
                        }
                        .frame(height: 28, alignment: .bottom)

                    VStack(spacing: 1.5) {
                        Text(preset.title)
                            .font(.system(size: 12.5, weight: .semibold))
                            .foregroundStyle(.primary)
                            .lineLimit(1)
                        Text("\(Int(preset.width)) × \(Int(preset.height)) pt")
                            .font(.system(size: 10.5, weight: isMatch ? .medium : .regular).monospacedDigit())
                            .foregroundStyle(isMatch ? NotchVaultTheme.blue : .secondary)
                            .lineLimit(1)
                    }
                    Spacer(minLength: 4)
                }
                .frame(maxWidth: .infinity)
                .frame(height: 92)
                .padding(.horizontal, 6)
                .background(
                    RoundedRectangle(cornerRadius: 11, style: .continuous)
                        .fill(cardFill)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 11, style: .continuous)
                        .strokeBorder(
                            isMatch ? NotchVaultTheme.blue : cardBorder.opacity(0.8),
                            lineWidth: isMatch ? 1.5 : 0.7
                        )
                )
                .shadow(
                    color: isMatch
                        ? NotchVaultTheme.blue.opacity(isLight ? 0.14 : 0.25)
                        : .clear,
                    radius: 8,
                    y: 2
                )

                if isMatch {
                    VStack {
                        HStack {
                            Text("SELECTED")
                                .font(.system(size: 8.5, weight: .bold))
                                .tracking(0.3)
                                .foregroundStyle(.white)
                                .padding(.horizontal, 6.5)
                                .padding(.vertical, 2.5)
                                .background(Capsule().fill(NotchVaultTheme.blue))
                            Spacer()
                            Image(systemName: "checkmark.circle.fill")
                                .font(.system(size: 14))
                                .foregroundStyle(.white, NotchVaultTheme.blue)
                        }
                        Spacer()
                    }
                    .padding(7)
                }
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(preset.title) notch preset, \(Int(preset.width)) by \(Int(preset.height)) points")
        .accessibilityAddTraits(isMatch ? .isSelected : [])
    }

    private func copyAnimationStyleCard(_ style: NotchCopyAnimationStyle) -> some View {
        let isSelected = store.settings.notchCopyAnimationStyle == style
        let previewAccent: Color = {
            switch style {
            case .none: return Color(hex: "#64748B")
            case .auroraIngest: return NotchVaultTheme.indigo
            case .contourPulse: return NotchVaultTheme.blue
            case .shockwaveRipple: return NotchVaultTheme.cyan
            case .minimalSlide: return Color(hex: "#64748B")
            }
        }()

        return Button {
            store.updateSettings { $0.notchCopyAnimationStyle = style }
            store.previewNotchCaptureAnimation()
        } label: {
            VStack(alignment: .leading, spacing: 8) {
                ZStack {
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(isLight ? Color(hex: "#0F172A") : Color(hex: "#090D16"))
                        .frame(height: 52)
                    copyAnimationMiniPreview(style, accent: previewAccent)
                }
                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                .overlay(alignment: .topTrailing) {
                    if isSelected {
                        Image(systemName: "checkmark.circle.fill")
                            .font(.system(size: 13))
                            .foregroundStyle(.white, NotchVaultTheme.blue)
                            .padding(5)
                    }
                }

                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 5) {
                        Image(systemName: style.systemImage)
                            .font(.system(size: 10.5, weight: .semibold))
                            .foregroundStyle(isSelected ? NotchVaultTheme.blue : .secondary)
                        Text(style.rawValue)
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(.primary)
                            .lineLimit(1)
                    }
                    Text(style.subtitle)
                        .font(.system(size: 10))
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(10)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .background(
                RoundedRectangle(cornerRadius: 11, style: .continuous)
                    .fill(isSelected ? (isLight ? Color.white : NotchVaultTheme.blue.opacity(0.14)) : recessedFill)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 11, style: .continuous)
                    .strokeBorder(isSelected ? NotchVaultTheme.blue : cardBorder.opacity(0.8), lineWidth: isSelected ? 1.5 : 0.7)
            )
            .shadow(color: isSelected ? NotchVaultTheme.blue.opacity(isLight ? 0.14 : 0.25) : .clear, radius: 6, y: 2)
        }
        .buttonStyle(.plain)
    }

    @ViewBuilder
    private func copyAnimationMiniPreview(_ style: NotchCopyAnimationStyle, accent: Color) -> some View {
        switch style {
        case .none:
            ZStack {
                UnevenRoundedRectangle(topLeadingRadius: 0, bottomLeadingRadius: 7, bottomTrailingRadius: 7, topTrailingRadius: 0)
                    .fill(Color.black)
                    .frame(width: 68, height: 19)
                    .overlay(
                        UnevenRoundedRectangle(topLeadingRadius: 0, bottomLeadingRadius: 7, bottomTrailingRadius: 7, topTrailingRadius: 0)
                            .strokeBorder(Color.white.opacity(0.16), lineWidth: 0.7)
                    )
                Image(systemName: "circle.slash")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(Color.white.opacity(0.65))
            }

        case .auroraIngest:
            ZStack {
                Circle().fill(NotchVaultTheme.blue.opacity(0.55)).frame(width: 28, height: 28).blur(radius: 8).offset(x: -16, y: 6)
                Circle().fill(NotchVaultTheme.violet.opacity(0.55)).frame(width: 26, height: 26).blur(radius: 8).offset(x: 16, y: 4)
                VStack(spacing: 3) {
                    UnevenRoundedRectangle(topLeadingRadius: 0, bottomLeadingRadius: 6, bottomTrailingRadius: 6, topTrailingRadius: 0)
                        .fill(Color.black)
                        .frame(width: 68, height: 18)
                        .overlay(
                            UnevenRoundedRectangle(topLeadingRadius: 0, bottomLeadingRadius: 6, bottomTrailingRadius: 6, topTrailingRadius: 0)
                                .strokeBorder(LinearGradient(colors: [.clear, NotchVaultTheme.cyan.opacity(0.85)], startPoint: .top, endPoint: .bottom), lineWidth: 1)
                        )
                    HStack(spacing: 6) {
                        Capsule().fill(NotchVaultTheme.cyan.opacity(0.8)).frame(width: 2.5, height: 12).rotationEffect(.degrees(18))
                        Capsule().fill(Color.white.opacity(0.85)).frame(width: 2.5, height: 14)
                        Capsule().fill(NotchVaultTheme.violet.opacity(0.85)).frame(width: 2.5, height: 12).rotationEffect(.degrees(-18))
                    }
                }
            }

        case .contourPulse:
            ZStack {
                UnevenRoundedRectangle(topLeadingRadius: 0, bottomLeadingRadius: 8, bottomTrailingRadius: 8, topTrailingRadius: 0)
                    .fill(Color.black)
                    .frame(width: 74, height: 22)
                    .overlay(
                        UnevenRoundedRectangle(topLeadingRadius: 0, bottomLeadingRadius: 8, bottomTrailingRadius: 8, topTrailingRadius: 0)
                            .strokeBorder(
                                AngularGradient(colors: [accent.opacity(0.2), NotchVaultTheme.cyan, .white, accent, accent.opacity(0.2)], center: .center),
                                lineWidth: 1.8
                            )
                    )
                Circle().fill(NotchVaultTheme.cyan.opacity(0.9)).frame(width: 3, height: 3).offset(x: -44, y: 12)
                Circle().fill(Color.white.opacity(0.85)).frame(width: 2.5, height: 2.5).offset(x: 42, y: 14)
                Circle().fill(NotchVaultTheme.blue.opacity(0.9)).frame(width: 3.5, height: 3.5).offset(x: 48, y: 2)
            }

        case .shockwaveRipple:
            ZStack {
                Capsule().strokeBorder(NotchVaultTheme.cyan.opacity(0.25), lineWidth: 1).frame(width: 108, height: 34).offset(y: 6)
                Capsule().strokeBorder(NotchVaultTheme.cyan.opacity(0.50), lineWidth: 1.2).frame(width: 86, height: 24).offset(y: 4)
                UnevenRoundedRectangle(topLeadingRadius: 0, bottomLeadingRadius: 7, bottomTrailingRadius: 7, topTrailingRadius: 0)
                    .fill(Color.black)
                    .frame(width: 64, height: 18)
                    .overlay(
                        UnevenRoundedRectangle(topLeadingRadius: 0, bottomLeadingRadius: 7, bottomTrailingRadius: 7, topTrailingRadius: 0)
                            .strokeBorder(NotchVaultTheme.cyan.opacity(0.85), lineWidth: 1.1)
                    )
            }

        case .minimalSlide:
            VStack(spacing: 0) {
                UnevenRoundedRectangle(topLeadingRadius: 0, bottomLeadingRadius: 7, bottomTrailingRadius: 7, topTrailingRadius: 0)
                    .fill(Color.white.opacity(0.08))
                    .frame(width: 72, height: 20)
                    .overlay(
                        UnevenRoundedRectangle(topLeadingRadius: 0, bottomLeadingRadius: 7, bottomTrailingRadius: 7, topTrailingRadius: 0)
                            .strokeBorder(Color.white.opacity(0.22), lineWidth: 0.7)
                    )
                    .overlay(alignment: .bottom) {
                        Capsule()
                            .fill(Color.white.opacity(0.85))
                            .frame(width: 42, height: 2)
                            .offset(y: -2.5)
                    }
            }
        }
    }

    private func openAnimationStyleCard(_ style: NotchOpenAnimationStyle) -> some View {
        let isSelected = store.settings.notchOpenAnimationStyle == style
        return Button {
            store.updateSettings { $0.notchOpenAnimationStyle = style }
            store.previewNotchOpenAnimation()
        } label: {
            VStack(alignment: .leading, spacing: 8) {
                ZStack {
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(isLight ? Color(hex: "#F1F5FB") : Color(hex: "#090D16"))
                        .frame(height: 52)
                    openAnimationMiniPreview(style)
                }
                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                .overlay(alignment: .topTrailing) {
                    if isSelected {
                        Image(systemName: "checkmark.circle.fill")
                            .font(.system(size: 13))
                            .foregroundStyle(.white, NotchVaultTheme.blue)
                            .padding(5)
                    }
                }

                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 4.5) {
                        Image(systemName: style.systemImage)
                            .font(.system(size: 10.5, weight: .semibold))
                            .foregroundStyle(isSelected ? NotchVaultTheme.blue : .secondary)
                        Text(style.rawValue)
                            .font(.system(size: 11.5, weight: .semibold))
                            .foregroundStyle(.primary)
                            .lineLimit(1)
                    }
                    Text(style.subtitle)
                        .font(.system(size: 9.5))
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(9)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .background(
                RoundedRectangle(cornerRadius: 11, style: .continuous)
                    .fill(isSelected ? (isLight ? Color.white : NotchVaultTheme.blue.opacity(0.14)) : recessedFill)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 11, style: .continuous)
                    .strokeBorder(isSelected ? NotchVaultTheme.blue : cardBorder.opacity(0.8), lineWidth: isSelected ? 1.5 : 0.7)
            )
            .shadow(color: isSelected ? NotchVaultTheme.blue.opacity(isLight ? 0.14 : 0.25) : .clear, radius: 6, y: 2)
        }
        .buttonStyle(.plain)
    }

    @ViewBuilder
    private func openAnimationMiniPreview(_ style: NotchOpenAnimationStyle) -> some View {
        switch style {
        case .none:
            ZStack {
                UnevenRoundedRectangle(topLeadingRadius: 0, bottomLeadingRadius: 9, bottomTrailingRadius: 9, topTrailingRadius: 0)
                    .fill(Color.black)
                    .frame(width: 62, height: 24)
                    .overlay(
                        UnevenRoundedRectangle(topLeadingRadius: 0, bottomLeadingRadius: 9, bottomTrailingRadius: 9, topTrailingRadius: 0)
                            .strokeBorder(Color.white.opacity(0.18), lineWidth: 0.7)
                    )
                Image(systemName: "circle.slash")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(Color.white.opacity(0.65))
            }
        case .fluidSpring:
            VStack(spacing: 0) {
                UnevenRoundedRectangle(topLeadingRadius: 0, bottomLeadingRadius: 10, bottomTrailingRadius: 10, topTrailingRadius: 0)
                    .fill(Color.black)
                    .frame(width: 68, height: 28)
                    .overlay(alignment: .bottom) {
                        RoundedRectangle(cornerRadius: 2).fill(NotchVaultTheme.blue.opacity(0.75)).frame(width: 44, height: 3).padding(.bottom, 5)
                    }
                Image(systemName: "arrow.down")
                    .font(.system(size: 8.5, weight: .bold))
                    .foregroundStyle(NotchVaultTheme.blue)
                    .padding(.top, 3)
            }
        case .elasticBounce:
            ZStack {
                RoundedRectangle(cornerRadius: 7)
                    .strokeBorder(NotchVaultTheme.cyan.opacity(0.35), style: StrokeStyle(lineWidth: 1, dash: [3, 2]))
                    .frame(width: 72, height: 34)
                UnevenRoundedRectangle(topLeadingRadius: 0, bottomLeadingRadius: 9, bottomTrailingRadius: 9, topTrailingRadius: 0)
                    .fill(Color.black)
                    .frame(width: 60, height: 24)
                    .overlay(alignment: .bottom) {
                        Circle().fill(NotchVaultTheme.cyan).frame(width: 5, height: 5).padding(.bottom, 4)
                    }
            }
        case .origamiUnfold:
            VStack(spacing: 2) {
                Capsule().fill(Color.black).frame(width: 48, height: 5)
                RoundedRectangle(cornerRadius: 5, style: .continuous)
                    .fill(LinearGradient(colors: [NotchVaultTheme.indigo.opacity(0.85), NotchVaultTheme.blue.opacity(0.65)], startPoint: .top, endPoint: .bottom))
                    .frame(width: 60, height: 24)
                    .rotation3DEffect(.degrees(38), axis: (x: 1, y: 0, z: 0), anchor: .top, perspective: 0.6)
            }
        case .curtainReveal:
            VStack(spacing: 2.5) {
                Rectangle().fill(Color.black).frame(width: 66, height: 5)
                RoundedRectangle(cornerRadius: 3).fill(NotchVaultTheme.blue.opacity(0.35)).frame(width: 60, height: 7)
                RoundedRectangle(cornerRadius: 3).fill(NotchVaultTheme.blue.opacity(0.60)).frame(width: 60, height: 7)
                RoundedRectangle(cornerRadius: 3).fill(NotchVaultTheme.blue.opacity(0.88)).frame(width: 60, height: 7)
            }
        case .snappyCrisp:
            HStack(spacing: 5) {
                Image(systemName: "bolt.fill")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(NotchVaultTheme.amber)
                UnevenRoundedRectangle(topLeadingRadius: 0, bottomLeadingRadius: 7, bottomTrailingRadius: 7, topTrailingRadius: 0)
                    .fill(Color.black)
                    .frame(width: 54, height: 22)
                    .overlay(alignment: .bottom) {
                        Capsule().fill(NotchVaultTheme.amber).frame(width: 30, height: 2).padding(.bottom, 4)
                    }
            }
        }
    }

    private func triggerDeletePreview() {
        deletePreviewTask?.cancel()
        isPreviewingDelete = false
        let style = store.settings.deleteAnimationStyle
        let delayNS: UInt64 = {
            switch style {
            case .none: return 260_000_000
            case .fadeOut: return 420_000_000
            case .particleVanish: return store.settings.reduceMotionOverride ? 420_000_000 : 1_050_000_000
            }
        }()
        deletePreviewTask = Task { @MainActor in
            await Task.yield()
            guard !Task.isCancelled else { return }
            switch style {
            case .none:
                isPreviewingDelete = true
            case .fadeOut:
                withAnimation(.easeOut(duration: 0.16)) {
                    isPreviewingDelete = true
                }
            case .particleVanish:
                withAnimation(store.settings.reduceMotionOverride ? .easeOut(duration: 0.16) : NotchVaultMotion.vanish) {
                    isPreviewingDelete = true
                }
            }
            try? await Task.sleep(nanoseconds: delayNS)
            guard !Task.isCancelled else { return }
            isPreviewingDelete = false
        }
    }

    private func deleteAnimationStyleCard(_ style: DeleteAnimationStyle) -> some View {
        let isSelected = store.settings.deleteAnimationStyle == style
        return Button {
            store.updateSettings { $0.deleteAnimationStyle = style }
            triggerDeletePreview()
        } label: {
            VStack(alignment: .leading, spacing: 8) {
                ZStack {
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(isLight ? Color(hex: "#F1F5FB") : Color(hex: "#090D16"))
                        .frame(height: 52)
                    deleteAnimationMiniPreview(style)
                }
                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                .overlay(alignment: .topTrailing) {
                    if isSelected {
                        Image(systemName: "checkmark.circle.fill")
                            .font(.system(size: 13))
                            .foregroundStyle(.white, NotchVaultTheme.blue)
                            .padding(5)
                    }
                }

                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 4.5) {
                        Image(systemName: style.systemImage)
                            .font(.system(size: 10.5, weight: .semibold))
                            .foregroundStyle(isSelected ? NotchVaultTheme.blue : .secondary)
                        Text(style.rawValue)
                            .font(.system(size: 11.5, weight: .semibold))
                            .foregroundStyle(.primary)
                            .lineLimit(1)
                    }
                    Text(style.subtitle)
                        .font(.system(size: 9.5))
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(9)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .background(
                RoundedRectangle(cornerRadius: 11, style: .continuous)
                    .fill(isSelected ? (isLight ? Color.white : NotchVaultTheme.blue.opacity(0.14)) : recessedFill)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 11, style: .continuous)
                    .strokeBorder(isSelected ? NotchVaultTheme.blue : cardBorder.opacity(0.8), lineWidth: isSelected ? 1.5 : 0.7)
            )
            .shadow(color: isSelected ? NotchVaultTheme.blue.opacity(isLight ? 0.14 : 0.25) : .clear, radius: 6, y: 2)
        }
        .buttonStyle(.plain)
    }

    @ViewBuilder
    private func deleteAnimationMiniPreview(_ style: DeleteAnimationStyle) -> some View {
        switch style {
        case .none:
            ZStack {
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .strokeBorder(Color.secondary.opacity(0.35), style: StrokeStyle(lineWidth: 1, dash: [3, 2]))
                    .frame(width: 68, height: 24)
                Image(systemName: "circle.slash")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(Color.secondary.opacity(0.75))
            }
        case .fadeOut:
            HStack(spacing: 4) {
                RoundedRectangle(cornerRadius: 5, style: .continuous)
                    .fill(NotchVaultTheme.coral.opacity(0.85))
                    .frame(width: 24, height: 20)
                RoundedRectangle(cornerRadius: 5, style: .continuous)
                    .fill(NotchVaultTheme.coral.opacity(0.45))
                    .frame(width: 24, height: 20)
                RoundedRectangle(cornerRadius: 5, style: .continuous)
                    .fill(NotchVaultTheme.coral.opacity(0.18))
                    .frame(width: 24, height: 20)
            }
        case .particleVanish:
            HStack(spacing: 4) {
                RoundedRectangle(cornerRadius: 5, style: .continuous)
                    .fill(isLight ? Color(hex: "#0F172A").opacity(0.80) : Color(hex: "#FCD34D").opacity(0.85))
                    .frame(width: 34, height: 22)
                VStack(spacing: 3) {
                    HStack(spacing: 4) {
                        Circle().fill(isLight ? NotchVaultTheme.blue : Color(hex: "#F59E0B")).frame(width: 4, height: 4)
                        Circle().fill(isLight ? NotchVaultTheme.indigo : Color(hex: "#FEF08A")).frame(width: 2.5, height: 2.5)
                    }
                    HStack(spacing: 5) {
                        Circle().fill(isLight ? Color(hex: "#1E293B") : Color(hex: "#FCD34D")).frame(width: 3, height: 3)
                        Circle().fill(isLight ? NotchVaultTheme.blue.opacity(0.6) : Color(hex: "#D97706")).frame(width: 3.5, height: 3.5)
                    }
                    HStack(spacing: 3) {
                        Circle().fill(isLight ? Color(hex: "#475569") : Color(hex: "#FFFBEB")).frame(width: 2.5, height: 2.5)
                        Circle().fill(isLight ? NotchVaultTheme.indigo.opacity(0.5) : Color(hex: "#F59E0B")).frame(width: 2, height: 2)
                    }
                }
            }
        }
    }

    private func actionTint(for action: NotchQuickAction) -> Color {
        switch action {
        case .copy: return .secondary
        case .pin: return NotchVaultTheme.blue
        case .smartTitle: return NotchVaultTheme.violet
        case .polish: return NotchVaultTheme.violet
        case .delete: return NotchVaultTheme.coral
        case .moveToVault: return NotchVaultTheme.mint
        case .open: return .secondary
        }
    }

    private func friendlyAppName(from bundleID: String) -> String {
        let lower = bundleID.lowercased()
        if lower.contains("1password") || lower.contains("onepassword") { return "1Password" }
        if lower.contains("bitwarden") { return "Bitwarden" }
        if lower.contains("keychain") { return "Keychain Access" }
        if lower.contains("dashlane") { return "Dashlane" }
        if lower.contains("lastpass") { return "LastPass" }
        return bundleID.split(separator: ".").last.map(String.init)?.capitalized ?? bundleID
    }

    private static let byteFormatter: ByteCountFormatter = {
        let formatter = ByteCountFormatter()
        formatter.countStyle = .file
        formatter.includesUnit = true
        return formatter
    }()

    private static func formatByteCount(_ bytes: Int64) -> String {
        byteFormatter.string(fromByteCount: bytes)
    }
}

// MARK: - Ruler Slider with Stepper Readout Box
private struct NotchRulerSlider: View {
    let label: String
    let value: Double
    let range: ClosedRange<Double>
    let isLight: Bool
    let cardBackground: Color
    let cardBorder: Color
    let onChange: (Double) -> Void

    private let thumbWidth: CGFloat = 9
    private let tickCount: Int = 40

    private var normalizedValue: CGFloat {
        let span = range.upperBound - range.lowerBound
        guard span > 0 else { return 0 }
        return CGFloat(min(1, max(0, (value - range.lowerBound) / span)))
    }

    private func clamped(_ raw: Double) -> Double {
        min(range.upperBound, max(range.lowerBound, raw))
    }

    private func snappedStep() -> Double {
        NSEvent.modifierFlags.contains(.shift) ? 1 : 4
    }

    var body: some View {
        HStack(alignment: .center, spacing: 14) {
            Text(label)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(.primary)
                .frame(width: 52, alignment: .leading)

            VStack(spacing: 3) {
                GeometryReader { geo in
                    let usableWidth = max(1, geo.size.width - thumbWidth)
                    let thumbCenterX = (thumbWidth / 2) + (usableWidth * normalizedValue)

                    ZStack(alignment: .leading) {
                        // Subtle ruler ticks behind/along the slider track
                        HStack(spacing: 0) {
                            ForEach(0...tickCount, id: \.self) { index in
                                let isMajor = index.isMultiple(of: 5)
                                Rectangle()
                                    .fill(Color.primary.opacity(isLight ? (isMajor ? 0.22 : 0.11) : (isMajor ? 0.28 : 0.14)))
                                    .frame(width: 1, height: isMajor ? 12 : 6.5)
                                if index < tickCount {
                                    Spacer(minLength: 0)
                                }
                            }
                        }
                        .padding(.horizontal, thumbWidth / 2)

                        // Inactive track
                        Capsule()
                            .fill(isLight ? Color(hex: "#CBD5E1").opacity(0.65) : Color.white.opacity(0.14))
                            .frame(height: 5)
                            .padding(.horizontal, thumbWidth / 2)

                        // Active royal-blue fill track
                        Capsule()
                            .fill(NotchVaultTheme.blue)
                            .frame(width: max(5, thumbCenterX - (thumbWidth / 2)), height: 5)
                            .offset(x: thumbWidth / 2)

                        // Tall rounded-pill royal-blue thumb
                        Capsule()
                            .fill(NotchVaultTheme.blue)
                            .frame(width: thumbWidth, height: 19)
                            .overlay(
                                Capsule()
                                    .strokeBorder(Color.white.opacity(isLight ? 0.65 : 0.35), lineWidth: 0.7)
                            )
                            .shadow(color: NotchVaultTheme.blue.opacity(0.28), radius: 3, y: 1)
                            .offset(x: thumbCenterX - (thumbWidth / 2))
                    }
                    .frame(height: geo.size.height)
                    .contentShape(Rectangle())
                    .gesture(
                        DragGesture(minimumDistance: 0)
                            .onChanged { gesture in
                                let ratio = min(1, max(0, (gesture.location.x - thumbWidth / 2) / usableWidth))
                                let raw = range.lowerBound + Double(ratio) * (range.upperBound - range.lowerBound)
                                let step = snappedStep()
                                let snapped = clamped((raw / step).rounded() * step)
                                if abs(snapped - value) >= 0.5 {
                                    onChange(snapped)
                                }
                            }
                    )
                }
                .frame(height: 20)

                HStack {
                    Text("Hold Shift (⇧) for precise 1 pt adjustments")
                        .font(.system(size: 10))
                        .foregroundStyle(.secondary)
                    Spacer()
                    Text("\(Int(range.lowerBound))–\(Int(range.upperBound)) pt")
                        .font(.system(size: 10).monospacedDigit())
                        .foregroundStyle(.secondary)
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(label) dimension")
            .accessibilityValue("\(Int(value.rounded())) points")
            .accessibilityAdjustableAction { direction in
                let delta: Double = direction == .increment ? 4 : -4
                onChange(clamped(value + delta))
            }

            // Rounded value readout box with compact up/down stepper arrows
            HStack(spacing: 4) {
                Text("\(Int(value.rounded())) pt")
                    .font(.system(size: 12.5, weight: .medium).monospacedDigit())
                    .foregroundStyle(.primary)
                    .frame(maxWidth: .infinity, alignment: .leading)

                VStack(spacing: 1) {
                    Button {
                        onChange(clamped(value + snappedStep()))
                    } label: {
                        Image(systemName: "chevron.up")
                            .font(.system(size: 7.5, weight: .bold))
                            .foregroundStyle(.secondary)
                            .frame(width: 16, height: 11)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .help("Increase \(label.lowercased()) (hold Shift for 1 pt)")
                    .accessibilityLabel("Increase \(label.lowercased())")
                    .accessibilityHint("Increases \(label.lowercased()) by 4 points, or 1 point while holding Shift")

                    Button {
                        onChange(clamped(value - snappedStep()))
                    } label: {
                        Image(systemName: "chevron.down")
                            .font(.system(size: 7.5, weight: .bold))
                            .foregroundStyle(.secondary)
                            .frame(width: 16, height: 11)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .help("Decrease \(label.lowercased()) (hold Shift for 1 pt)")
                    .accessibilityLabel("Decrease \(label.lowercased())")
                    .accessibilityHint("Decreases \(label.lowercased()) by 4 points, or 1 point while holding Shift")
                }
            }
            .padding(.leading, 10)
            .padding(.trailing, 5)
            .frame(width: 84, height: 32)
            .background(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(cardBackground)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .strokeBorder(cardBorder, lineWidth: 0.75)
            )
            .shadow(color: Color.black.opacity(isLight ? 0.04 : 0.2), radius: 2, y: 1)
        }
    }
}

// MARK: - Native Pull-Down Select Dropdown for Settings
private struct SettingsDropdownButton: View {
    let selectedLabel: String
    let selectedValue: Int
    let options: [(label: String, value: Int)]
    let cardBackground: Color
    let cardBorder: Color
    let isLight: Bool
    let onSelect: (Int) -> Void

    @State private var anchorBox = SettingsDropdownAnchorBox()

    var body: some View {
        Button {
            presentMenu()
        } label: {
            HStack(spacing: 6) {
                Text(selectedLabel)
                    .font(.system(size: 11.5, weight: .semibold).monospacedDigit())
                    .foregroundStyle(selectedValue <= 0 ? (isLight ? Color(hex: "#047857") : Color(hex: "#6EE7B7")) : .primary)
                    .lineLimit(1)
                    .fixedSize()
                Image(systemName: "chevron.up.chevron.down")
                    .font(.system(size: 8.5, weight: .bold))
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 10)
            .frame(height: 28)
            .background(
                RoundedRectangle(cornerRadius: 7.5, style: .continuous)
                    .fill(cardBackground)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 7.5, style: .continuous)
                    .strokeBorder(cardBorder, lineWidth: 0.75)
            )
            .shadow(color: Color.black.opacity(isLight ? 0.04 : 0.2), radius: 2, y: 1)
            .contentShape(RoundedRectangle(cornerRadius: 7.5, style: .continuous))
        }
        .buttonStyle(.plain)
        .background(SettingsDropdownAnchorRepresentable(box: anchorBox))
    }

    private func presentMenu() {
        guard let anchorView = anchorBox.view else { return }
        let menu = NSMenu()
        menu.autoenablesItems = false
        for (index, option) in options.enumerated() {
            if option.value == 0 && index > 0 {
                menu.addItem(.separator())
            }
            let item = NSMenuItem(
                title: option.label,
                action: #selector(SettingsDropdownTarget.select(_:)),
                keyEquivalent: ""
            )
            let target = SettingsDropdownTarget {
                onSelect(option.value)
            }
            item.target = target
            item.representedObject = target
            item.state = option.value == selectedValue ? .on : .off
            menu.addItem(item)
        }
        menu.popUp(
            positioning: nil,
            at: NSPoint(x: 0, y: anchorView.bounds.height + 4),
            in: anchorView
        )
    }
}

private final class SettingsDropdownAnchorBox {
    weak var view: NSView?
}

private final class SettingsDropdownAnchorNSView: NSView {
    override var isFlipped: Bool { true }
}

private struct SettingsDropdownAnchorRepresentable: NSViewRepresentable {
    let box: SettingsDropdownAnchorBox

    func makeNSView(context: Context) -> NSView {
        let view = SettingsDropdownAnchorNSView()
        box.view = view
        return view
    }

    func updateNSView(_ nsView: NSView, context: Context) {
        box.view = nsView
    }
}

private final class SettingsDropdownTarget: NSObject {
    let handler: () -> Void
    init(handler: @escaping () -> Void) { self.handler = handler }
    @objc func select(_ sender: Any?) { handler() }
}

// MARK: - Custom On-Device Polish Language Dropdown
private struct PolishLanguageDropdown: View {
    @Binding var selection: TextPolishLanguage
    let suggestedLanguage: TextPolishLanguage
    let activeLanguage: TextPolishLanguage
    let isLight: Bool
    let cardBorder: Color

    @State private var isOpen = false
    @State private var isHovered = false
    @State private var hoveredOption: TextPolishLanguage?

    private var triggerFill: Color {
        if isLight {
            return isOpen || isHovered ? Color.white : Color.white.opacity(0.92)
        }
        return isOpen || isHovered ? Color.white.opacity(0.10) : Color.white.opacity(0.065)
    }

    private var triggerBorder: Color {
        if isOpen { return NotchVaultTheme.violet.opacity(0.72) }
        if isHovered { return isLight ? Color.black.opacity(0.18) : Color.white.opacity(0.22) }
        return cardBorder.opacity(0.95)
    }

    var body: some View {
        Button {
            isOpen.toggle()
        } label: {
            HStack(spacing: 7) {
                Image(systemName: selection == .system ? "sparkles" : "globe")
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundStyle(NotchVaultTheme.violet)

                Text(activeLanguage.rawValue)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(.primary)
                    .lineLimit(1)

                Text(activeLanguage.shortCode)
                    .font(.system(size: 9.5, weight: .semibold, design: .rounded))
                    .foregroundStyle(NotchVaultTheme.violet)
                    .padding(.horizontal, 5.5)
                    .padding(.vertical, 2)
                    .background(
                        Capsule(style: .continuous)
                            .fill(NotchVaultTheme.violet.opacity(isLight ? 0.10 : 0.18))
                    )

                Image(systemName: "chevron.up.chevron.down")
                    .font(.system(size: 9, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .padding(.leading, 1)
            }
            .padding(.horizontal, 10)
            .frame(height: 30)
            .background(
                RoundedRectangle(cornerRadius: 8.5, style: .continuous)
                    .fill(triggerFill)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 8.5, style: .continuous)
                    .strokeBorder(triggerBorder, lineWidth: isOpen ? 1.1 : 0.8)
            )
            .shadow(color: Color.black.opacity(isLight ? 0.04 : 0.18), radius: 2, y: 1)
            .fixedSize(horizontal: true, vertical: false)
            .contentShape(RoundedRectangle(cornerRadius: 8.5, style: .continuous))
        }
        .buttonStyle(.plain)
        .onHover { isHovered = $0 }
        .accessibilityLabel("Communication language, \(activeLanguage.rawValue)")
        .popover(isPresented: $isOpen, arrowEdge: .bottom) {
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 6) {
                    Image(systemName: "apple.intelligence")
                        .font(.system(size: 10.5, weight: .semibold))
                        .foregroundStyle(NotchVaultTheme.violet)
                    Text("Apple Intelligence Languages")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(.secondary)
                    Spacer()
                    Text("\(TextPolishLanguage.selectableLanguages.filter { !$0.isBestEffort }.count) + 2 beta")
                        .font(.system(size: 9.5, weight: .medium))
                        .foregroundStyle(.tertiary)
                }
                .padding(.horizontal, 12)
                .padding(.top, 10)
                .padding(.bottom, 8)

                Divider().opacity(isLight ? 0.65 : 0.4)

                ScrollView(showsIndicators: true) {
                    VStack(alignment: .leading, spacing: 2) {
                        sectionHeader("Suggested")
                        dropdownRow(
                            option: .system,
                            title: "System · \(suggestedLanguage.rawValue)",
                            code: suggestedLanguage.shortCode,
                            supported: AppleIntelligenceService.shared.isLanguageSupported(suggestedLanguage)
                        )

                        Divider()
                            .opacity(isLight ? 0.5 : 0.3)
                            .padding(.vertical, 4)
                            .padding(.horizontal, 8)

                        sectionHeader("English")
                        ForEach(TextPolishLanguage.englishLanguages) { lang in
                            dropdownRow(
                                option: lang,
                                title: lang.rawValue,
                                code: lang.shortCode,
                                supported: AppleIntelligenceService.shared.isLanguageSupported(lang),
                                isBestEffort: false
                            )
                        }

                        Divider()
                            .opacity(isLight ? 0.5 : 0.3)
                            .padding(.vertical, 4)
                            .padding(.horizontal, 8)

                        sectionHeader("Hindi & Hinglish")
                        ForEach(TextPolishLanguage.indianLanguages) { lang in
                            dropdownRow(
                                option: lang,
                                title: lang.rawValue,
                                code: lang.shortCode,
                                supported: AppleIntelligenceService.shared.isLanguageSupported(lang),
                                isBestEffort: true
                            )
                        }

                        Divider()
                            .opacity(isLight ? 0.5 : 0.3)
                            .padding(.vertical, 4)
                            .padding(.horizontal, 8)

                        sectionHeader("Popular Languages")
                        ForEach(TextPolishLanguage.globalLanguages) { lang in
                            dropdownRow(
                                option: lang,
                                title: lang.rawValue,
                                code: lang.shortCode,
                                supported: AppleIntelligenceService.shared.isLanguageSupported(lang),
                                isBestEffort: false
                            )
                        }
                    }
                    .padding(6)
                }
                .frame(maxHeight: 330)
            }
            .frame(width: 292)
            .background(isLight ? Color(hex: "#F8FAFC") : Color(hex: "#141924"))
        }
    }

    private func sectionHeader(_ text: String) -> some View {
        Text(text.uppercased())
            .font(.system(size: 9.5, weight: .semibold))
            .foregroundStyle(.tertiary)
            .tracking(0.4)
            .padding(.horizontal, 10)
            .padding(.top, 3)
            .padding(.bottom, 2)
    }

    private func dropdownRow(
        option: TextPolishLanguage,
        title: String,
        code: String,
        supported: Bool,
        isBestEffort: Bool = false
    ) -> some View {
        let isSelected = selection == option
        let isRowHovered = hoveredOption == option

        return Button {
            selection = option
            isOpen = false
        } label: {
            HStack(spacing: 8) {
                Image(systemName: isSelected ? "checkmark.circle.fill" : (supported ? "circle" : "exclamationmark.triangle"))
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundStyle(isSelected ? NotchVaultTheme.violet : (supported ? Color.secondary.opacity(0.45) : NotchVaultTheme.amber))
                    .frame(width: 15)

                Text(title)
                    .font(.system(size: 12, weight: isSelected ? .semibold : .regular))
                    .foregroundStyle(supported ? .primary : .secondary)
                    .lineLimit(1)

                if isBestEffort {
                    Text("Beta")
                        .font(.system(size: 8.5, weight: .semibold, design: .rounded))
                        .foregroundStyle(NotchVaultTheme.amber)
                        .padding(.horizontal, 4.5)
                        .padding(.vertical, 1)
                        .background(
                            Capsule(style: .continuous)
                                .fill(NotchVaultTheme.amber.opacity(isLight ? 0.12 : 0.18))
                        )
                }

                Spacer(minLength: 6)

                Text(code)
                    .font(.system(size: 9.5, weight: .semibold, design: .rounded))
                    .foregroundStyle(isSelected ? NotchVaultTheme.violet : .secondary)
                    .padding(.horizontal, 5.5)
                    .padding(.vertical, 1.5)
                    .background(
                        Capsule(style: .continuous)
                            .fill(
                                isSelected
                                    ? NotchVaultTheme.violet.opacity(isLight ? 0.12 : 0.22)
                                    : (isLight ? Color.black.opacity(0.05) : Color.white.opacity(0.07))
                            )
                    )
            }
            .padding(.horizontal, 9)
            .padding(.vertical, 6)
            .background(
                RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .fill(
                        isSelected
                            ? NotchVaultTheme.violet.opacity(isLight ? 0.09 : 0.16)
                            : (isRowHovered ? (isLight ? Color.black.opacity(0.045) : Color.white.opacity(0.07)) : Color.clear)
                    )
            )
            .contentShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
        }
        .buttonStyle(.plain)
        .disabled(!supported)
        .opacity(supported ? 1.0 : 0.55)
        .onHover { hovering in
            hoveredOption = hovering ? option : (hoveredOption == option ? nil : hoveredOption)
        }
    }
}

// MARK: - Swift 6–Safe Global Shortcut Recorder Monitor
private enum ShortcutRecorderTarget: Equatable {
    case quickPopup
    case workspace
    case polishText
}

private final class LocalEventMonitorBox: @unchecked Sendable {
    let token: Any
    init(_ token: Any) { self.token = token }
}

@MainActor
private final class ShortcutRecorderController: ObservableObject {
    @Published private(set) var recordingTarget: ShortcutRecorderTarget?
    @Published private(set) var validationHint: String?

    nonisolated(unsafe) private var monitorBox: LocalEventMonitorBox?
    private var onCapture: ((ShortcutBinding) -> Void)?

    deinit {
        guard let box = monitorBox else { return }
        monitorBox = nil
        if Thread.isMainThread {
            NSEvent.removeMonitor(box.token)
        } else {
            DispatchQueue.main.async {
                NSEvent.removeMonitor(box.token)
            }
        }
    }

    func toggleRecording(for target: ShortcutRecorderTarget, onCapture: @escaping (ShortcutBinding) -> Void) {
        if recordingTarget == target {
            stop()
            return
        }
        start(target: target, onCapture: onCapture)
    }

    func start(target: ShortcutRecorderTarget, onCapture: @escaping (ShortcutBinding) -> Void) {
        stop()
        recordingTarget = target
        validationHint = nil
        self.onCapture = onCapture

        let controller = self
        if let token = NSEvent.addLocalMonitorForEvents(matching: .keyDown, handler: { event in
            guard Thread.isMainThread else { return event }
            let keyCode = UInt32(event.keyCode)
            let flagsRaw = event.modifierFlags.intersection(.deviceIndependentFlagsMask).rawValue
            let chars = event.charactersIgnoringModifiers
            let consume = MainActor.assumeIsolated { [weak controller] () -> Bool in
                guard let controller else { return false }
                return controller.handleKeyDown(
                    keyCode: keyCode,
                    flagsRawValue: flagsRaw,
                    charactersIgnoringModifiers: chars
                )
            }
            return consume ? nil : event
        }) {
            monitorBox = LocalEventMonitorBox(token)
        }
    }

    func stop() {
        if let box = monitorBox {
            NSEvent.removeMonitor(box.token)
            monitorBox = nil
        }
        recordingTarget = nil
        validationHint = nil
        onCapture = nil
    }

    private func handleKeyDown(
        keyCode: UInt32,
        flagsRawValue: UInt,
        charactersIgnoringModifiers: String?
    ) -> Bool {
        guard recordingTarget != nil else { return false }

        // Ignore modifier-only key codes defensively.
        if Self.modifierKeyCodes.contains(keyCode) {
            return false
        }

        let flags = NSEvent.ModifierFlags(rawValue: flagsRawValue)
        let hasControl = flags.contains(.control)
        let hasOption = flags.contains(.option)
        let hasCommand = flags.contains(.command)
        let hasShift = flags.contains(.shift)
        let hasPrimaryModifier = hasCommand || hasOption || hasControl

        // Escape without modifiers cancels recording cleanly.
        if keyCode == 53 && !hasPrimaryModifier && !hasShift {
            stop()
            return true
        }

        guard hasPrimaryModifier else {
            validationHint = "Include ⌘, ⌥, or ⌃"
            return true
        }

        guard let keyLabel = Self.keyLabel(for: keyCode, charactersIgnoringModifiers: charactersIgnoringModifiers) else {
            return true
        }

        var carbonModifiers: UInt32 = 0
        var display = ""
        if hasControl {
            carbonModifiers |= ShortcutBinding.controlMask
            display += "⌃"
        }
        if hasOption {
            carbonModifiers |= ShortcutBinding.optionMask
            display += "⌥"
        }
        if hasCommand {
            carbonModifiers |= ShortcutBinding.cmdMask
            display += "⌘"
        }
        if hasShift {
            carbonModifiers |= ShortcutBinding.shiftMask
            display += "⇧"
        }
        display += keyLabel

        let binding = ShortcutBinding(
            keyCode: keyCode,
            carbonModifiers: carbonModifiers,
            displayString: display
        )

        let callback = onCapture
        stop()
        callback?(binding)
        return true
    }

    private static let modifierKeyCodes: Set<UInt32> = [54, 55, 56, 57, 58, 59, 60, 61, 62, 63]

    private static let keyCodeNames: [UInt32: String] = [
        // Letters (ANSI virtual key codes)
        0: "A", 1: "S", 2: "D", 3: "F", 4: "H", 5: "G", 6: "Z", 7: "X", 8: "C", 9: "V",
        11: "B", 12: "Q", 13: "W", 14: "E", 15: "R", 16: "Y", 17: "T",
        31: "O", 32: "U", 34: "I", 35: "P",
        37: "L", 38: "J", 40: "K",
        45: "N", 46: "M",
        // Digits
        18: "1", 19: "2", 20: "3", 21: "4", 22: "6", 23: "5", 25: "9", 26: "7", 28: "8", 29: "0",
        // Punctuation
        24: "=", 27: "-", 30: "]", 33: "[", 39: "'", 41: ";", 42: "\\", 43: ",", 44: "/", 47: ".", 50: "`",
        // Special keys
        36: "↩", 48: "⇥", 49: "Space", 51: "⌫", 53: "⎋", 76: "⌤",
        115: "↖", 116: "⇞", 117: "⌦", 119: "↘", 121: "⇟",
        123: "←", 124: "→", 125: "↓", 126: "↑",
        // Function keys
        122: "F1", 120: "F2", 99: "F3", 118: "F4", 96: "F5", 97: "F6",
        98: "F7", 100: "F8", 101: "F9", 109: "F10", 103: "F11", 111: "F12",
        105: "F13", 107: "F14", 113: "F15", 106: "F16", 64: "F17", 79: "F18", 80: "F19", 90: "F20"
    ]

    private static func keyLabel(for keyCode: UInt32, charactersIgnoringModifiers: String?) -> String? {
        if let mapped = keyCodeNames[keyCode] {
            return mapped
        }
        guard let raw = charactersIgnoringModifiers?.trimmingCharacters(in: .whitespacesAndNewlines),
              !raw.isEmpty else {
            return nil
        }
        return raw.uppercased()
    }
}

/// Non-hit-testing AppKit anchor exposing the Notch Dimensions card's live window bounds
/// so outside-click dismissal can ignore clicks inside its own controls.
private final class NonHitTestingAnchorView: NSView {
    override func hitTest(_ point: NSPoint) -> NSView? { nil }
}

private struct NotchDimensionsCardAnchorView: NSViewRepresentable {
    let store: ClipboardStore

    final class Coordinator {
        weak var store: ClipboardStore?
        init(store: ClipboardStore) { self.store = store }
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(store: store)
    }

    func makeNSView(context: Context) -> NonHitTestingAnchorView {
        let view = NonHitTestingAnchorView()
        context.coordinator.store = store
        store.notchDimensionsAnchorView = view
        return view
    }

    func updateNSView(_ nsView: NonHitTestingAnchorView, context: Context) {
        context.coordinator.store = store
        if store.notchDimensionsAnchorView !== nsView {
            store.notchDimensionsAnchorView = nsView
        }
    }

    static func dismantleNSView(_ nsView: NonHitTestingAnchorView, coordinator: Coordinator) {
        if coordinator.store?.notchDimensionsAnchorView === nsView {
            coordinator.store?.notchDimensionsAnchorView = nil
        }
    }
}
