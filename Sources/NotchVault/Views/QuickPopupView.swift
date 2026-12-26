import AppKit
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

    private var shouldReduceMotion: Bool {
        reduceMotion || store.settings.reduceMotionOverride
    }

    private var visibleFilterChips: [(group: ContentFilterGroup, count: Int)] {
        store.activeProfile.visibleFilterGroups.compactMap { group in
            let count = store.matchingCount(for: group)
            guard group == .all || count > 0 || store.activeFilterGroup == group else {
                return nil
            }
            return (group, count)
        }
    }

    public var body: some View {
        let searchBorder = searchFocused
            ? NotchVaultTheme.blue.opacity(isLight ? 0.65 : 0.78)
            : (isLight ? Color.black.opacity(0.10) : Color.white.opacity(0.12))

        VStack(spacing: 0) {
            // Crisp Search Field
            HStack(spacing: 10) {
                NotchVaultPrismBadge(size: 22)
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
                            .font(.system(size: 13.5))
                            .foregroundStyle(.secondary)
                    }
                    .buttonStyle(.plain)
                    .help("Clear search")
                    .accessibilityLabel("Clear search")
                }

                keyCap("ESC")
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 9)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(isLight ? Color.white : Color.white.opacity(0.06))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .strokeBorder(searchBorder, lineWidth: searchFocused ? 1.2 : 0.8)
            )
            .shadow(
                color: searchFocused ? NotchVaultTheme.blue.opacity(isLight ? 0.12 : 0.22) : .clear,
                radius: 6,
                y: 1
            )
            .padding(.horizontal, 14)
            .padding(.top, 12)
            .padding(.bottom, 10)

            // Color-Coded Category Filter Bar (hides empty 0-count noise automatically)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    ForEach(visibleFilterChips, id: \.group.id) { entry in
                        QuickFilterChip(
                            group: entry.group,
                            count: entry.count,
                            isActive: store.activeFilterGroup == entry.group,
                            isLight: isLight,
                            tint: Self.groupColor(for: entry.group),
                            reduceMotion: shouldReduceMotion,
                            namespace: filterNamespace
                        ) {
                            withAnimation(shouldReduceMotion ? nil : NotchVaultMotion.pillSlide) {
                                store.activeFilterGroup = entry.group
                            }
                        }
                    }
                }
                .padding(.horizontal, 14)
                .padding(.bottom, 11)
            }

            Divider()
                .opacity(isLight ? 0.7 : 0.9)

            // Split List + Recessed Code Preview
            if store.filteredItems.isEmpty {
                HeroEmptyStateView(
                    title: "No Matching Clips",
                    message: "Try searching by keyword, format (json, jwt, sql), or switch filter category.",
                    icon: "magnifyingglass",
                    accentColor: NotchVaultTheme.blue,
                    actionTitle: "Clear Filters",
                    actionIcon: "xmark.circle"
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
                                            style: store.settings.deleteAnimationStyle,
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
                        .fill(isLight ? Color.black.opacity(0.08) : Color.white.opacity(0.09))
                        .frame(width: 0.75)

                    // Right live preview
                    if let selected = store.selectedItem {
                        miniPreview(selected)
                            .id(selected.id)
                            .vanishOnDelete(
                                isDeleting: store.deletingItemIDs.contains(selected.id),
                                style: store.settings.deleteAnimationStyle,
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
                Text("\(store.filteredItems.count) \(store.filteredItems.count == 1 ? "item" : "items")")
                    .font(.system(size: 10.5, weight: .medium, design: .monospaced))
                    .foregroundStyle(.tertiary)
                    .contentTransition(.numericText())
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

                QuickIconButton(
                    systemName: item.isPinned ? "pin.slash.fill" : "pin",
                    activeTint: NotchVaultTheme.amber,
                    isActive: item.isPinned,
                    isLight: isLight,
                    reduceMotion: shouldReduceMotion,
                    help: item.isPinned ? "Unpin (⌘P)" : "Pin (⌘P)"
                ) {
                    store.togglePin(item)
                }

                QuickIconButton(
                    systemName: "trash",
                    activeTint: NotchVaultTheme.coral,
                    isActive: false,
                    isLight: isLight,
                    reduceMotion: shouldReduceMotion,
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

            // Explicit Concept D Action Buttons (crisp contrast in Light & Dark)
            HStack(spacing: 8) {
                QuickPrimaryButton(
                    title: "Copy",
                    systemImage: "doc.on.doc.fill",
                    shortcut: "↵",
                    reduceMotion: shouldReduceMotion
                ) {
                    store.copyItem(item)
                    onClose()
                }

                if let transform = transformMeta(for: item.kind) {
                    QuickSecondaryButton(
                        title: transform.title,
                        systemImage: transform.icon,
                        shortcut: "⇧↵",
                        accent: item.kind.badgeColor,
                        isLight: isLight,
                        reduceMotion: shouldReduceMotion
                    ) {
                        if store.copyTransformed(item) {
                            onClose()
                        }
                    }
                }
            }
        }
        .padding(16)
    }

    private func transformMeta(for kind: ContentKind) -> (title: String, icon: String)? {
        switch kind {
        case .json: return ("Format", "text.alignleft")
        case .sql: return ("Format", "text.alignleft")
        case .url: return ("Clean", "link")
        case .hexColor: return ("RGB", "paintpalette")
        case .jwt: return ("Payload", "key.viewfinder")
        case .timestamp: return ("Date", "clock")
        default: return nil
        }
    }

    static func groupColor(for group: ContentFilterGroup) -> Color {
        switch group {
        case .all: return NotchVaultTheme.blue
        case .code: return NotchVaultTheme.indigo
        case .data: return NotchVaultTheme.mint
        case .web: return NotchVaultTheme.cyan
        case .media: return NotchVaultTheme.coral
        case .system: return NotchVaultTheme.amber
        }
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

// MARK: - Explicit Concept D Controls for Quick Popup

private struct QuickFilterChip: View {
    let group: ContentFilterGroup
    let count: Int
    let isActive: Bool
    let isLight: Bool
    let tint: Color
    let reduceMotion: Bool
    let namespace: Namespace.ID
    let action: () -> Void

    @State private var isHovered = false
    @State private var didPushCursor = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                Image(systemName: group.systemImage)
                    .font(.system(size: 10.5, weight: .semibold))
                    .foregroundStyle(isActive ? .white : tint)

                Text(group.rawValue)
                    .font(.system(size: 11.5, weight: isActive ? .semibold : .medium))
                    .foregroundStyle(isActive ? .white : (isHovered ? .primary : .secondary))

                Text("\(count)")
                    .font(.system(size: 9.5, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(isActive ? .white : (isHovered ? tint : .secondary))
                    .padding(.horizontal, 5.5)
                    .padding(.vertical, 1.5)
                    .background(
                        Capsule(style: .continuous)
                            .fill(
                                isActive
                                    ? Color.white.opacity(0.22)
                                    : (isLight ? Color.black.opacity(0.06) : Color.white.opacity(0.08))
                            )
                    )
                    .contentTransition(.numericText())
            }
            .padding(.leading, 10)
            .padding(.trailing, 7)
            .frame(height: 28)
            .background {
                ZStack {
                    Capsule(style: .continuous)
                        .fill(
                            isHovered
                                ? tint.opacity(isLight ? 0.08 : 0.14)
                                : (isLight ? Color.black.opacity(0.04) : Color.white.opacity(0.055))
                        )
                    if isActive {
                        Capsule(style: .continuous)
                            .fill(tint)
                            .matchedGeometryEffect(id: "quickActiveCategory", in: namespace)
                            .shadow(color: tint.opacity(isLight ? 0.28 : 0.42), radius: 6, y: 2)
                    }
                }
            }
            .overlay(
                Capsule(style: .continuous)
                    .strokeBorder(
                        isActive
                            ? Color.white.opacity(0.22)
                            : (isHovered ? tint.opacity(0.45) : (isLight ? Color.black.opacity(0.09) : Color.white.opacity(0.11))),
                        lineWidth: 0.75
                    )
            )
            .contentShape(Capsule())
        }
        .buttonStyle(QuickPressStyle(reduceMotion: reduceMotion))
        .onHover { hovering in
            withAnimation(reduceMotion ? nil : .easeOut(duration: 0.14)) {
                isHovered = hovering
            }
            setPointerCursor(hovering)
        }
        .onDisappear {
            isHovered = false
            setPointerCursor(false)
        }
        .accessibilityLabel("\(group.rawValue), \(count) \(count == 1 ? "clip" : "clips")")
        .accessibilityAddTraits(isActive ? [.isSelected] : [])
    }

    private func setPointerCursor(_ active: Bool) {
        if active && !didPushCursor {
            NSCursor.pointingHand.push()
            didPushCursor = true
        } else if !active && didPushCursor {
            NSCursor.pop()
            didPushCursor = false
        }
    }
}

private struct QuickIconButton: View {
    let systemName: String
    let activeTint: Color
    let isActive: Bool
    let isLight: Bool
    let reduceMotion: Bool
    let help: String
    let action: () -> Void

    @State private var isHovered = false
    @State private var didPushCursor = false

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 8, style: .continuous)
        let tinted = isActive || isHovered
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(tinted ? activeTint : .secondary)
                .frame(width: 28, height: 28)
                .background(
                    shape.fill(
                        tinted
                            ? activeTint.opacity(isLight ? 0.12 : 0.20)
                            : (isLight ? Color.black.opacity(0.04) : Color.white.opacity(0.07))
                    )
                )
                .overlay(
                    shape.strokeBorder(
                        tinted
                            ? activeTint.opacity(isLight ? 0.42 : 0.52)
                            : (isLight ? Color.black.opacity(0.09) : Color.white.opacity(0.11)),
                        lineWidth: 0.75
                    )
                )
                .contentShape(shape)
        }
        .buttonStyle(QuickPressStyle(reduceMotion: reduceMotion))
        .onHover { hovering in
            withAnimation(reduceMotion ? nil : .easeOut(duration: 0.13)) {
                isHovered = hovering
            }
            setPointerCursor(hovering)
        }
        .onDisappear {
            isHovered = false
            setPointerCursor(false)
        }
        .help(help)
        .accessibilityLabel(help)
    }

    private func setPointerCursor(_ active: Bool) {
        if active && !didPushCursor {
            NSCursor.pointingHand.push()
            didPushCursor = true
        } else if !active && didPushCursor {
            NSCursor.pop()
            didPushCursor = false
        }
    }
}

private struct QuickPrimaryButton: View {
    let title: String
    let systemImage: String
    let shortcut: String
    let reduceMotion: Bool
    let action: () -> Void

    @State private var isHovered = false
    @State private var didPushCursor = false

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 10, style: .continuous)
        Button(action: action) {
            HStack(spacing: 7) {
                Image(systemName: systemImage)
                    .font(.system(size: 11.5, weight: .semibold))
                Text(title)
                    .font(.system(size: 12.5, weight: .semibold))
                Text(shortcut)
                    .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                    .foregroundStyle(Color.white.opacity(0.9))
                    .padding(.horizontal, 5.5)
                    .padding(.vertical, 2)
                    .background(Color.white.opacity(0.20), in: RoundedRectangle(cornerRadius: 5, style: .continuous))
            }
            .foregroundStyle(.white)
            .padding(.horizontal, 14)
            .frame(maxWidth: .infinity)
            .frame(height: 36)
            .background(
                shape.fill(isHovered ? Color(hex: "#1D4ED8") : NotchVaultTheme.blue)
            )
            .overlay(
                shape.strokeBorder(Color.white.opacity(0.18), lineWidth: 0.75)
            )
            .shadow(
                color: NotchVaultTheme.blue.opacity(isHovered ? 0.42 : 0.28),
                radius: isHovered ? 10 : 6,
                y: 2
            )
            .contentShape(shape)
        }
        .buttonStyle(QuickPressStyle(reduceMotion: reduceMotion))
        .onHover { hovering in
            withAnimation(reduceMotion ? nil : .easeOut(duration: 0.13)) {
                isHovered = hovering
            }
            setPointerCursor(hovering)
        }
        .onDisappear {
            isHovered = false
            setPointerCursor(false)
        }
    }

    private func setPointerCursor(_ active: Bool) {
        if active && !didPushCursor {
            NSCursor.pointingHand.push()
            didPushCursor = true
        } else if !active && didPushCursor {
            NSCursor.pop()
            didPushCursor = false
        }
    }
}

private struct QuickSecondaryButton: View {
    let title: String
    let systemImage: String
    let shortcut: String
    let accent: Color
    let isLight: Bool
    let reduceMotion: Bool
    let action: () -> Void

    @State private var isHovered = false
    @State private var didPushCursor = false

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 10, style: .continuous)
        Button(action: action) {
            HStack(spacing: 6) {
                Image(systemName: systemImage)
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundStyle(isHovered ? accent : .primary)
                Text(title)
                    .font(.system(size: 12.5, weight: .semibold))
                    .foregroundStyle(.primary)
                Text(shortcut)
                    .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 5)
                    .padding(.vertical, 2)
                    .background(Color.primary.opacity(0.07), in: RoundedRectangle(cornerRadius: 5, style: .continuous))
            }
            .padding(.horizontal, 13)
            .frame(height: 36)
            .background(
                shape.fill(
                    isHovered
                        ? accent.opacity(isLight ? 0.10 : 0.16)
                        : (isLight ? Color.white : Color.white.opacity(0.08))
                )
            )
            .overlay(
                shape.strokeBorder(
                    isHovered
                        ? accent.opacity(isLight ? 0.45 : 0.55)
                        : (isLight ? Color.black.opacity(0.11) : Color.white.opacity(0.14)),
                    lineWidth: 0.8
                )
            )
            .contentShape(shape)
        }
        .buttonStyle(QuickPressStyle(reduceMotion: reduceMotion))
        .onHover { hovering in
            withAnimation(reduceMotion ? nil : .easeOut(duration: 0.13)) {
                isHovered = hovering
            }
            setPointerCursor(hovering)
        }
        .onDisappear {
            isHovered = false
            setPointerCursor(false)
        }
    }

    private func setPointerCursor(_ active: Bool) {
        if active && !didPushCursor {
            NSCursor.pointingHand.push()
            didPushCursor = true
        } else if !active && didPushCursor {
            NSCursor.pop()
            didPushCursor = false
        }
    }
}

private struct QuickPressStyle: ButtonStyle {
    let reduceMotion: Bool

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.975 : 1.0)
            .animation(reduceMotion ? nil : .easeOut(duration: 0.10), value: configuration.isPressed)
    }
}
