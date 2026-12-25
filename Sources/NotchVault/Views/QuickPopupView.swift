import SwiftUI
import NotchVaultCore

public struct QuickPopupView: View {
    @ObservedObject var store: ClipboardStore
    var onClose: () -> Void

    @FocusState private var searchFocused: Bool
    @Namespace private var filterNamespace
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var colorScheme

    public static let popupWidth: CGFloat = 760
    public static let popupHeight: CGFloat = 500

    public init(store: ClipboardStore, onClose: @escaping () -> Void) {
        self.store = store
        self.onClose = onClose
    }

    private var isLight: Bool {
        switch store.settings.appearanceMode {
        case .light: return true
        case .dark: return false
        case .system: return colorScheme == .light
        }
    }

    public var body: some View {
        VStack(spacing: 0) {
            // Liquid Glass Search Field
            HStack(spacing: 10) {
                NotchVaultPrismBadge(size: 22, pulseTrigger: store.lastCopiedPulse)
                TextField("Search clips, types (json, sql, jwt, file), or apps…", text: $store.searchQuery)
                    .textFieldStyle(.plain)
                    .font(.system(size: 14.5, weight: .regular))
                    .foregroundStyle(.primary)
                    .focused($searchFocused)

                if !store.searchQuery.isEmpty {
                    Button {
                        store.searchQuery = ""
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.system(size: 13))
                            .foregroundStyle(.secondary)
                    }
                    .buttonStyle(.plain)
                }

                keyCap("ESC")
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .glassInputField(cornerRadius: 12)
            .padding(.horizontal, 14)
            .padding(.top, 12)
            .padding(.bottom, 8)

            // Compact Liquid Glass Filter Chip Bar
            ScrollView(.horizontal, showsIndicators: false) {
                GlassGroup(spacing: 5) {
                    HStack(spacing: 5) {
                        ForEach(store.activeProfile.visibleFilterGroups) { group in
                            let isActive = store.activeFilterGroup == group
                            Button {
                                withAnimation(reduceMotion ? nil : NotchVaultMotion.pillSlide) {
                                    store.activeFilterGroup = group
                                }
                            } label: {
                                HStack(spacing: 4) {
                                    Image(systemName: group.systemImage)
                                        .font(.system(size: 9.5, weight: .semibold))
                                    Text(group.rawValue)
                                        .font(.system(size: 11, weight: isActive ? .semibold : .medium))
                                    Text("\(store.count(for: group))")
                                        .font(.system(size: 9.5, weight: .medium, design: .monospaced))
                                        .foregroundStyle(isActive ? NotchVaultTheme.blue : Color.secondary)
                                }
                                .foregroundStyle(isActive ? .primary : .secondary)
                                .padding(.horizontal, 9)
                                .padding(.vertical, 4)
                            }
                            .buttonStyle(.plain)
                            .nativeGlassChip(
                                isActive: isActive,
                                tint: NotchVaultTheme.blue,
                                morphID: isActive ? "quickActiveChip" : nil,
                                namespace: filterNamespace
                            )
                        }
                    }
                }
                .padding(.horizontal, 14)
                .padding(.bottom, 9)
            }

            Divider()

            // Split List + Recessed Code Preview
            if store.filteredItems.isEmpty {
                HeroEmptyStateView(
                    title: "No Matching Clips",
                    message: "Try searching by keyword, format (json, jwt, sql), or switch filter category.",
                    show3D: true,
                    actionTitle: "Clear Filters"
                ) {
                    store.searchQuery = ""
                    store.activeFilterGroup = .all
                }
            } else {
                HStack(spacing: 0) {
                    // Left list
                    ScrollViewReader { proxy in
                        ScrollView {
                            LazyVStack(spacing: 4) {
                                ForEach(store.filteredItems) { item in
                                    quickRow(item)
                                        .id(item.id)
                                        .vanishOnDelete(
                                            isDeleting: store.deletingItemIDs.contains(item.id),
                                            reduceMotion: reduceMotion || store.settings.reduceMotionOverride,
                                            accentColor: item.kind.badgeColor,
                                            seed: item.id.hashValue
                                        )
                                        .transition(.opacity)
                                }
                            }
                            .padding(10)
                        }
                        .onChange(of: store.selectedItemID) { _, newValue in
                            if let id = newValue {
                                withAnimation(.easeOut(duration: 0.14)) {
                                    proxy.scrollTo(id, anchor: .center)
                                }
                            }
                        }
                    }
                    .frame(width: 344)

                    Rectangle()
                        .fill(Color.white.opacity(0.09))
                        .frame(width: 0.7)

                    // Right live preview
                    if let selected = store.selectedItem {
                        miniPreview(selected)
                            .id(selected.id)
                            .vanishOnDelete(
                                isDeleting: store.deletingItemIDs.contains(selected.id),
                                reduceMotion: reduceMotion || store.settings.reduceMotionOverride,
                                subtle: true,
                                accentColor: selected.kind.badgeColor,
                                seed: selected.id.hashValue
                            )
                            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                    }
                }
            }

            Divider()

            // Crisp Footer Shortcut Bar
            HStack(spacing: 14) {
                hint("↵", "Copy")
                hint("⇧↵", "Transform")
                hint("↑↓", "Navigate")
                hint("⌘P", "Pin")
                hint("⌘⌫", "Delete")
                Spacer()
                Text("\(store.filteredItems.count) items")
                    .font(.system(size: 10.5, weight: .medium, design: .monospaced))
                    .foregroundStyle(.tertiary)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 9)
            .background(isLight ? Color.black.opacity(0.04) : Color.black.opacity(0.30))
        }
        .frame(width: Self.popupWidth, height: Self.popupHeight)
        .background(
            ZStack {
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .fill(.ultraThinMaterial)
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .fill(
                        isLight
                            ? LinearGradient(
                                colors: [Color.white.opacity(0.95), Color(hex: "#F2F6FC").opacity(0.96)],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                            : LinearGradient(
                                colors: [Color(hex: "#171D2B").opacity(0.95), Color(hex: "#0D111A").opacity(0.97)],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                    )
            }
        )
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .strokeBorder(
                    LinearGradient(
                        colors: [
                            Color.white.opacity(isLight ? 0.55 : 0.22),
                            Color.white.opacity(0.08),
                            Color.white.opacity(0.12)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 0.9
                )
        )
        .shadow(color: Color.black.opacity(isLight ? 0.24 : 0.65), radius: 36, x: 0, y: 18)
        .environment(\.colorScheme, isLight ? .light : .dark)
        .environment(\.locale, .autoupdatingCurrent)
        .onAppear {
            searchFocused = true
            if store.selectedItemID == nil {
                store.selectedItemID = store.filteredItems.first?.id
            }
        }
        .onKeyPress(.upArrow) {
            store.moveSelection(delta: -1)
            return .handled
        }
        .onKeyPress(.downArrow) {
            store.moveSelection(delta: 1)
            return .handled
        }
        .onKeyPress(phases: .down) { press in
            if press.key == .return {
                if let item = store.selectedItem {
                    if press.modifiers.contains(.shift), store.copyTransformed(item) {
                        onClose()
                        return .handled
                    }
                    store.copyItem(item)
                    onClose()
                }
                return .handled
            }
            if press.key == .escape {
                onClose()
                return .handled
            }
            if press.modifiers.contains(.command) && press.characters.lowercased() == "p" {
                if let item = store.selectedItem {
                    store.togglePin(item)
                }
                return .handled
            }
            if press.modifiers.contains(.command) && press.key == .delete {
                if let item = store.selectedItem {
                    store.deleteItem(item)
                }
                return .handled
            }
            return .ignored
        }
    }

    private func quickRow(_ item: ClipboardItem) -> some View {
        let isSelected = store.selectedItem?.id == item.id
        return HStack(spacing: 10) {
            if item.kind == .image, let img = store.loadImage(for: item) {
                Image(nsImage: img)
                    .resizable()
                    .scaledToFill()
                    .frame(width: 30, height: 30)
                    .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
            } else if item.kind == .hexColor, let c = ClipboardIntelligence.parseColor(item.content) {
                RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .fill(Color(hex: c.hex))
                    .frame(width: 30, height: 30)
                    .overlay(RoundedRectangle(cornerRadius: 7).strokeBorder(Color.white.opacity(0.28), lineWidth: 0.7))
            } else {
                Image(systemName: item.kind.systemImage)
                    .font(.system(size: 12.5, weight: .semibold))
                    .foregroundStyle(item.kind.badgeColor)
                    .frame(width: 30, height: 30)
                    .background(item.kind.badgeColor.opacity(isSelected ? 0.24 : 0.14), in: RoundedRectangle(cornerRadius: 7, style: .continuous))
            }

            VStack(alignment: .leading, spacing: 2.5) {
                HighlightedText(item.displayTitle, query: store.searchQuery)
                    .font(.system(size: 12, weight: isSelected ? .semibold : .medium, design: item.kind == .plainText || item.kind == .fileReference ? .default : .monospaced))
                    .foregroundStyle(.primary)
                    .lineLimit(1)

                HStack(spacing: 5) {
                    Text(item.kind.shortLabel)
                        .font(.system(size: 8.5, weight: .bold, design: .monospaced))
                        .foregroundStyle(item.kind.badgeColor)
                    if let app = item.sourceApp {
                        HStack(spacing: 3) {
                            Text("·")
                            if let sourceSymbol = ClipboardSourceResolver.symbolName(for: item) {
                                Image(systemName: sourceSymbol)
                                    .font(.system(size: 8.5, weight: .medium))
                                    .foregroundStyle(NotchVaultTheme.cyan)
                            }
                            Text(app)
                        }
                        .font(.system(size: 9.5))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                    }
                    Spacer(minLength: 4)
                    Text(item.relativeTimeLabel())
                        .font(.system(size: 9))
                        .foregroundStyle(.tertiary)
                        .lineLimit(1)
                }
            }

            if item.isPinned {
                Image(systemName: "pin.fill")
                    .font(.system(size: 9.5))
                    .foregroundStyle(Color.white.opacity(0.48))
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(isSelected ? NotchVaultTheme.blue.opacity(isLight ? 0.14 : 0.26) : Color.clear)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .strokeBorder(
                    isSelected ? NotchVaultTheme.blue.opacity(isLight ? 0.40 : 0.56) : Color.clear,
                    lineWidth: 0.8
                )
        )
        .contentShape(Rectangle())
        .onTapGesture(count: 2) {
            store.copyItem(item)
            onClose()
        }
        .onTapGesture {
            store.selectedItemID = item.id
        }
    }

    private func miniPreview(_ item: ClipboardItem) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            // Preview header with quick Pin & Delete buttons
            HStack(spacing: 8) {
                HStack(spacing: 5) {
                    Image(systemName: item.kind.systemImage)
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundStyle(item.kind.badgeColor)
                    Text(item.kind.rawValue)
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(.primary)
                }
                .padding(.horizontal, 9)
                .padding(.vertical, 4)
                .background(item.kind.badgeColor.opacity(0.16), in: Capsule())

                if let app = item.sourceApp {
                    HStack(spacing: 4) {
                        if let sourceSymbol = ClipboardSourceResolver.symbolName(for: item) {
                            Image(systemName: sourceSymbol)
                                .font(.system(size: 9.5, weight: .medium))
                                .foregroundStyle(NotchVaultTheme.cyan)
                        }
                        Text(app)
                    }
                    .font(.system(size: 10.5))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                }

                ForEach(item.allTags.prefix(2), id: \.self) { tag in
                    Text(tag)
                        .font(.system(size: 9, weight: .semibold))
                        .foregroundStyle(NotchVaultTheme.tagColor(for: tag))
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(NotchVaultTheme.tagColor(for: tag).opacity(0.15), in: Capsule())
                }

                Spacer()

                miniIconButton(
                    systemName: item.isPinned ? "pin.slash.fill" : "pin",
                    tint: item.isPinned ? NotchVaultTheme.amber : .secondary,
                    help: item.isPinned ? "Unpin (⌘P)" : "Pin (⌘P)"
                ) {
                    store.togglePin(item)
                }

                miniIconButton(
                    systemName: "trash",
                    tint: .secondary,
                    help: "Delete (⌘⌫)"
                ) {
                    store.deleteItem(item)
                }
            }

            // Recessed content box (cleanly clipped so nothing ever overflows!)
            Group {
                if item.kind == .image, let img = store.loadImage(for: item) {
                    Image(nsImage: img)
                        .resizable()
                        .scaledToFit()
                        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .padding(8)
                } else if item.kind == .hexColor, let c = ClipboardIntelligence.parseColor(item.content) {
                    VStack(spacing: 14) {
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .fill(Color(hex: c.hex))
                            .frame(height: 126)
                            .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(Color.white.opacity(0.24), lineWidth: 1))
                            .shadow(color: Color(hex: c.hex).opacity(0.32), radius: 10, y: 4)
                        VStack(alignment: .leading, spacing: 5) {
                            Text(c.hex).font(.title3.monospaced().bold()).foregroundStyle(.white)
                            Text(c.rgbString).font(.caption.monospaced()).foregroundStyle(Color.white.opacity(0.68))
                            Text(c.hslString).font(.caption.monospaced()).foregroundStyle(Color.white.opacity(0.68))
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        Spacer(minLength: 0)
                    }
                    .padding(14)
                } else if item.kind == .fileReference, let paths = item.filePaths {
                    ScrollView {
                        VStack(alignment: .leading, spacing: 6) {
                            ForEach(paths, id: \.self) { p in
                                HStack(spacing: 10) {
                                    Image(nsImage: NSWorkspace.shared.icon(forFile: p))
                                        .resizable()
                                        .frame(width: 24, height: 24)
                                    VStack(alignment: .leading, spacing: 1) {
                                        Text(URL(fileURLWithPath: p).lastPathComponent)
                                            .font(.system(size: 12, weight: .medium))
                                            .foregroundStyle(.white)
                                        Text(p)
                                            .font(.system(size: 9.5, design: .monospaced))
                                            .foregroundStyle(Color.white.opacity(0.45))
                                            .lineLimit(1)
                                    }
                                    Spacer()
                                }
                                .padding(8)
                                .background(Color.white.opacity(0.05), in: RoundedRectangle(cornerRadius: 8))
                            }
                        }
                        .padding(10)
                    }
                } else if item.isVaultSecret {
                    VStack(spacing: 8) {
                        Image(systemName: "lock.shield.fill")
                            .font(.system(size: 24))
                            .foregroundStyle(NotchVaultTheme.mint)
                        Text(item.maskedPreview ?? "••••••••••••")
                            .font(.system(size: 13, design: .monospaced))
                            .foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .padding(14)
                } else {
                    ScrollView {
                        SyntaxCodeView(
                            text: item.content,
                            kind: item.kind,
                            showLineNumbers: false,
                            wrapLines: true,
                            fontSize: 12
                        )
                        .padding(12)
                    }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(
                (isLight ? Color.black.opacity(0.05) : Color.black.opacity(0.36)),
                in: RoundedRectangle(cornerRadius: 12, style: .continuous)
            )
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .strokeBorder(Color.primary.opacity(0.08), lineWidth: 0.7)
            )

            // Compact Liquid Glass footer action buttons
            GlassGroup(spacing: 6) {
                HStack(spacing: 6) {
                    Button {
                        store.copyItem(item)
                        onClose()
                    } label: {
                        Label("Copy", systemImage: "doc.on.doc.fill")
                            .font(.system(size: 11, weight: .semibold))
                            .frame(maxWidth: .infinity)
                    }
                    .nativeGlassProminentButton()
                    .tint(NotchVaultTheme.blue)
                    .buttonBorderShape(.capsule)
                    .controlSize(.small)

                    if let transformTitle = transformLabel(for: item.kind) {
                        Button {
                            if store.copyTransformed(item) {
                                onClose()
                            }
                        } label: {
                            Label(transformTitle, systemImage: "wand.and.stars")
                                .font(.system(size: 11, weight: .medium))
                        }
                        .nativeGlassButton()
                        .buttonBorderShape(.capsule)
                        .controlSize(.small)
                    }
                }
            }
        }
        .padding(16)
    }

    private func transformLabel(for kind: ContentKind) -> String? {
        switch kind {
        case .json: return "Format"
        case .sql: return "Format"
        case .url: return "Clean"
        case .hexColor: return "RGB"
        case .jwt: return "Payload"
        case .timestamp: return "Date"
        default: return nil
        }
    }

    private func miniIconButton(systemName: String, tint: Color, help: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: 10.5, weight: .semibold))
                .foregroundStyle(tint)
                .frame(width: 20, height: 20)
        }
        .nativeGlassButton()
        .buttonBorderShape(.circle)
        .controlSize(.small)
        .help(help)
    }

    private func keyCap(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 9, weight: .bold, design: .monospaced))
            .foregroundStyle(.secondary)
            .padding(.horizontal, 5)
            .padding(.vertical, 2.5)
            .background(Color.primary.opacity(0.08), in: RoundedRectangle(cornerRadius: 4, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 4).strokeBorder(Color.primary.opacity(0.10), lineWidth: 0.5))
    }

    private func hint(_ key: String, _ label: String) -> some View {
        HStack(spacing: 4) {
            keyCap(key)
            Text(label)
                .font(.system(size: 10.5, weight: .medium))
                .foregroundStyle(.secondary)
        }
    }
}
