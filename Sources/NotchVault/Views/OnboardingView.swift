import SwiftUI
import NotchVaultCore

public struct OnboardingView: View {
    @ObservedObject var store: ClipboardStore
    var onFinish: () -> Void

    @State private var step: Int = 0
    @ObservedObject private var launchAtLogin = LaunchAtLoginManager.shared
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var colorScheme

    private let totalSteps = 4

    public init(store: ClipboardStore, onFinish: @escaping () -> Void) {
        self.store = store
        self.onFinish = onFinish
    }

    public var body: some View {
        VStack(spacing: 0) {
            // Animated step view
            Group {
                switch step {
                case 0:
                    welcomeStep
                case 1:
                    profileStep
                case 2:
                    lookAndNotchStep
                default:
                    privacyAndReadyStep
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .id(step)
            .transition(
                reduceMotion
                    ? .opacity
                    : .asymmetric(
                        insertion: .opacity.combined(with: .offset(x: 20)),
                        removal: .opacity.combined(with: .offset(x: -20))
                    )
            )

            Divider()

            // Footer navigation bar
            GlassGroup(spacing: 8) {
                HStack {
                    if step > 0 {
                        Button("Back") {
                            withAnimation(reduceMotion ? nil : NotchVaultMotion.crisp) {
                                step -= 1
                            }
                        }
                        .nativeGlassButton()
                        .controlSize(.small)
                    } else {
                        Button("Skip Setup") {
                            finish()
                        }
                        .nativeGlassButton()
                        .controlSize(.small)
                    }

                    Spacer()

                    HStack(spacing: 6) {
                        ForEach(0..<totalSteps, id: \.self) { index in
                            Capsule(style: .continuous)
                                .fill(step == index ? NotchVaultTheme.blue : Color.primary.opacity(0.18))
                                .frame(width: step == index ? 22 : 7, height: 7)
                                .animation(reduceMotion ? nil : NotchVaultMotion.pillSlide, value: step)
                                .onTapGesture {
                                    withAnimation(reduceMotion ? nil : NotchVaultMotion.crisp) {
                                        step = index
                                    }
                                }
                        }
                    }

                    Spacer()

                    if step < totalSteps - 1 {
                        Button("Continue") {
                            withAnimation(reduceMotion ? nil : NotchVaultMotion.crisp) {
                                step += 1
                            }
                        }
                        .nativeGlassProminentButton()
                        .controlSize(.small)
                    } else {
                        Button("Launch NotchVault") {
                            finish()
                        }
                        .nativeGlassProminentButton()
                        .controlSize(.small)
                    }
                }
            }
            .padding(.horizontal, 22)
            .padding(.vertical, 13)
            .background(Color.primary.opacity(0.02))
        }
        .background(NotchVaultTheme.canvas(isLight: colorScheme == .light))
        .frame(width: 620, height: 500)
    }

    // MARK: Step 1 — Welcome
    private var welcomeStep: some View {
        VStack(spacing: 20) {
            NotchVaultPrismBadge(size: 62)

            VStack(spacing: 6) {
                Text("Welcome to NotchVault")
                    .font(.system(size: 26, weight: .bold))
                Text("A fast, private clipboard manager built directly into your MacBook notch — tailored to how you work in 30 seconds.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: 420)
            }

            HStack(spacing: 12) {
                introPill(icon: "macbook.gen2", title: "Lives in Notch", subtitle: "Instant 1-click access", color: NotchVaultTheme.blue)
                introPill(icon: "apple.intelligence", title: "Smart Auto-Tag", subtitle: "On-device AI", color: NotchVaultTheme.violet)
                introPill(icon: "lock.shield.fill", title: "100% Local", subtitle: "Zero cloud uploads", color: NotchVaultTheme.mint)
            }
            .frame(maxWidth: 480)
        }
        .padding(32)
    }

    private func introPill(icon: String, title: String, subtitle: String, color: Color) -> some View {
        VStack(spacing: 6) {
            Image(systemName: icon)
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(color)
            Text(title)
                .font(.system(size: 12, weight: .semibold))
            Text(subtitle)
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 14)
        .background(Color.primary.opacity(0.04), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(Color.primary.opacity(0.07), lineWidth: 0.6))
    }

    // MARK: Step 2 — Choose Profile (First-Time Configuration)
    private var profileStep: some View {
        VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 3) {
                Text("How will you use NotchVault?")
                    .font(.title2.weight(.bold))
                Text("Pick your starting recommendation — you can enable categories from any profile anytime.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }

            LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
                ForEach(UserProfile.allCases) { profile in
                    let selected = store.activeProfile == profile
                    Button {
                        withAnimation(reduceMotion ? nil : NotchVaultMotion.crisp) {
                            store.switchProfile(to: profile, replaceWithRecommendations: true)
                        }
                    } label: {
                        HStack(spacing: 12) {
                            Image(systemName: profile.systemImage)
                                .font(.system(size: 16, weight: .semibold))
                                .foregroundStyle(selected ? .white : NotchVaultTheme.blue)
                                .frame(width: 34, height: 34)
                                .background(
                                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                                        .fill(selected ? NotchVaultTheme.blue : NotchVaultTheme.blue.opacity(0.14))
                                )
                            VStack(alignment: .leading, spacing: 2) {
                                HStack {
                                    Text(profile.rawValue)
                                        .font(.subheadline.weight(.semibold))
                                        .foregroundStyle(.primary)
                                    Spacer()
                                    if selected {
                                        Image(systemName: "checkmark.circle.fill")
                                            .font(.system(size: 13))
                                            .foregroundStyle(NotchVaultTheme.blue)
                                    }
                                }
                                Text(profile.subtitle)
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                                    .lineLimit(2)
                                    .multilineTextAlignment(.leading)
                            }
                        }
                        .padding(12)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .fill(selected ? NotchVaultTheme.blue.opacity(0.10) : Color.primary.opacity(0.04))
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .strokeBorder(selected ? NotchVaultTheme.blue : Color.primary.opacity(0.08), lineWidth: selected ? 1.4 : 0.7)
                        )
                    }
                    .buttonStyle(.plain)
                }
            }

            // Live preview of collections included in the selected profile
            VStack(alignment: .leading, spacing: 6) {
                Text("Recommended Starter Collections")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) {
                        ForEach(store.activeProfile.defaultCollections) { col in
                            HStack(spacing: 4) {
                                Image(systemName: col.icon)
                                    .font(.system(size: 9.5))
                                    .foregroundStyle(Color(hex: col.colorHex))
                                Text(col.name)
                                    .font(.system(size: 11, weight: .medium))
                            }
                            .padding(.horizontal, 9)
                            .padding(.vertical, 4.5)
                            .background(Color.primary.opacity(0.06), in: Capsule())
                        }
                    }
                }
            }
            .padding(.top, 2)
        }
        .padding(32)
    }

    // MARK: Step 3 — Appearance & Notch Size (Interactive!)
    private var lookAndNotchStep: some View {
        VStack(alignment: .leading, spacing: 18) {
            VStack(alignment: .leading, spacing: 3) {
                Text("Appearance & Notch Size")
                    .font(.title2.weight(.bold))
                Text("Try out light or dark mode and pick how big your notch shelf opens.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }

            // Interactive Appearance Picker
            HStack(spacing: 12) {
                Text("Appearance")
                    .font(.callout.weight(.medium))
                Spacer()
                ForEach(AppearanceMode.allCases) { mode in
                    let isSelected = store.settings.appearanceMode == mode
                    Button {
                        store.updateSettings { $0.appearanceMode = mode }
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: mode.systemImage)
                                .font(.system(size: 11))
                            Text(mode.rawValue)
                                .font(.system(size: 12, weight: isSelected ? .semibold : .medium))
                        }
                        .foregroundStyle(isSelected ? .white : .primary)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(Capsule().fill(isSelected ? NotchVaultTheme.blue : Color.primary.opacity(0.07)))
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(12)
            .background(Color.primary.opacity(0.04), in: RoundedRectangle(cornerRadius: 12))

            // 5 Interactive Notch Presets
            VStack(alignment: .leading, spacing: 8) {
                Text("Notch Shelf Preset")
                    .font(.callout.weight(.medium))
                HStack(spacing: 8) {
                    onboardingPreset("Mini", w: 400, h: 240, ratio: 0.42)
                    onboardingPreset("Compact", w: 436, h: 280, ratio: 0.50)
                    onboardingPreset("Standard", w: 468, h: 316, ratio: 0.58)
                    onboardingPreset("Large", w: 540, h: 380, ratio: 0.68)
                    onboardingPreset("Wide", w: 620, h: 440, ratio: 0.80)
                }
            }
            .padding(12)
            .background(Color.primary.opacity(0.04), in: RoundedRectangle(cornerRadius: 12))

            // Hover toggle
            Toggle(isOn: Binding(
                get: { store.settings.expandNotchOnHover },
                set: { val in store.updateSettings { $0.expandNotchOnHover = val } }
            )) {
                VStack(alignment: .leading, spacing: 1) {
                    Text("Expand notch on hover")
                        .font(.callout.weight(.medium))
                    Text("Off by default means you click the notch to open it.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .controlSize(.small)
            .padding(12)
            .background(Color.primary.opacity(0.04), in: RoundedRectangle(cornerRadius: 12))
        }
        .padding(32)
    }

    private func onboardingPreset(_ title: String, w: Double, h: Double, ratio: CGFloat) -> some View {
        let isMatch = abs(store.settings.notchExpandedWidth - w) < 5 && abs(store.settings.notchExpandedHeight - h) < 5
        return Button {
            store.updateSettings {
                $0.notchExpandedWidth = w
                $0.notchExpandedHeight = h
            }
        } label: {
            VStack(spacing: 5) {
                RoundedRectangle(cornerRadius: 3)
                    .strokeBorder(isMatch ? Color.white : Color.primary.opacity(0.4), lineWidth: 1)
                    .frame(width: 30, height: 18)
                    .overlay(alignment: .top) {
                        RoundedRectangle(cornerRadius: 1.5)
                            .fill(isMatch ? Color.white : Color.primary.opacity(0.55))
                            .frame(width: 28 * ratio, height: 4)
                    }
                Text(title)
                    .font(.system(size: 10.5, weight: isMatch ? .semibold : .medium))
                    .foregroundStyle(isMatch ? .white : .primary)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 8)
            .background(RoundedRectangle(cornerRadius: 8).fill(isMatch ? NotchVaultTheme.blue : Color.primary.opacity(0.06)))
        }
        .buttonStyle(.plain)
    }

    // MARK: Step 4 — Privacy, Intelligence & Shortcuts
    private var privacyAndReadyStep: some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 3) {
                Text("Privacy & Shortcuts")
                    .font(.title2.weight(.bold))
                Text("Everything stays strictly on your Mac — you're ready to go.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }

            VStack(spacing: 8) {
                Toggle("Enable on-device Apple Intelligence auto-tagging", isOn: Binding(
                    get: { store.settings.enableAppleIntelligence },
                    set: { val in store.updateSettings { $0.enableAppleIntelligence = val } }
                ))
                .controlSize(.small)
                .padding(11)
                .background(Color.primary.opacity(0.04), in: RoundedRectangle(cornerRadius: 10))

                Toggle("Block detected secrets, API keys & passwords", isOn: Binding(
                    get: { store.settings.excludeSensitiveContent },
                    set: { val in store.updateSettings { $0.excludeSensitiveContent = val } }
                ))
                .controlSize(.small)
                .padding(11)
                .background(Color.primary.opacity(0.04), in: RoundedRectangle(cornerRadius: 10))

                if launchAtLogin.isBundledApp {
                    Toggle("Launch NotchVault at login (runs in background)", isOn: Binding(
                        get: { launchAtLogin.isEnabled },
                        set: { enabled in launchAtLogin.setEnabled(enabled) }
                    ))
                    .controlSize(.small)
                    .padding(11)
                    .background(Color.primary.opacity(0.04), in: RoundedRectangle(cornerRadius: 10))
                }

                HStack {
                    Text("Keep unpinned history for")
                        .font(.callout)
                    Spacer()
                    Stepper("\(store.settings.retentionDays) days", value: Binding(
                        get: { store.settings.retentionDays },
                        set: { val in store.updateSettings { $0.retentionDays = val } }
                    ), in: 1...365)
                }
                .padding(11)
                .background(Color.primary.opacity(0.04), in: RoundedRectangle(cornerRadius: 10))
            }

            VStack(spacing: 6) {
                shortcutRow(keys: "⌘⇧V", label: "Quick Search Popup (Global)")
                shortcutRow(keys: "⌘⇧Space", label: "Open Full Workspace (Global)")
                shortcutRow(keys: "Click Notch", label: "Expand Notch Shelf")
            }
            .padding(.top, 2)
        }
        .padding(32)
    }

    private func shortcutRow(keys: String, label: String) -> some View {
        HStack {
            Text(label)
                .font(.caption.weight(.medium))
            Spacer()
            Text(keys)
                .font(.caption2.monospaced().weight(.bold))
                .foregroundStyle(NotchVaultTheme.blue)
                .padding(.horizontal, 8)
                .padding(.vertical, 3)
                .background(NotchVaultTheme.blue.opacity(0.12), in: RoundedRectangle(cornerRadius: 5))
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 7)
        .background(Color.primary.opacity(0.04), in: RoundedRectangle(cornerRadius: 8))
    }

    private func finish() {
        store.updateSettings { $0.hasCompletedOnboarding = true }
        onFinish()
    }
}
