import AppKit
import LocalAuthentication
import SwiftUI
import NotchVaultCore

public enum WorkspaceRoute: Hashable, Identifiable {
    case history
    case pinned
    case vault
    case collections
    case collection(UUID)
    case settings
    case about

    public var id: String {
        switch self {
        case .history: return "history"
        case .pinned: return "pinned"
        case .vault: return "vault"
        case .collections: return "collections"
        case .collection(let id): return "collection-\(id.uuidString)"
        case .settings: return "settings"
        case .about: return "about"
        }
    }
}

public struct WorkspaceView: View {
    @ObservedObject var store: ClipboardStore
    @State private var route: WorkspaceRoute? = .history
    @State private var showOnboardingSheet = false
    @State private var showNewSnippetSheet = false
    @State private var showNewCollectionSheet = false
    @State private var showAddSecretSheet = false
    @State private var revealedSecrets: [UUID: String] = [:]
    @State private var revealHideTasks: [UUID: Task<Void, Never>] = [:]
    @State private var selectedVaultID: UUID?
    @State private var isSelectMode = false
    @State private var selectedItemIDs: Set<UUID> = []
    @State private var lastClickedItemID: UUID?
    @State private var displayLimit = 100
    @FocusState private var listSearchFocused: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var colorScheme

    public init(store: ClipboardStore) {
        self.store = store
    }

    public var body: some View {
        NavigationSplitView {
            sidebar
                .navigationSplitViewColumnWidth(min: 205, ideal: 225, max: 260)
        } detail: {
            detailContent
                .navigationTitle(activeNavigationTitle)
                .navigationSubtitle(
                    store.settings.isMonitoringPaused ? "Monitoring paused" : ""
                )
                .toolbar {
                    toolbarContent
                }
                .overlay(alignment: .bottom) {
                    VStack(spacing: 8) {
                        if let error = store.lastError {
                            errorBanner(error)
                        }

                        if let toast = store.toastMessage {
                            HStack(spacing: 8) {
                                Image(systemName: "checkmark.circle.fill")
                                    .foregroundStyle(NotchVaultTheme.mint)
                                    .accessibilityHidden(true)
                                Text(toast)
                                    .font(.system(size: 12.5, weight: .medium))
                                    .foregroundStyle(.primary)
                            }
                            .padding(.horizontal, 16)
                            .padding(.vertical, 8)
                            .liquidGlassCapsule(interactive: false, highlighted: false)
                            .transition(.move(edge: .bottom).combined(with: .opacity))
                            .accessibilityElement(children: .combine)
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.bottom, (store.lastError != nil || store.toastMessage != nil) ? 16 : 0)
                }
        }
        .navigationSplitViewStyle(.balanced)
        .tint(NotchVaultTheme.blue)
        .environment(\.locale, .autoupdatingCurrent)
        .onKeyPress(phases: .down) { press in
            if press.modifiers.contains(.command) && (press.characters.lowercased() == "f" || press.characters.lowercased() == "k") {
                listSearchFocused = true
                return .handled
            }
            return .ignored
        }
        .animation(reduceMotion || store.settings.reduceMotionOverride ? nil : NotchVaultMotion.crisp, value: store.toastMessage)
        .animation(reduceMotion || store.settings.reduceMotionOverride ? nil : NotchVaultMotion.crisp, value: store.lastError)
        .frame(minWidth: 940, minHeight: 620)
        .onChange(of: route) { _, _ in
            selectedItemIDs.removeAll()
            isSelectMode = false
            lastClickedItemID = nil
            displayLimit = 100
        }
        .onChange(of: store.searchQuery) { _, _ in
            displayLimit = 100
        }
        .onAppear {
            if !store.settings.hasCompletedOnboarding {
                showOnboardingSheet = true
            }
            if store.requestedSettingsNavigation {
                route = .settings
                store.requestedSettingsNavigation = false
            }
            if store.requestedAboutNavigation {
                route = .about
                store.requestedAboutNavigation = false
            }
        }
        .onChange(of: store.requestedSettingsNavigation) { _, requested in
            if requested {
                route = .settings
                store.requestedSettingsNavigation = false
            }
        }
        .onChange(of: store.requestedAboutNavigation) { _, requested in
            if requested {
                route = .about
                store.requestedAboutNavigation = false
            }
        }
        .sheet(isPresented: $showOnboardingSheet) {
            OnboardingView(store: store) {
                showOnboardingSheet = false
            }
        }
        .sheet(isPresented: $showNewSnippetSheet) {
            SnippetEditorSheet(
                collections: store.visibleCollections,
                initialTitle: "",
                initialContent: ""
            ) { title, content, collectionID in
                store.saveSnippet(title: title, content: content, collectionID: collectionID)
            }
        }
        .sheet(isPresented: $showNewCollectionSheet) {
            CollectionCatalogSheet(store: store)
        }
        .sheet(isPresented: $showAddSecretSheet) {
            AddSecretSheet { title, secret, kindLabel in
                store.saveSecretToVault(plaintext: secret, title: title, reason: kindLabel)
            }
        }
    }

    // MARK: - Unified macOS Toolbar (Right-Aligned Corner Controls Only)
    @ToolbarContentBuilder
    private var toolbarContent: some ToolbarContent {
        #if compiler(>=6.2)
        if #available(macOS 26.0, *) {
            ToolbarSpacer(.flexible)
            ToolbarItem(placement: .primaryAction) {
                headerRightPills
            }
            .sharedBackgroundVisibility(.hidden)
        } else {
            ToolbarItemGroup(placement: .primaryAction) {
                headerRightPills
            }
        }
        #else
        ToolbarItemGroup(placement: .primaryAction) {
            headerRightPills
        }
        #endif
    }

    private var headerRightPills: some View {
        Button {
            if route == .vault {
                showAddSecretSheet = true
            } else {
                showNewSnippetSheet = true
            }
        } label: {
            HStack(spacing: 5) {
                Image(systemName: route == .vault ? "lock.fill" : "plus")
                    .font(.system(size: 10.5, weight: .semibold))
                    .foregroundStyle(route == .vault ? NotchVaultTheme.mint : .primary)
                Text(route == .vault ? "Add Secret" : "New Clip")
                    .font(.system(size: 11.5, weight: .medium))
            }
            .foregroundStyle(.primary)
            .padding(.horizontal, 12)
            .frame(height: 26)
        }
        .buttonStyle(.plain)
        .background(Color(nsColor: .controlBackgroundColor), in: Capsule(style: .continuous))
        .overlay(Capsule().strokeBorder(Color(nsColor: .separatorColor).opacity(0.6), lineWidth: 0.6))
        .help(route == .vault ? "Add Encrypted Secret" : "New Clip")
        .accessibilityLabel(route == .vault ? "Add Encrypted Secret" : "New Clip")
        .accessibilityHint(route == .vault ? "Opens the form to encrypt and save a secret to your Vault" : "Opens the editor to create a new clip or snippet")
        .fixedSize(horizontal: true, vertical: false)
    }

    private func errorBanner(_ message: String) -> some View {
        let isLight = colorScheme == .light
        return HStack(spacing: 9) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(NotchVaultTheme.coral)
                .accessibilityHidden(true)

            Text(message)
                .font(.system(size: 12.5, weight: .medium))
                .foregroundStyle(.primary)
                .lineLimit(3)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityLabel("Error: \(message)")

            Button {
                withAnimation(reduceMotion || store.settings.reduceMotionOverride ? nil : NotchVaultMotion.crisp) {
                    store.lastError = nil
                }
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 9.5, weight: .bold))
                    .foregroundStyle(.secondary)
                    .frame(width: 20, height: 20)
                    .background(Circle().fill(Color.primary.opacity(isLight ? 0.07 : 0.12)))
                    .contentShape(Circle())
            }
            .buttonStyle(.plain)
            .help("Dismiss error")
            .accessibilityLabel("Dismiss error")
        }
        .padding(.leading, 14)
        .padding(.trailing, 10)
        .padding(.vertical, 9)
        .frame(maxWidth: 520)
        .liquidGlass(cornerRadius: 14, interactive: false, highlighted: false, shadowRadius: 10, shadowY: 4)
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(NotchVaultTheme.coral.opacity(isLight ? 0.42 : 0.50), lineWidth: 1.0)
        )
        .shadow(color: NotchVaultTheme.coral.opacity(isLight ? 0.14 : 0.22), radius: 10, y: 4)
        .transition(.move(edge: .bottom).combined(with: .opacity))
        .accessibilityElement(children: .contain)
    }

    private var activeNavigationTitle: String {
        switch route ?? .history {
        case .history: return "All History"
        case .pinned: return "Pinned"
        case .vault: return "Vault"
        case .collections: return "Collections"
        case .collection(let id):
            return store.collections.first(where: { $0.id == id })?.name ?? "Collections"
        case .settings: return "Settings"
        case .about: return "About"
        }
    }

    // MARK: - Native macOS Sidebar (Rounded-Square Icons + Bottom-Pinned Settings)
    private var sidebar: some View {
        List(selection: $route) {
            Section("Library") {
                sidebarItemRow("All History", icon: "clock.fill", iconColor: NotchVaultTheme.cyan, count: store.workspaceItems.count, route: .history)
                sidebarItemRow("Pinned", icon: "pin.fill", iconColor: NotchVaultTheme.amber, count: store.workspacePinnedItems.count, route: .pinned)
                sidebarItemRow("Vault", icon: "lock.shield.fill", iconColor: NotchVaultTheme.mint, count: store.workspaceVaultItems.count, route: .vault)
            }

            Section {
                sidebarItemRow("All Collections", icon: "square.grid.2x2.fill", iconColor: NotchVaultTheme.indigo, count: store.nonEmptyVisibleCollections.count, route: .collections)
                ForEach(store.nonEmptyVisibleCollections) { col in
                    sidebarItemRow(col.name, icon: col.icon, iconColor: Color(hex: col.colorHex), count: store.itemCount(in: col), route: .collection(col.id))
                        .contextMenu {
                            Button("Remove from Collections", role: .destructive) {
                                store.deleteCollection(col)
                                if route == .collection(col.id) { route = .collections }
                            }
                        }
                }
            } header: {
                HStack {
                    Text("Collections")
                    Spacer()
                    Button {
                        showNewCollectionSheet = true
                    } label: {
                        Image(systemName: "plus")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundStyle(.secondary)
                    }
                    .buttonStyle(.plain)
                    .help("Add or manage collections from all categories")
                    .accessibilityLabel("Manage Collections")
                    .accessibilityHint("Add or remove smart collection categories")
                }
            }
        }
        .listStyle(.sidebar)
        .safeAreaInset(edge: .bottom, spacing: 0) {
            let appVersion = (Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String) ?? "1.1.0"
            VStack(spacing: 4) {
                Button {
                    route = .settings
                } label: {
                    HStack(spacing: 9) {
                        appleSettingsIconBadge("gearshape.fill", color: Color(hex: "#8E8E93"), size: 22)
                        Text("Settings")
                            .font(.system(size: 13, weight: route == .settings ? .semibold : .medium))
                        Spacer()
                    }
                    .foregroundStyle(route == .settings ? Color.white : Color.primary)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5.5)
                    .background(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .fill(route == .settings ? NotchVaultTheme.blue : Color.clear)
                    )
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Settings")
                .accessibilityAddTraits(route == .settings ? .isSelected : [])
                .padding(.horizontal, 10)

                Button {
                    route = .about
                } label: {
                    HStack(spacing: 9) {
                        NotchVaultPrismBadge(size: 22)
                        Text("About")
                            .font(.system(size: 13, weight: route == .about ? .semibold : .medium))
                        Spacer()
                    }
                    .foregroundStyle(route == .about ? Color.white : Color.primary)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5.5)
                    .background(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .fill(route == .about ? NotchVaultTheme.blue : Color.clear)
                    )
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("About NotchVault")
                .accessibilityAddTraits(route == .about ? .isSelected : [])
                .padding(.horizontal, 10)

                Divider()
                    .padding(.top, 4)

                VStack(spacing: 6) {
                    HStack(spacing: 8) {
                        Circle()
                            .fill(store.settings.isMonitoringPaused ? NotchVaultTheme.amber : NotchVaultTheme.mint)
                            .frame(width: 7, height: 7)
                        Text(store.settings.isMonitoringPaused ? "Paused" : "Monitoring")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(.primary.opacity(0.85))
                        Spacer(minLength: 8)
                        NotchVaultToggle(
                            isOn: Binding(
                                get: { !store.settings.isMonitoringPaused },
                                set: { active in store.updateSettings { $0.isMonitoringPaused = !active } }
                            ),
                            tint: NotchVaultTheme.mint,
                            isLight: colorScheme == .light,
                            compact: true
                        )
                        .accessibilityLabel("Clipboard Monitoring")
                        .accessibilityValue(store.settings.isMonitoringPaused ? "Paused" : "Active")
                    }

                    HStack {
                        Text("NotchVault")
                            .font(.system(size: 10, weight: .medium))
                            .foregroundStyle(.tertiary)
                        Spacer()
                        Text("v\(appVersion)")
                            .font(.system(size: 10, design: .monospaced))
                            .foregroundStyle(.tertiary)
                    }
                }
                .padding(.horizontal, 14)
                .padding(.top, 4)
                .padding(.bottom, 10)
            }
        }
    }

    private func sidebarItemRow(_ title: String, icon: String, iconColor: Color, count: Int, route: WorkspaceRoute) -> some View {
        HStack(spacing: 10) {
            appleSettingsIconBadge(icon, color: iconColor, size: 22)
            Text(title)
                .font(.system(size: 13))
                .lineLimit(1)
            Spacer()
            if count > 0 {
                Text("\(count)")
                    .font(.system(size: 10.5, weight: .semibold, design: .rounded))
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 6.5)
                    .padding(.vertical, 1.5)
                    .background(Capsule().fill(Color.primary.opacity(0.08)))
            }
        }
        .padding(.vertical, 3.5)
        .tag(route)
    }

    private func appleSettingsIconBadge(_ systemName: String, color: Color, size: CGFloat = 22) -> some View {
        let radius = size * 0.27
        return ZStack {
            RoundedRectangle(cornerRadius: radius, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [color.opacity(0.92), color],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
                .frame(width: size, height: size)
                .overlay(
                    RoundedRectangle(cornerRadius: radius, style: .continuous)
                        .strokeBorder(Color.white.opacity(0.24), lineWidth: 0.5)
                )
                .shadow(color: Color.black.opacity(0.12), radius: 1, y: 0.5)
            Image(systemName: systemName)
                .font(.system(size: size * 0.53, weight: .semibold))
                .foregroundStyle(.white)
        }
    }

    // MARK: - Detail Router
    @ViewBuilder
    private var detailContent: some View {
        switch route ?? .history {
        case .history:
            historySplitView(items: store.workspaceItems, title: "All History")
        case .pinned:
            historySplitView(items: store.workspacePinnedItems, title: "Pinned")
        case .vault:
            vaultView
        case .collections:
            collectionsGridView
        case .collection(let id):
            if let col = store.collections.first(where: { $0.id == id }) {
                historySplitView(items: store.items(in: col), title: col.name)
            } else {
                collectionsGridView
            }
        case .settings:
            SettingsView(
                store: store,
                onRerunOnboarding: { showOnboardingSheet = true }
            )
        case .about:
            AboutView(store: store)
        }
    }

    // MARK: - Redesigned Card List + Type-Aware Inspector (Matches Reference Mockup)
    private func historySplitView(items: [ClipboardItem], title: String) -> some View {
        let selectedItem = items.first(where: { $0.id == store.selectedItemID }) ?? items.first
        let previousItem: ClipboardItem? = {
            guard let selectedItem, let idx = items.firstIndex(where: { $0.id == selectedItem.id }), idx + 1 < items.count else {
                return nil
            }
            return items[idx + 1]
        }()
        let displayedItems = Array(items.prefix(displayLimit))
        let remainingCount = max(0, items.count - displayedItems.count)
        let selectedInView: [ClipboardItem] = selectedItemIDs.isEmpty
            ? []
            : items.filter { selectedItemIDs.contains($0.id) }
        let showCheckbox = isSelectMode || !selectedItemIDs.isEmpty
        let listAnim = (reduceMotion || store.settings.reduceMotionOverride) ? nil : NotchVaultMotion.crisp
        let isLight = colorScheme == .light

        return Group {
            if items.isEmpty {
                emptyHistoryState(for: title)
                    .background(NotchVaultTheme.canvas(isLight: isLight))
            } else {
                HSplitView {
            ZStack(alignment: .bottom) {
                VStack(spacing: 0) {
                    // Scoped search field ("Search within <Collection>… ⌘F")
                    HStack(spacing: 7) {
                        Image(systemName: "magnifyingglass")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(.secondary)
                            .accessibilityHidden(true)
                        TextField("Search within \(title)…", text: $store.searchQuery)
                            .textFieldStyle(.plain)
                            .font(.system(size: 12.5))
                            .focused($listSearchFocused)
                        if !store.searchQuery.isEmpty {
                            Button {
                                store.searchQuery = ""
                            } label: {
                                Image(systemName: "xmark.circle.fill")
                                    .font(.system(size: 11.5))
                                    .foregroundStyle(.secondary)
                            }
                            .buttonStyle(.plain)
                            .help("Clear search")
                            .accessibilityLabel("Clear search")
                        } else {
                            Text("⌘F")
                                .font(.system(size: 10, weight: .medium, design: .rounded))
                                .foregroundStyle(.tertiary)
                                .accessibilityHidden(true)
                        }
                    }
                    .padding(.horizontal, 11)
                    .padding(.vertical, 7)
                    .background(
                        RoundedRectangle(cornerRadius: 9, style: .continuous)
                            .fill(colorScheme == .light ? Color.white : Color.white.opacity(0.06))
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 9, style: .continuous)
                            .strokeBorder(Color.primary.opacity(colorScheme == .light ? 0.09 : 0.12), lineWidth: 0.7)
                    )
                    .padding(.horizontal, 12)
                    .padding(.top, 10)
                    .padding(.bottom, 8)

                    if !items.isEmpty || showCheckbox {
                        listSelectionSubHeader(
                            totalCount: items.count,
                            displayedCount: displayedItems.count,
                            items: items,
                            showCheckbox: showCheckbox,
                            hasSelectedInView: !selectedInView.isEmpty,
                            noun: "clip"
                        )
                    }

                    if items.isEmpty {
                        HeroEmptyStateView(
                            title: "No Clips Found",
                            message: "Copy text, links, images, or files — NotchVault organizes and tags them locally.",
                            actionTitle: store.searchQuery.isEmpty ? nil : "Clear Search"
                        ) {
                            store.searchQuery = ""
                        }
                    } else {
                        ScrollView {
                            LazyVStack(spacing: 4) {
                                ForEach(displayedItems) { item in
                                    let isSelected = selectedItem?.id == item.id
                                    let isChecked = selectedItemIDs.contains(item.id)
                                    let isHighlighted = showCheckbox ? isChecked : isSelected
                                    historyCardRow(
                                        item,
                                        isSelected: isSelected,
                                        showCheckbox: showCheckbox,
                                        isChecked: isChecked
                                    )
                                    .contentShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
                                    .onTapGesture {
                                        handleRowTap(item, in: displayedItems, isVault: false)
                                    }
                                    .contextMenu { itemContextMenu(item) }
                                    .onDrag {
                                        if item.kind == .fileReference, let first = item.filePaths?.first {
                                            return NSItemProvider(object: URL(fileURLWithPath: first) as NSURL)
                                        }
                                        return NSItemProvider(object: item.content as NSString)
                                    }
                                    .vanishOnDelete(
                                        isDeleting: store.deletingItemIDs.contains(item.id),
                                        style: store.settings.deleteAnimationStyle,
                                        reduceMotion: reduceMotion || store.settings.reduceMotionOverride,
                                        accentColor: item.kind.badgeColor,
                                        seed: item.id.hashValue
                                    )
                                    .transition(.opacity)
                                    .accessibilityElement(children: .combine)
                                    .accessibilityLabel("\(rowTitle(item)), \(rowMetadata(item)), \(item.relativeTimeLabel())")
                                    .accessibilityValue(showCheckbox ? (isChecked ? "Selected" : "Not selected") : "")
                                    .accessibilityHint(showCheckbox ? "Double-tap to toggle selection" : "Double-tap to inspect clip")
                                    .accessibilityAddTraits(isHighlighted ? [.isButton, .isSelected] : .isButton)
                                    .accessibilityAction {
                                        handleRowTap(item, in: displayedItems, isVault: false)
                                    }
                                }

                                if remainingCount > 0 {
                                    paginationFooter(remainingCount: remainingCount, totalCount: items.count)
                                }
                            }
                            .padding(.horizontal, 10)
                            .padding(.bottom, selectedInView.isEmpty ? 12 : 94)
                        }
                    }
                }

                if !selectedInView.isEmpty {
                    bulkActionBar(
                        selectedItems: selectedInView,
                        allItems: items,
                        displayedCount: displayedItems.count,
                        isVault: false
                    )
                    .padding(.horizontal, 10)
                    .padding(.bottom, 10)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                }
            }
            .animation(listAnim, value: showCheckbox)
            .animation(listAnim, value: selectedInView.count)
            .background(NotchVaultTheme.listCanvas(isLight: isLight))
            .frame(minWidth: 300, idealWidth: 356, maxWidth: 440)

            // Type-aware Inspector Pane
            Group {
                if let item = selectedItem {
                    ClipInspectorView(
                        store: store,
                        item: item,
                        previousItem: previousItem
                    )
                } else {
                    HeroEmptyStateView(
                        title: "Select a Clip",
                        message: "Choose any item on the left to inspect previews, smart actions, and Apple Intelligence.",
                        icon: "sidebar.right",
                        accentColor: NotchVaultTheme.blue
                    )
                }
            }
            .background(NotchVaultTheme.canvas(isLight: isLight))
            .frame(minWidth: 460, maxWidth: .infinity, maxHeight: .infinity)
        }
            }
        }
    }

    @ViewBuilder
    private func emptyHistoryState(for title: String) -> some View {
        if !store.searchQuery.isEmpty {
            HeroEmptyStateView(
                title: "No Matching Clips",
                message: "No items matched “\(store.searchQuery)”. Try a different keyword or clear the search.",
                icon: "magnifyingglass",
                accentColor: NotchVaultTheme.blue,
                actionTitle: "Clear Search",
                actionIcon: "xmark.circle",
                action: { store.searchQuery = "" }
            )
        } else if route == .pinned {
            HeroEmptyStateView(
                title: "No Pinned Clips Yet",
                message: "Pin frequently used snippets, links, or commands so they stay at the top of NotchVault and the notch shelf.",
                icon: "pin.fill",
                accentColor: NotchVaultTheme.amber,
                highlights: ["Quick Access", "Never Auto-Pruned"],
                actionTitle: "Browse History",
                actionIcon: "clock.arrow.circlepath",
                action: { route = .history }
            )
        } else if case .collection(let cid) = route,
                  let col = store.collections.first(where: { $0.id == cid }) {
            HeroEmptyStateView(
                title: "Nothing in \(col.name)",
                message: SmartCollectionMatcher.ruleSummary(for: col.name),
                icon: col.icon,
                accentColor: Color(hex: col.colorHex),
                actionTitle: "Manage Categories",
                actionIcon: "checklist",
                action: { showNewCollectionSheet = true },
                secondaryTitle: "Browse History",
                secondaryIcon: "clock.arrow.circlepath",
                secondaryAction: { route = .history }
            )
        } else {
            HeroEmptyStateView(
                title: "History is Empty",
                message: "Copy text, code, links, images, or files — NotchVault organizes and tags everything strictly on your Mac.",
                icon: "doc.on.clipboard.fill",
                accentColor: NotchVaultTheme.blue,
                highlights: ["100% Local", "Smart Auto-Tag", "⌘⇧V Quick Search"],
                actionTitle: "Create Clip",
                actionIcon: "plus",
                action: { showNewSnippetSheet = true },
                secondaryTitle: "Open Settings",
                secondaryIcon: "gearshape",
                secondaryAction: { route = .settings }
            )
        }
    }

    private func listSelectionSubHeader(
        totalCount: Int,
        displayedCount: Int,
        items: [ClipboardItem],
        showCheckbox: Bool,
        hasSelectedInView: Bool,
        noun: String
    ) -> some View {
        HStack(spacing: 8) {
            Text(
                totalCount > displayedCount
                    ? "Showing \(displayedCount) of \(totalCount)"
                    : "\(totalCount) \(totalCount == 1 ? noun : "\(noun)s")"
            )
            .font(.system(size: 11, weight: .medium))
            .foregroundStyle(.secondary)
            .monospacedDigit()

            Spacer(minLength: 6)

            if isSelectMode && !hasSelectedInView && !items.isEmpty {
                Button {
                    selectedItemIDs.formUnion(items.map(\.id))
                } label: {
                    Text(items.count > displayedCount ? "Select All (\(items.count))" : "Select All")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(NotchVaultTheme.blue)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(items.count > displayedCount ? "Select all \(items.count) matching \(noun)s" : "Select all \(noun)s")
            }

            selectModeToggleButton(isActive: showCheckbox)
        }
        .padding(.horizontal, 14)
        .padding(.bottom, 6)
    }

    private func selectModeToggleButton(isActive: Bool) -> some View {
        let isLight = colorScheme == .light
        return Button {
            withAnimation(reduceMotion || store.settings.reduceMotionOverride ? nil : NotchVaultMotion.crisp) {
                if isActive {
                    exitSelectionMode()
                } else {
                    isSelectMode = true
                }
            }
        } label: {
            Text(isActive ? "Done" : "Select")
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(isActive ? Color.white : NotchVaultTheme.blue)
                .padding(.horizontal, 10)
                .padding(.vertical, 3)
                .background(
                    Capsule(style: .continuous)
                        .fill(isActive ? NotchVaultTheme.blue : NotchVaultTheme.blue.opacity(isLight ? 0.10 : 0.18))
                )
                .overlay(
                    Capsule(style: .continuous)
                        .strokeBorder(
                            isActive ? NotchVaultTheme.blue.opacity(0.6) : NotchVaultTheme.blue.opacity(isLight ? 0.22 : 0.32),
                            lineWidth: 0.6
                        )
                )
        }
        .buttonStyle(.plain)
        .help(isActive ? "Exit multi-select mode" : "Select multiple items")
        .accessibilityLabel(isActive ? "Done selecting" : "Select multiple items")
        .accessibilityHint(isActive ? "Clears selection and exits multi-select mode" : "Turns on checkboxes to pin or delete multiple items")
    }

    private func exitSelectionMode() {
        isSelectMode = false
        selectedItemIDs.removeAll()
        lastClickedItemID = nil
    }

    private func handleRowTap(_ item: ClipboardItem, in list: [ClipboardItem], isVault: Bool) {
        let flags = NSEvent.modifierFlags.intersection(.deviceIndependentFlagsMask)
        let isCommand = flags.contains(.command)
        let isShift = flags.contains(.shift)

        if isShift {
            let anchorID = lastClickedItemID ?? (isVault ? selectedVaultID : store.selectedItemID) ?? list.first?.id
            if let anchorID,
               let startIdx = list.firstIndex(where: { $0.id == anchorID }),
               let endIdx = list.firstIndex(where: { $0.id == item.id }) {
                let lower = min(startIdx, endIdx)
                let upper = max(startIdx, endIdx)
                selectedItemIDs.formUnion(list[lower...upper].map(\.id))
                if lastClickedItemID == nil {
                    lastClickedItemID = anchorID
                }
            } else {
                selectedItemIDs.insert(item.id)
                lastClickedItemID = item.id
            }
            return
        }

        if isCommand || isSelectMode {
            if selectedItemIDs.contains(item.id) {
                selectedItemIDs.remove(item.id)
            } else {
                selectedItemIDs.insert(item.id)
            }
            lastClickedItemID = item.id
            return
        }

        if !selectedItemIDs.isEmpty {
            selectedItemIDs.removeAll()
        }
        if isVault {
            selectedVaultID = item.id
        } else {
            store.selectedItemID = item.id
        }
        lastClickedItemID = item.id
    }

    private func paginationFooter(remainingCount: Int, totalCount: Int) -> some View {
        let isLight = colorScheme == .light
        return HStack(spacing: 8) {
            Button {
                withAnimation(reduceMotion || store.settings.reduceMotionOverride ? nil : NotchVaultMotion.crisp) {
                    displayLimit += 100
                }
            } label: {
                HStack(spacing: 5) {
                    Image(systemName: "arrow.down.circle")
                        .font(.system(size: 11, weight: .semibold))
                        .accessibilityHidden(true)
                    Text("Show More (\(remainingCount) remaining)")
                        .font(.system(size: 11.5, weight: .semibold))
                        .monospacedDigit()
                }
                .foregroundStyle(NotchVaultTheme.blue)
                .padding(.horizontal, 13)
                .padding(.vertical, 6)
                .background(
                    Capsule(style: .continuous)
                        .fill(NotchVaultTheme.blue.opacity(isLight ? 0.10 : 0.18))
                )
                .overlay(
                    Capsule(style: .continuous)
                        .strokeBorder(NotchVaultTheme.blue.opacity(isLight ? 0.22 : 0.34), lineWidth: 0.7)
                )
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Show more items, \(remainingCount) remaining")
            .accessibilityHint("Loads up to 100 additional items")

            if remainingCount > 100 {
                Button {
                    withAnimation(reduceMotion || store.settings.reduceMotionOverride ? nil : NotchVaultMotion.crisp) {
                        displayLimit = max(displayLimit, totalCount)
                    }
                } label: {
                    Text("Show All")
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundStyle(.secondary)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(
                            Capsule(style: .continuous)
                                .fill(Color.primary.opacity(isLight ? 0.05 : 0.09))
                        )
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Show all \(totalCount) items")
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 10)
    }

    private func bulkActionBar(
        selectedItems: [ClipboardItem],
        allItems: [ClipboardItem],
        displayedCount: Int,
        isVault: Bool
    ) -> some View {
        let isLight = colorScheme == .light
        let count = selectedItems.count
        let allSelected = !allItems.isEmpty && allItems.allSatisfy { selectedItemIDs.contains($0.id) }
        let pinnableTargets = isVault ? [] : selectedItems.filter { !$0.isVaultSecret }
        let allPinned = !pinnableTargets.isEmpty && pinnableTargets.allSatisfy(\.isPinned)
        let selectAllTitle: String = {
            if allSelected { return "Deselect All" }
            return allItems.count > displayedCount ? "Select All (\(allItems.count))" : "Select All"
        }()

        return VStack(spacing: 8) {
            HStack(spacing: 8) {
                Text("\(count) selected")
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundStyle(.primary)
                    .monospacedDigit()

                Spacer(minLength: 4)

                Button {
                    if allSelected {
                        selectedItemIDs.removeAll()
                    } else {
                        selectedItemIDs.formUnion(allItems.map(\.id))
                    }
                } label: {
                    Text(selectAllTitle)
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(NotchVaultTheme.blue)
                        .lineLimit(1)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(allSelected ? "Deselect all items" : "Select all \(allItems.count) items")

                Button {
                    withAnimation(reduceMotion || store.settings.reduceMotionOverride ? nil : NotchVaultMotion.crisp) {
                        exitSelectionMode()
                    }
                } label: {
                    Text("Done")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(.secondary)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 2.5)
                        .background(
                            Capsule(style: .continuous)
                                .fill(Color.primary.opacity(isLight ? 0.06 : 0.11))
                        )
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Done selecting")
            }

            HStack(spacing: 8) {
                if !pinnableTargets.isEmpty {
                    Button {
                        bulkTogglePin(pinnableTargets, unpinAll: allPinned)
                    } label: {
                        HStack(spacing: 5) {
                            Image(systemName: allPinned ? "pin.slash.fill" : "pin.fill")
                                .font(.system(size: 10.5, weight: .semibold))
                                .accessibilityHidden(true)
                            Text(allPinned ? "Unpin" : "Pin")
                                .font(.system(size: 11.5, weight: .semibold))
                        }
                        .foregroundStyle(.primary)
                        .frame(maxWidth: .infinity)
                        .frame(height: 28)
                        .background(
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .fill(Color.primary.opacity(isLight ? 0.07 : 0.12))
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .strokeBorder(Color.primary.opacity(isLight ? 0.10 : 0.14), lineWidth: 0.6)
                        )
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(allPinned ? "Unpin \(pinnableTargets.count) selected items" : "Pin \(pinnableTargets.count) selected items")
                }

                Button(role: .destructive) {
                    bulkDelete(selectedItems, isVault: isVault)
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: "trash.fill")
                            .font(.system(size: 10.5, weight: .semibold))
                            .accessibilityHidden(true)
                        Text("Delete (\(count))")
                            .font(.system(size: 11.5, weight: .semibold))
                            .monospacedDigit()
                    }
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .frame(height: 28)
                    .background(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .fill(NotchVaultTheme.coral)
                    )
                    .shadow(color: NotchVaultTheme.coral.opacity(isLight ? 0.25 : 0.32), radius: 4, y: 1.5)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Delete \(count) selected \(count == 1 ? "item" : "items")")
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .liquidGlass(cornerRadius: 13, interactive: false, highlighted: false, shadowRadius: 12, shadowY: 5)
        .overlay(
            RoundedRectangle(cornerRadius: 13, style: .continuous)
                .strokeBorder(NotchVaultTheme.blue.opacity(isLight ? 0.18 : 0.28), lineWidth: 0.75)
        )
        .accessibilityElement(children: .contain)
    }

    private func bulkTogglePin(_ targets: [ClipboardItem], unpinAll: Bool) {
        let toToggle = targets.filter { unpinAll ? $0.isPinned : !$0.isPinned }
        guard !toToggle.isEmpty else { return }
        for item in toToggle {
            store.togglePin(item)
        }
        let actionWord = unpinAll ? "Unpinned" : "Pinned"
        store.showToast(toToggle.count == 1 ? "\(actionWord) item" : "\(actionWord) \(toToggle.count) items")
    }

    private func bulkDelete(_ targets: [ClipboardItem], isVault: Bool) {
        guard !targets.isEmpty else { return }
        let removeIDs = Set(targets.map(\.id))
        if isVault {
            for target in targets {
                revealHideTasks[target.id]?.cancel()
                revealHideTasks.removeValue(forKey: target.id)
                revealedSecrets.removeValue(forKey: target.id)
            }
            if let currentVault = selectedVaultID, removeIDs.contains(currentVault) {
                selectedVaultID = nil
            }
        }
        exitSelectionMode()
        store.deleteItems(targets)
    }

    private func historyCardRow(
        _ item: ClipboardItem,
        isSelected: Bool,
        showCheckbox: Bool = false,
        isChecked: Bool = false
    ) -> some View {
        let isCopied = store.recentlyCopiedItemID == item.id
        let isLight = colorScheme == .light
        let isHighlighted = showCheckbox ? isChecked : isSelected

        return HStack(spacing: 11) {
            if showCheckbox {
                ZStack {
                    Circle()
                        .fill(isChecked ? NotchVaultTheme.blue : Color.clear)
                        .frame(width: 18, height: 18)
                    Circle()
                        .strokeBorder(
                            isChecked ? NotchVaultTheme.blue : Color.primary.opacity(isLight ? 0.25 : 0.34),
                            lineWidth: 1.4
                        )
                        .frame(width: 18, height: 18)
                    if isChecked {
                        Image(systemName: "checkmark")
                            .font(.system(size: 9.5, weight: .bold))
                            .foregroundStyle(.white)
                    }
                }
                .transition(.scale(scale: 0.78).combined(with: .opacity))
                .accessibilityHidden(true)
            }

            itemThumbnail(item, size: 38)

            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    HighlightedText(rowTitle(item), query: store.searchQuery)
                        .font(.system(size: 13, weight: isHighlighted ? .semibold : .medium, design: item.kind == .plainText || item.kind == .fileReference || item.isSnippet ? .default : .monospaced))
                        .foregroundStyle(.primary)
                        .lineLimit(1)
                    Spacer(minLength: 4)
                    if isCopied {
                        Image(systemName: "checkmark.circle.fill")
                            .font(.system(size: 11))
                            .foregroundStyle(NotchVaultTheme.mint)
                    } else if item.isPinned && !item.isVaultSecret {
                        Image(systemName: "pin.fill")
                            .font(.system(size: 9))
                            .foregroundStyle(.secondary)
                    }
                }

                HStack(spacing: 4) {
                    Text(rowMetadata(item))
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                    Spacer(minLength: 6)
                    if store.categorizingItemIDs.contains(item.id) {
                        ProgressView()
                            .controlSize(.mini)
                            .tint(NotchVaultTheme.violet)
                            .help("Tagging with Apple Intelligence…")
                            .accessibilityLabel("Tagging with Apple Intelligence")
                    }
                    Text(item.relativeTimeLabel())
                        .font(.system(size: 10.5))
                        .foregroundStyle(.tertiary)
                        .lineLimit(1)
                        .fixedSize()
                }
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 9)
        .background(
            RoundedRectangle(cornerRadius: 11, style: .continuous)
                .fill(isHighlighted ? NotchVaultTheme.blue.opacity(isLight ? 0.11 : 0.22) : Color.clear)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 11, style: .continuous)
                .strokeBorder(isHighlighted ? NotchVaultTheme.blue.opacity(isLight ? 0.22 : 0.42) : Color.clear, lineWidth: 0.7)
        )
    }

    private func rowTitle(_ item: ClipboardItem) -> String {
        if item.isVaultSecret {
            return item.snippetTitle ?? item.sensitiveReason ?? "Vault Secret"
        }
        if item.kind == .hexColor {
            if let title = item.snippetTitle, !title.isEmpty { return title }
            return item.content.uppercased()
        }
        return item.displayTitle
    }

    private func rowMetadata(_ item: ClipboardItem) -> String {
        if item.isVaultSecret {
            return [item.allTags.first ?? "Secret", item.maskedPreview ?? "••••••••"].joined(separator: " · ")
        }
        var parts: [String] = []
        if let app = item.sourceApp, !app.isEmpty { parts.append(app) }
        if item.kind == .image {
            if let w = item.imageWidth, let h = item.imageHeight {
                parts.append("\(w) × \(h)")
            }
            if let img = item.imageFileName {
                let size = ClipMediaHelpers.fileSize(at: store.storage.imageURL(for: img).path)
                if size > 0 { parts.append(ClipboardIntelligence.humanByteSize(size)) }
            }
        } else if item.kind == .fileReference, let paths = item.filePaths, !paths.isEmpty {
            if paths.count == 1 {
                let ext = URL(fileURLWithPath: paths[0]).pathExtension.uppercased()
                if !ext.isEmpty { parts.append(ext) }
                let size = ClipMediaHelpers.fileSize(at: paths[0])
                if size > 0 { parts.append(ClipboardIntelligence.humanByteSize(size)) }
            } else {
                parts.append("\(paths.count) files")
            }
        } else if item.kind == .hexColor {
            parts.append("Color")
            parts.append("Hex")
            parts.append("RGB")
        } else {
            parts.append(item.kind.rawValue)
            for tag in item.allTags.prefix(2) where tag.caseInsensitiveCompare(item.kind.rawValue) != .orderedSame {
                parts.append(tag)
            }
        }
        return parts.joined(separator: " · ")
    }

    @ViewBuilder
    private func itemThumbnail(_ item: ClipboardItem, size: CGFloat) -> some View {
        let isPDF = item.kind == .fileReference && item.filePaths?.count == 1 && ClipboardIntelligence.isPDFPath(item.filePaths![0])

        if item.isVaultSecret {
            VaultProviderIconView(
                title: item.snippetTitle ?? "",
                maskedPreview: item.maskedPreview,
                kindLabel: item.allTags.first,
                size: size
            )
        } else if item.kind == .image, let img = store.loadImage(for: item) {
            Image(nsImage: img)
                .resizable()
                .scaledToFill()
                .frame(width: size, height: size)
                .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 9).strokeBorder(Color.primary.opacity(0.1), lineWidth: 0.6))
        } else if item.kind == .hexColor, let c = ClipboardIntelligence.parseColor(item.content) {
            RoundedRectangle(cornerRadius: 9, style: .continuous)
                .fill(Color(hex: c.hex))
                .frame(width: size, height: size)
                .overlay(RoundedRectangle(cornerRadius: 9, style: .continuous).strokeBorder(Color.primary.opacity(0.18), lineWidth: 0.7))
        } else if isPDF {
            ZStack {
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .fill(Color(hex: "#FF3B30").opacity(0.13))
                    .frame(width: size, height: size)
                Image(systemName: "doc.richtext.fill")
                    .font(.system(size: size * 0.43, weight: .semibold))
                    .foregroundStyle(Color(hex: "#FF3B30"))
            }
        } else {
            ZStack {
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .fill(item.kind.badgeColor.opacity(0.13))
                    .frame(width: size, height: size)
                Image(systemName: item.kind.systemImage)
                    .font(.system(size: size * 0.43, weight: .semibold))
                    .foregroundStyle(item.kind.badgeColor)
            }
        }
    }

    @ViewBuilder
    private func itemContextMenu(_ item: ClipboardItem) -> some View {
        Button("Copy") { store.copyItem(item) }
        Button(item.isPinned ? "Unpin" : "Pin") { store.togglePin(item) }
        if !item.isVaultSecret && item.kind != .image && item.kind != .fileReference {
            Button("Move to Vault") { store.moveItemToVault(item) }
        }
        Divider()
        Button("Delete", role: .destructive) {
            selectedItemIDs.remove(item.id)
            if lastClickedItemID == item.id { lastClickedItemID = nil }
            store.deleteItem(item)
        }
    }

    // MARK: - AES-256-GCM Encrypted Secrets Vault (Uses Same Split List + Type-Aware Inspector!)
    private var vaultView: some View {
        let secrets = store.workspaceVaultItems
        let selectedSecret = secrets.first(where: { $0.id == selectedVaultID }) ?? secrets.first
        let displayedSecrets = Array(secrets.prefix(displayLimit))
        let remainingCount = max(0, secrets.count - displayedSecrets.count)
        let selectedInView: [ClipboardItem] = selectedItemIDs.isEmpty
            ? []
            : secrets.filter { selectedItemIDs.contains($0.id) }
        let showCheckbox = isSelectMode || !selectedItemIDs.isEmpty
        let listAnim = (reduceMotion || store.settings.reduceMotionOverride) ? nil : NotchVaultMotion.crisp
        let isLight = colorScheme == .light

        return Group {
            if secrets.isEmpty {
                Group {
                    if !store.searchQuery.isEmpty {
                        HeroEmptyStateView(
                            title: "No Matching Secrets",
                            message: "No encrypted secrets matched “\(store.searchQuery)”.",
                            icon: "magnifyingglass",
                            accentColor: NotchVaultTheme.mint,
                            actionTitle: "Clear Search",
                            actionIcon: "xmark.circle",
                            action: { store.searchQuery = "" }
                        )
                    } else {
                        HeroEmptyStateView(
                            title: "Vault is Empty",
                            message: "Detected passwords, API keys, and tokens are encrypted with AES-256-GCM using your macOS Keychain and masked in previews.",
                            icon: "lock.shield.fill",
                            accentColor: NotchVaultTheme.mint,
                            highlights: ["AES-256-GCM", "Touch ID Reveal", "30s Auto-Clear"],
                            actionTitle: "Add Secret",
                            actionIcon: "plus",
                            action: { showAddSecretSheet = true },
                            secondaryTitle: "Privacy Settings",
                            secondaryIcon: "gearshape",
                            secondaryAction: { route = .settings }
                        )
                    }
                }
                .background(NotchVaultTheme.canvas(isLight: isLight))
            } else {
                HSplitView {
            ZStack(alignment: .bottom) {
                VStack(spacing: 0) {
                    HStack(spacing: 8) {
                        Image(systemName: "lock.shield.fill")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(NotchVaultTheme.mint)
                            .accessibilityHidden(true)
                        Text("Encrypted Vault")
                            .font(.system(size: 13, weight: .semibold))
                        if !secrets.isEmpty {
                            Text("\(secrets.count)")
                                .font(.system(size: 10, weight: .semibold, design: .rounded))
                                .foregroundStyle(.secondary)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 1.5)
                                .background(Capsule().fill(Color.primary.opacity(0.07)))
                        }
                        Spacer()
                        Text("AES-256-GCM")
                            .font(.system(size: 10, weight: .semibold, design: .monospaced))
                            .foregroundStyle(NotchVaultTheme.mint.opacity(0.9))
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 12)

                    Divider()

                    if !secrets.isEmpty || showCheckbox {
                        listSelectionSubHeader(
                            totalCount: secrets.count,
                            displayedCount: displayedSecrets.count,
                            items: secrets,
                            showCheckbox: showCheckbox,
                            hasSelectedInView: !selectedInView.isEmpty,
                            noun: "secret"
                        )
                        .padding(.top, 8)
                    }

                    if secrets.isEmpty {
                        Spacer()
                    } else {
                        ScrollView {
                            LazyVStack(spacing: 4) {
                                ForEach(displayedSecrets) { item in
                                    let isSelected = selectedSecret?.id == item.id
                                    let isChecked = selectedItemIDs.contains(item.id)
                                    let isHighlighted = showCheckbox ? isChecked : isSelected
                                    historyCardRow(
                                        item,
                                        isSelected: isSelected,
                                        showCheckbox: showCheckbox,
                                        isChecked: isChecked
                                    )
                                    .contentShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
                                    .onTapGesture {
                                        handleRowTap(item, in: displayedSecrets, isVault: true)
                                    }
                                    .contextMenu {
                                        Button("Copy (30s Auto-Clear)") { store.copySecretWithAutoClear(item) }
                                        Button("Move to History") { authenticateAndMoveToHistory(item) }
                                        Button("Delete", role: .destructive) {
                                            selectedItemIDs.remove(item.id)
                                            if lastClickedItemID == item.id { lastClickedItemID = nil }
                                            revealHideTasks[item.id]?.cancel()
                                            revealHideTasks.removeValue(forKey: item.id)
                                            revealedSecrets.removeValue(forKey: item.id)
                                            store.deleteItem(item)
                                        }
                                    }
                                    .vanishOnDelete(
                                        isDeleting: store.deletingItemIDs.contains(item.id),
                                        style: store.settings.deleteAnimationStyle,
                                        reduceMotion: reduceMotion || store.settings.reduceMotionOverride,
                                        accentColor: NotchVaultTheme.mint,
                                        seed: item.id.hashValue
                                    )
                                    .transition(.opacity)
                                    .accessibilityElement(children: .combine)
                                    .accessibilityLabel("\(rowTitle(item)), \(rowMetadata(item)), \(item.relativeTimeLabel())")
                                    .accessibilityValue(showCheckbox ? (isChecked ? "Selected" : "Not selected") : "")
                                    .accessibilityHint(showCheckbox ? "Double-tap to toggle selection" : "Double-tap to inspect encrypted secret")
                                    .accessibilityAddTraits(isHighlighted ? [.isButton, .isSelected] : .isButton)
                                    .accessibilityAction {
                                        handleRowTap(item, in: displayedSecrets, isVault: true)
                                    }
                                }

                                if remainingCount > 0 {
                                    paginationFooter(remainingCount: remainingCount, totalCount: secrets.count)
                                }
                            }
                            .padding(.horizontal, 10)
                            .padding(.top, 4)
                            .padding(.bottom, selectedInView.isEmpty ? 8 : 94)
                        }
                    }
                }

                if !selectedInView.isEmpty {
                    bulkActionBar(
                        selectedItems: selectedInView,
                        allItems: secrets,
                        displayedCount: displayedSecrets.count,
                        isVault: true
                    )
                    .padding(.horizontal, 10)
                    .padding(.bottom, 10)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                }
            }
            .animation(listAnim, value: showCheckbox)
            .animation(listAnim, value: selectedInView.count)
            .background(NotchVaultTheme.listCanvas(isLight: isLight))
            .frame(minWidth: 300, idealWidth: 356, maxWidth: 440)

            Group {
                if let item = selectedSecret {
                    ClipInspectorView(
                        store: store,
                        item: item,
                        onRevealVaultItem: { target in
                            if revealedSecrets[target.id] != nil {
                                revealHideTasks[target.id]?.cancel()
                                revealHideTasks.removeValue(forKey: target.id)
                                revealedSecrets.removeValue(forKey: target.id)
                            } else {
                                authenticateAndReveal(target)
                            }
                        },
                        onMoveVaultToHistory: { target in
                            authenticateAndMoveToHistory(target)
                        },
                        revealedPlaintext: revealedSecrets[item.id]
                    )
                } else {
                    HeroEmptyStateView(
                        title: "Select a Secret",
                        message: "Choose an encrypted entry on the left to inspect or reveal it with Touch ID.",
                        icon: "lock.shield.fill",
                        accentColor: NotchVaultTheme.mint
                    )
                }
            }
            .background(NotchVaultTheme.canvas(isLight: isLight))
            .frame(minWidth: 460, maxWidth: .infinity, maxHeight: .infinity)
        }
            }
        }
        .onDisappear {
            revealHideTasks.values.forEach { $0.cancel() }
            revealHideTasks.removeAll()
            revealedSecrets.removeAll()
        }
    }

    private func authenticateAndReveal(_ item: ClipboardItem) {
        let context = LAContext()
        var error: NSError?
        let revealAction: @MainActor () -> Void = {
            switch store.revealSecretResult(item) {
            case .success(let plaintext):
                revealHideTasks[item.id]?.cancel()
                revealedSecrets[item.id] = plaintext
                // Auto re-hide after 15 seconds for shoulder-surfing safety
                revealHideTasks[item.id] = Task { @MainActor in
                    try? await Task.sleep(nanoseconds: 15_000_000_000)
                    guard !Task.isCancelled else { return }
                    revealedSecrets.removeValue(forKey: item.id)
                    revealHideTasks.removeValue(forKey: item.id)
                }
            case .failure(let vaultError):
                switch vaultError {
                case .keychainAccessFailed(let status):
                    store.reportError("Keychain access failed (status \(status)). Unlock Keychain and try again.")
                case .invalidCiphertext:
                    store.reportError("Could not reveal secret — stored ciphertext is invalid.")
                case .decryptionFailed:
                    store.reportError("Could not decrypt secret — it was encrypted with a different Keychain key (e.g. from an earlier ad-hoc build).")
                }
            }
        }

        if context.canEvaluatePolicy(.deviceOwnerAuthentication, error: &error) {
            context.evaluatePolicy(
                .deviceOwnerAuthentication,
                localizedReason: "Authenticate to reveal your encrypted Vault secret."
            ) { success, authError in
                Task { @MainActor in
                    if success {
                        revealAction()
                    } else if let laError = authError as? LAError,
                              laError.code != .userCancel && laError.code != .appCancel && laError.code != .systemCancel {
                        store.reportError("Authentication failed: \(laError.localizedDescription)")
                    }
                }
            }
        } else {
            revealAction()
        }
    }

    private func authenticateAndMoveToHistory(_ item: ClipboardItem) {
        let context = LAContext()
        var error: NSError?
        let moveAction: @MainActor () -> Void = {
            revealHideTasks[item.id]?.cancel()
            revealHideTasks.removeValue(forKey: item.id)
            revealedSecrets.removeValue(forKey: item.id)
            store.moveVaultItemToHistory(item)
        }

        if context.canEvaluatePolicy(.deviceOwnerAuthentication, error: &error) {
            context.evaluatePolicy(
                .deviceOwnerAuthentication,
                localizedReason: "Authenticate to move this secret out of the encrypted Vault."
            ) { success, _ in
                if success {
                    Task { @MainActor in
                        moveAction()
                    }
                }
            }
        } else {
            moveAction()
        }
    }

    // MARK: - Collections 3D Grid
    private var collectionsGridView: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    Text("\(store.collections.count) enabled across all profiles · empty ones stay hidden.")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                    Spacer()
                    HStack(spacing: 8) {
                        Button {
                            store.runAutoOrganizeWithFeedback()
                        } label: {
                            Label("Auto-Organize", systemImage: "sparkles")
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundStyle(.primary)
                                .padding(.horizontal, 13)
                                .frame(height: 28)
                                .background(
                                    Capsule(style: .continuous)
                                        .fill(colorScheme == .light ? Color.white : Color.white.opacity(0.08))
                                )
                                .overlay(
                                    Capsule(style: .continuous)
                                        .strokeBorder(Color(nsColor: .separatorColor).opacity(0.75), lineWidth: 0.75)
                                )
                        }
                        .buttonStyle(.plain)

                        Button {
                            showNewCollectionSheet = true
                        } label: {
                            Label("Manage Categories", systemImage: "checklist")
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundStyle(.white)
                                .padding(.horizontal, 14)
                                .frame(height: 28)
                                .background(
                                    Capsule(style: .continuous)
                                        .fill(NotchVaultTheme.blue)
                                )
                                .shadow(color: NotchVaultTheme.blue.opacity(colorScheme == .light ? 0.25 : 0.35), radius: 5, y: 1.5)
                        }
                        .buttonStyle(.plain)
                    }
                }

                if store.nonEmptyVisibleCollections.isEmpty {
                    HeroEmptyStateView(
                        title: "No Active Collections",
                        message: "Enable categories in Manage Categories — collections appear here automatically once a matching clip is copied.",
                        icon: "folder.badge.plus",
                        accentColor: NotchVaultTheme.indigo,
                        highlights: ["Auto-Categorized", "Empty Hidden"],
                        actionTitle: "Manage Categories",
                        actionIcon: "checklist",
                        action: { showNewCollectionSheet = true },
                        secondaryTitle: "Auto-Organize",
                        secondaryIcon: "sparkles",
                        secondaryAction: { store.runAutoOrganizeWithFeedback() }
                    )
                    .padding(.top, 36)
                } else {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 215), spacing: 14)], spacing: 14) {
                        ForEach(store.nonEmptyVisibleCollections) { col in
                            CollectionCard(
                                collection: col,
                                count: store.itemCount(in: col),
                                onOpen: { route = .collection(col.id) },
                                onDelete: { store.deleteCollection(col) }
                            )
                        }
                    }
                }
            }
            .padding(22)
        }
        .background(NotchVaultTheme.canvas(isLight: colorScheme == .light))
        .navigationTitle("Collections")
    }

}

// MARK: - Interactive Collection Card

private struct CollectionCardButtonStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.985 : 1.0)
            .animation(reduceMotion ? nil : .easeOut(duration: 0.12), value: configuration.isPressed)
    }
}

private struct CollectionCard: View {
    let collection: ClipboardCollection
    let count: Int
    let onOpen: () -> Void
    let onDelete: () -> Void

    @State private var isHovered = false
    @State private var didPushCursor = false
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var isLight: Bool { colorScheme == .light }
    private var tint: Color { Color(hex: collection.colorHex) }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 14, style: .continuous)

        Button(action: onOpen) {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    ZStack {
                        RoundedRectangle(cornerRadius: 9, style: .continuous)
                            .fill(tint.opacity(isHovered ? 0.25 : 0.16))
                            .frame(width: 34, height: 34)
                        Image(systemName: collection.icon)
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(tint)
                            .scaleEffect(isHovered && !reduceMotion ? 1.08 : 1.0)
                    }
                    Spacer()
                    Text("\(count)")
                        .font(.title3.monospacedDigit().weight(.semibold))
                        .foregroundStyle(isHovered ? tint : .primary)
                }
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 4) {
                        Text(collection.name)
                            .font(.headline)
                            .foregroundStyle(.primary)
                        Spacer(minLength: 4)
                        Image(systemName: "chevron.right")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(tint.opacity(0.85))
                            .opacity(isHovered ? 1 : 0)
                            .offset(x: isHovered || reduceMotion ? 0 : -4)
                    }
                    Text(SmartCollectionMatcher.ruleSummary(for: collection.name))
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                }
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                shape.fill(tint.opacity(isHovered ? (isLight ? 0.065 : 0.11) : 0))
            )
            .liquidGlass(cornerRadius: 14, interactive: true)
            .overlay(
                shape.strokeBorder(
                    tint.opacity(isHovered ? (isLight ? 0.52 : 0.62) : 0),
                    lineWidth: 1.15
                )
            )
            .shadow(
                color: tint.opacity(isHovered ? (isLight ? 0.18 : 0.28) : 0),
                radius: 14,
                x: 0,
                y: 7
            )
            .scaleEffect(isHovered && !reduceMotion ? 1.012 : 1.0)
            .offset(y: isHovered && !reduceMotion ? -2.5 : 0)
            .contentShape(shape)
        }
        .buttonStyle(CollectionCardButtonStyle())
        .accessibilityLabel("\(collection.name), \(count) items")
        .accessibilityHint("Opens this collection")
        .onHover { hovering in
            let animation: Animation? = reduceMotion
                ? nil
                : (hovering ? NotchVaultMotion.cardTilt : NotchVaultMotion.cardReset)
            withAnimation(animation) {
                isHovered = hovering
            }
            setPointerCursor(hovering)
        }
        .onDisappear {
            isHovered = false
            setPointerCursor(false)
        }
        .contextMenu {
            Button("Open", action: onOpen)
            Button("Remove Category", role: .destructive, action: onDelete)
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

// MARK: - Snippet Editor Sheet

private struct SnippetEditorSheet: View {
    let collections: [ClipboardCollection]
    @State var title: String
    @State var content: String
    @State var selectedCollectionID: UUID?
    let onSave: (String, String, UUID?) -> Void
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme

    private var isLight: Bool { colorScheme == .light }
    private var fieldFill: Color { isLight ? Color.white : Color(hex: "#101520") }
    private var fieldBorder: Color { isLight ? Color(hex: "#CBD5E1").opacity(0.9) : Color.white.opacity(0.14) }
    private var canSave: Bool { !content.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }

    init(
        collections: [ClipboardCollection],
        initialTitle: String,
        initialContent: String,
        initialCollectionID: UUID? = nil,
        onSave: @escaping (String, String, UUID?) -> Void
    ) {
        self.collections = collections
        _title = State(initialValue: initialTitle)
        _content = State(initialValue: initialContent)
        _selectedCollectionID = State(initialValue: initialCollectionID)
        self.onSave = onSave
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 12) {
                ZStack {
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(NotchVaultTheme.blue.opacity(isLight ? 0.12 : 0.20))
                        .frame(width: 38, height: 38)
                        .overlay(
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .strokeBorder(NotchVaultTheme.blue.opacity(isLight ? 0.22 : 0.34), lineWidth: 0.75)
                        )
                    Image(systemName: "doc.badge.plus")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(NotchVaultTheme.blue)
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text(title.isEmpty ? "New Note / Snippet" : "Edit Entry")
                        .font(.system(size: 16.5, weight: .bold))
                        .foregroundStyle(.primary)
                    Text("Create a pinned clip or reusable snippet saved locally.")
                        .font(.system(size: 11.5))
                        .foregroundStyle(.secondary)
                }
                Spacer(minLength: 8)
                Button {
                    dismiss()
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(.secondary)
                        .frame(width: 26, height: 26)
                        .background(Circle().fill(isLight ? Color.black.opacity(0.05) : Color.white.opacity(0.08)))
                }
                .buttonStyle(.plain)
                .help("Close (Esc)")
                .accessibilityLabel("Close")
            }

            TextField("Title", text: $title)
                .textFieldStyle(.plain)
                .font(.system(size: 12.5))
                .padding(.horizontal, 12)
                .frame(height: 36)
                .background(RoundedRectangle(cornerRadius: 9, style: .continuous).fill(fieldFill))
                .overlay(RoundedRectangle(cornerRadius: 9, style: .continuous).strokeBorder(fieldBorder, lineWidth: 0.85))

            Picker("Collection", selection: $selectedCollectionID) {
                Text("None").tag(UUID?.none)
                ForEach(collections) { col in
                    Text(col.name).tag(UUID?.some(col.id))
                }
            }

            TextEditor(text: $content)
                .font(.system(size: 12.5, design: .monospaced))
                .scrollContentBackground(.hidden)
                .padding(8)
                .frame(height: 170)
                .background(RoundedRectangle(cornerRadius: 9, style: .continuous).fill(fieldFill))
                .overlay(RoundedRectangle(cornerRadius: 9, style: .continuous).strokeBorder(fieldBorder, lineWidth: 0.85))

            HStack(spacing: 10) {
                Spacer()
                Button { dismiss() } label: {
                    Text("Cancel")
                        .font(.system(size: 12.5, weight: .medium))
                        .foregroundStyle(.primary.opacity(0.85))
                        .padding(.horizontal, 15)
                        .frame(height: 32)
                        .background(
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .fill(isLight ? Color(hex: "#E5E7EB").opacity(0.9) : Color.white.opacity(0.10))
                        )
                }
                .buttonStyle(.plain)
                .keyboardShortcut(.cancelAction)

                Button {
                    onSave(title, content, selectedCollectionID)
                    dismiss()
                } label: {
                    Text("Save")
                        .font(.system(size: 12.5, weight: .semibold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 16)
                        .frame(height: 32)
                        .background(
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .fill(canSave ? NotchVaultTheme.blue : NotchVaultTheme.blue.opacity(0.42))
                        )
                        .shadow(color: canSave ? NotchVaultTheme.blue.opacity(0.28) : .clear, radius: 5, y: 1.5)
                }
                .buttonStyle(.plain)
                .disabled(!canSave)
                .keyboardShortcut(.defaultAction)
            }
        }
        .padding(24)
        .frame(width: 500)
        .background(NotchVaultTheme.card(isLight: isLight))
    }
}

// MARK: - Add Secret to Encrypted Vault Sheet

private struct AddSecretSheet: View {
    private enum FocusedField: Hashable {
        case label
        case secret
    }

    private struct SecretKindOption: Identifiable {
        let title: String
        let icon: String
        var id: String { title }
    }

    private static let kindOptions: [SecretKindOption] = [
        SecretKindOption(title: "Password", icon: "lock"),
        SecretKindOption(title: "API Key", icon: "key"),
        SecretKindOption(title: "Token", icon: "ticket"),
        SecretKindOption(title: "Private Key", icon: "key.horizontal")
    ]

    @State private var title: String = ""
    @State private var secret: String = ""
    @State private var kind: String = "API Key"
    @State private var isSecretVisible: Bool = false
    @FocusState private var focusedField: FocusedField?

    let onSave: (String, String, String) -> Void
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme

    private var isLight: Bool { colorScheme == .light }
    private var trimmedTitle: String { title.trimmingCharacters(in: .whitespacesAndNewlines) }
    private var trimmedSecret: String { secret.trimmingCharacters(in: .whitespacesAndNewlines) }
    private var canSave: Bool { !trimmedTitle.isEmpty && !trimmedSecret.isEmpty }

    private var fieldFill: Color {
        isLight ? Color.white : Color(hex: "#101520")
    }

    private var fieldBorder: Color {
        isLight ? Color(hex: "#CBD5E1").opacity(0.9) : Color.white.opacity(0.14)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            // Header with live provider icon detection as user types Label
            HStack(spacing: 12) {
                VaultProviderIconView(
                    title: title,
                    maskedPreview: secret.isEmpty ? nil : SecretVault.mask(secret),
                    kindLabel: kind,
                    size: 42
                )
                .animation(.easeOut(duration: 0.16), value: title)

                VStack(alignment: .leading, spacing: 2) {
                    Text("Add Encrypted Secret")
                        .font(.system(size: 17, weight: .bold))
                        .foregroundStyle(.primary)
                    Text("Store sensitive credentials, tokens, or keys in your secure local vault.")
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                }
            }

            // LABEL field
            VStack(alignment: .leading, spacing: 6) {
                Text("LABEL")
                    .font(.system(size: 10, weight: .bold))
                    .tracking(0.5)
                    .foregroundStyle(.secondary)

                HStack(spacing: 8) {
                    Image(systemName: "tag")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(.secondary)

                    TextField("e.g., Stripe Live Key, Production DB Password", text: $title)
                        .textFieldStyle(.plain)
                        .font(.system(size: 12.5))
                        .focused($focusedField, equals: .label)

                    if trimmedTitle.isEmpty {
                        Text("Required")
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(.tertiary)
                    } else {
                        Image(systemName: "checkmark.circle.fill")
                            .font(.system(size: 12))
                            .foregroundStyle(NotchVaultTheme.mint)
                    }
                }
                .padding(.horizontal, 12)
                .frame(height: 36)
                .background(RoundedRectangle(cornerRadius: 9, style: .continuous).fill(fieldFill))
                .overlay(
                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                        .strokeBorder(
                            focusedField == .label ? NotchVaultTheme.blue : fieldBorder,
                            lineWidth: focusedField == .label ? 1.5 : 0.85
                        )
                )
                .shadow(
                    color: focusedField == .label ? NotchVaultTheme.blue.opacity(0.18) : .clear,
                    radius: 4
                )
            }

            // SECRET TYPE icon segmented control
            VStack(alignment: .leading, spacing: 6) {
                Text("SECRET TYPE")
                    .font(.system(size: 10, weight: .bold))
                    .tracking(0.5)
                    .foregroundStyle(.secondary)

                HStack(spacing: 0) {
                    ForEach(Array(Self.kindOptions.enumerated()), id: \.element.id) { index, option in
                        let isSelected = kind == option.title
                        let showDivider = index < Self.kindOptions.count - 1
                            && !isSelected
                            && kind != Self.kindOptions[index + 1].title

                        Button {
                            withAnimation(.easeOut(duration: 0.14)) {
                                kind = option.title
                            }
                        } label: {
                            HStack(spacing: 6) {
                                Image(systemName: option.icon)
                                    .font(.system(size: 11.5, weight: isSelected ? .semibold : .medium))
                                Text(option.title)
                                    .font(.system(size: 12, weight: isSelected ? .semibold : .medium))
                                    .lineLimit(1)
                            }
                            .foregroundStyle(isSelected ? .white : .primary.opacity(0.85))
                            .frame(maxWidth: .infinity)
                            .frame(height: 28)
                            .background(
                                RoundedRectangle(cornerRadius: 7, style: .continuous)
                                    .fill(isSelected ? NotchVaultTheme.blue : Color.clear)
                            )
                            .shadow(
                                color: isSelected ? NotchVaultTheme.blue.opacity(0.26) : .clear,
                                radius: 4,
                                y: 1
                            )
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(isSelected ? .isSelected : [])

                        if showDivider {
                            Rectangle()
                                .fill(Color.primary.opacity(0.10))
                                .frame(width: 0.8, height: 16)
                        }
                    }
                }
                .padding(3)
                .background(
                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                        .fill(isLight ? Color(hex: "#ECEFF4") : Color.white.opacity(0.07))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                        .strokeBorder(fieldBorder.opacity(0.75), lineWidth: 0.65)
                )
            }

            // VALUE / SECRET CONTENT field with inline Show & Paste controls
            VStack(alignment: .leading, spacing: 6) {
                Text("VALUE / SECRET CONTENT")
                    .font(.system(size: 10, weight: .bold))
                    .tracking(0.5)
                    .foregroundStyle(.secondary)

                HStack(spacing: 8) {
                    Group {
                        if isSecretVisible {
                            TextField("Paste password, token, or private key here...", text: $secret)
                                .textFieldStyle(.plain)
                                .font(.system(size: 12.5, design: secret.isEmpty ? .default : .monospaced))
                                .focused($focusedField, equals: .secret)
                        } else {
                            SecureField("Paste password, token, or private key here...", text: $secret)
                                .textFieldStyle(.plain)
                                .font(.system(size: 12.5, design: secret.isEmpty ? .default : .monospaced))
                                .focused($focusedField, equals: .secret)
                        }
                    }

                    HStack(spacing: 6) {
                        Button {
                            isSecretVisible.toggle()
                        } label: {
                            HStack(spacing: 4) {
                                Image(systemName: isSecretVisible ? "eye.slash" : "eye")
                                    .font(.system(size: 10.5, weight: .medium))
                                Text(isSecretVisible ? "Hide" : "Show")
                                    .font(.system(size: 11, weight: .medium))
                            }
                            .foregroundStyle(.primary.opacity(0.82))
                            .padding(.horizontal, 8)
                            .frame(height: 24)
                            .background(
                                RoundedRectangle(cornerRadius: 6, style: .continuous)
                                    .fill(isLight ? Color(hex: "#F1F5F9") : Color.white.opacity(0.08))
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 6, style: .continuous)
                                    .strokeBorder(fieldBorder.opacity(0.7), lineWidth: 0.6)
                            )
                        }
                        .buttonStyle(.plain)
                        .help(isSecretVisible ? "Hide secret value" : "Show secret value")
                        .accessibilityLabel(isSecretVisible ? "Hide secret value" : "Show secret value")

                        Button {
                            if let text = NSPasteboard.general.string(forType: .string), !text.isEmpty {
                                secret = text
                            }
                        } label: {
                            HStack(spacing: 4) {
                                Image(systemName: "doc.on.clipboard")
                                    .font(.system(size: 10.5, weight: .medium))
                                Text("Paste")
                                    .font(.system(size: 11, weight: .medium))
                            }
                            .foregroundStyle(.primary.opacity(0.82))
                            .padding(.horizontal, 8)
                            .frame(height: 24)
                            .background(
                                RoundedRectangle(cornerRadius: 6, style: .continuous)
                                    .fill(isLight ? Color(hex: "#F1F5F9") : Color.white.opacity(0.08))
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 6, style: .continuous)
                                    .strokeBorder(fieldBorder.opacity(0.7), lineWidth: 0.6)
                            )
                        }
                        .buttonStyle(.plain)
                        .help("Paste from clipboard")
                        .accessibilityLabel("Paste secret from clipboard")
                    }
                }
                .padding(.leading, 12)
                .padding(.trailing, 7)
                .frame(height: 38)
                .background(RoundedRectangle(cornerRadius: 9, style: .continuous).fill(fieldFill))
                .overlay(
                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                        .strokeBorder(
                            focusedField == .secret ? NotchVaultTheme.blue : fieldBorder,
                            lineWidth: focusedField == .secret ? 1.5 : 0.85
                        )
                )
                .shadow(
                    color: focusedField == .secret ? NotchVaultTheme.blue.opacity(0.20) : .clear,
                    radius: 4.5
                )
            }

            // Emerald AES-256-GCM Security Banner
            HStack(alignment: .top, spacing: 9) {
                Image(systemName: "shield.lefthalf.filled")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(NotchVaultTheme.mint)
                    .padding(.top, 1)

                VStack(alignment: .leading, spacing: 2) {
                    Text("Encrypted with AES-256-GCM using your macOS Keychain.")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(isLight ? Color(hex: "#065F46") : Color(hex: "#6EE7B7"))
                    Text("Never transmitted. Fully offline, hardware-bound, and local-only.")
                        .font(.system(size: 11))
                        .foregroundStyle(isLight ? Color(hex: "#047857").opacity(0.85) : Color(hex: "#A7F3D0").opacity(0.75))
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .background(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(NotchVaultTheme.mint.opacity(isLight ? 0.09 : 0.12))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .strokeBorder(NotchVaultTheme.mint.opacity(isLight ? 0.28 : 0.30), lineWidth: 0.75)
            )

            // Footer Actions
            HStack(spacing: 10) {
                Spacer()

                Button {
                    dismiss()
                } label: {
                    Text("Cancel")
                        .font(.system(size: 12.5, weight: .medium))
                        .foregroundStyle(.primary.opacity(0.85))
                        .padding(.horizontal, 15)
                        .frame(height: 32)
                        .background(
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .fill(isLight ? Color(hex: "#E5E7EB").opacity(0.9) : Color.white.opacity(0.10))
                        )
                }
                .buttonStyle(.plain)
                .keyboardShortcut(.cancelAction)

                Button {
                    onSave(trimmedTitle, secret, kind)
                    dismiss()
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "lock.fill")
                            .font(.system(size: 11.5, weight: .semibold))
                        Text("Encrypt & Save")
                            .font(.system(size: 12.5, weight: .semibold))
                    }
                    .foregroundStyle(.white)
                    .padding(.horizontal, 15)
                    .frame(height: 32)
                    .background(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .fill(canSave ? NotchVaultTheme.blue : NotchVaultTheme.blue.opacity(0.42))
                    )
                    .shadow(
                        color: canSave ? NotchVaultTheme.blue.opacity(0.28) : .clear,
                        radius: 5,
                        y: 1.5
                    )
                }
                .buttonStyle(.plain)
                .disabled(!canSave)
                .keyboardShortcut(.defaultAction)
            }
        }
        .padding(24)
        .frame(width: 520)
        .background(NotchVaultTheme.card(isLight: isLight))
        .onAppear {
            focusedField = .label
        }
    }
}

// MARK: - Full Multi-Profile Collection Catalog Sheet

private struct CollectionCatalogSheet: View {
    @ObservedObject var store: ClipboardStore
    @State private var selectedNames: Set<String>
    @State private var query: String = ""
    @FocusState private var isSearchFocused: Bool
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme

    private var isLight: Bool { colorScheme == .light }
    private var fieldFill: Color { isLight ? Color.white : Color(hex: "#101520") }
    private var fieldBorder: Color { isLight ? Color(hex: "#CBD5E1").opacity(0.9) : Color.white.opacity(0.14) }
    private var subtleFill: Color { isLight ? Color(hex: "#F1F5F9") : Color.white.opacity(0.06) }

    init(store: ClipboardStore) {
        self.store = store
        _selectedNames = State(initialValue: Set(store.collections.map { $0.name.lowercased() }))
    }

    private var recommendedNames: Set<String> {
        ClipboardCollection.recommendedNames(for: store.activeProfile)
    }

    private var filteredSections: [CollectionCatalogSection] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return ClipboardCollection.catalogSections }
        return ClipboardCollection.catalogSections.compactMap { section in
            let matches = section.collections.filter { col in
                col.name.localizedCaseInsensitiveContains(trimmed) ||
                SmartCollectionMatcher.ruleSummary(for: col.name).localizedCaseInsensitiveContains(trimmed) ||
                section.title.localizedCaseInsensitiveContains(trimmed)
            }
            guard !matches.isEmpty else { return nil }
            return CollectionCatalogSection(id: section.id, title: section.title, profile: section.profile, collections: matches)
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Header
            HStack(spacing: 12) {
                ZStack {
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(NotchVaultTheme.blue.opacity(isLight ? 0.12 : 0.20))
                        .frame(width: 38, height: 38)
                        .overlay(
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .strokeBorder(NotchVaultTheme.blue.opacity(isLight ? 0.22 : 0.34), lineWidth: 0.75)
                        )
                    Image(systemName: "square.grid.2x2.fill")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(NotchVaultTheme.blue)
                }

                VStack(alignment: .leading, spacing: 2) {
                    Text("Manage Collections")
                        .font(.system(size: 16.5, weight: .bold))
                        .foregroundStyle(.primary)
                    Text("Pick any categories from any profile. \(store.activeProfile.rawValue) picks are marked Recommended.")
                        .font(.system(size: 11.5))
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                }

                Spacer(minLength: 8)

                Button {
                    dismiss()
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(.secondary)
                        .frame(width: 26, height: 26)
                        .background(
                            Circle()
                                .fill(isLight ? Color.black.opacity(0.05) : Color.white.opacity(0.08))
                        )
                }
                .buttonStyle(.plain)
                .help("Close (Esc)")
                .accessibilityLabel("Close")
            }
            .padding(.horizontal, 22)
            .padding(.top, 20)
            .padding(.bottom, 14)

            // Search & Quick Presets Row
            HStack(spacing: 8) {
                HStack(spacing: 7) {
                    Image(systemName: "magnifyingglass")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(isSearchFocused ? NotchVaultTheme.blue : .secondary)
                    TextField("Search all categories…", text: $query)
                        .textFieldStyle(.plain)
                        .font(.system(size: 12.5))
                        .focused($isSearchFocused)
                    if !query.isEmpty {
                        Button { query = "" } label: {
                            Image(systemName: "xmark.circle.fill")
                                .font(.system(size: 12))
                                .foregroundStyle(.secondary)
                        }
                        .buttonStyle(.plain)
                        .help("Clear category search")
                        .accessibilityLabel("Clear category search")
                    }
                }
                .padding(.horizontal, 11)
                .frame(height: 34)
                .background(RoundedRectangle(cornerRadius: 9, style: .continuous).fill(fieldFill))
                .overlay(
                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                        .strokeBorder(
                            isSearchFocused ? NotchVaultTheme.blue : fieldBorder,
                            lineWidth: isSearchFocused ? 1.5 : 0.85
                        )
                )
                .shadow(color: isSearchFocused ? NotchVaultTheme.blue.opacity(0.18) : .clear, radius: 4)

                catalogPresetButton(
                    "Recommended",
                    icon: "sparkles",
                    isHighlighted: selectedNames == recommendedNames
                ) {
                    selectedNames = recommendedNames
                }

                catalogPresetButton(
                    "All",
                    isHighlighted: selectedNames.count == ClipboardCollection.allCatalogCollections.count
                ) {
                    selectedNames = Set(ClipboardCollection.allCatalogCollections.map { $0.name.lowercased() })
                }

                catalogPresetButton("Clear", isHighlighted: false) {
                    selectedNames.removeAll()
                }
            }
            .padding(.horizontal, 22)
            .padding(.bottom, 12)

            Divider().opacity(isLight ? 0.6 : 0.35)

            // Scrollable Category List
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    ForEach(filteredSections) { section in
                        VStack(alignment: .leading, spacing: 7) {
                            HStack(spacing: 7) {
                                Text(section.title.uppercased())
                                    .font(.system(size: 10, weight: .bold))
                                    .tracking(0.55)
                                    .foregroundStyle(.secondary)
                                if section.profile == store.activeProfile {
                                    Text("Recommended Profile")
                                        .font(.system(size: 9.5, weight: .semibold))
                                        .foregroundStyle(NotchVaultTheme.blue)
                                        .padding(.horizontal, 7)
                                        .padding(.vertical, 2)
                                        .background(NotchVaultTheme.blue.opacity(isLight ? 0.11 : 0.18), in: Capsule())
                                }
                                Spacer()
                            }

                            VStack(spacing: 5) {
                                ForEach(section.collections) { col in
                                    let key = col.name.lowercased()
                                    let isSelected = selectedNames.contains(key)
                                    let isRec = recommendedNames.contains(key)
                                    let matchCount = store.potentialItemCount(for: col)
                                    let tint = Color(hex: col.colorHex)

                                    Button {
                                        if isSelected {
                                            selectedNames.remove(key)
                                        } else {
                                            selectedNames.insert(key)
                                        }
                                    } label: {
                                        HStack(spacing: 11) {
                                            ZStack {
                                                RoundedRectangle(cornerRadius: 8, style: .continuous)
                                                    .fill(tint.opacity(isLight ? 0.13 : 0.20))
                                                    .frame(width: 30, height: 30)
                                                Image(systemName: col.icon)
                                                    .font(.system(size: 13, weight: .semibold))
                                                    .foregroundStyle(tint)
                                            }

                                            VStack(alignment: .leading, spacing: 1.5) {
                                                HStack(spacing: 6) {
                                                    Text(col.name)
                                                        .font(.system(size: 12.5, weight: .semibold))
                                                        .foregroundStyle(.primary)
                                                    if isRec {
                                                        Text("Recommended")
                                                            .font(.system(size: 9, weight: .semibold))
                                                            .foregroundStyle(NotchVaultTheme.blue)
                                                            .padding(.horizontal, 6)
                                                            .padding(.vertical, 1)
                                                            .background(NotchVaultTheme.blue.opacity(isLight ? 0.10 : 0.18), in: Capsule())
                                                    }
                                                }
                                                Text(SmartCollectionMatcher.ruleSummary(for: col.name))
                                                    .font(.system(size: 11))
                                                    .foregroundStyle(.secondary)
                                                    .lineLimit(1)
                                            }

                                            Spacer(minLength: 8)

                                            if matchCount > 0 {
                                                Text("\(matchCount)")
                                                    .font(.system(size: 10.5, weight: .bold, design: .rounded))
                                                    .foregroundStyle(.primary.opacity(0.78))
                                                    .padding(.horizontal, 7)
                                                    .padding(.vertical, 2)
                                                    .background(Capsule().fill(isLight ? Color.black.opacity(0.06) : Color.white.opacity(0.11)))
                                            }

                                            Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                                                .font(.system(size: 17))
                                                .foregroundStyle(isSelected ? NotchVaultTheme.blue : Color.secondary.opacity(0.40))
                                        }
                                        .padding(.horizontal, 11)
                                        .padding(.vertical, 8)
                                        .background(
                                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                                .fill(isSelected ? NotchVaultTheme.blue.opacity(isLight ? 0.08 : 0.14) : subtleFill)
                                        )
                                        .overlay(
                                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                                .strokeBorder(
                                                    isSelected ? NotchVaultTheme.blue.opacity(isLight ? 0.40 : 0.48) : fieldBorder.opacity(0.55),
                                                    lineWidth: isSelected ? 1.0 : 0.7
                                                )
                                        )
                                        .contentShape(Rectangle())
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                        }
                    }
                }
                .padding(.horizontal, 22)
                .padding(.vertical, 14)
            }
            .frame(maxHeight: 380)

            Divider().opacity(isLight ? 0.6 : 0.35)

            // Footer
            HStack(spacing: 10) {
                Text("\(selectedNames.count) of \(ClipboardCollection.allCatalogCollections.count) selected · empty ones stay hidden")
                    .font(.system(size: 11.5))
                    .foregroundStyle(.secondary)

                Spacer()

                Button {
                    dismiss()
                } label: {
                    Text("Cancel")
                        .font(.system(size: 12.5, weight: .medium))
                        .foregroundStyle(.primary.opacity(0.88))
                        .padding(.horizontal, 15)
                        .frame(height: 32)
                        .background(
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .fill(isLight ? Color(hex: "#E5E7EB").opacity(0.9) : Color.white.opacity(0.10))
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .strokeBorder(fieldBorder.opacity(0.6), lineWidth: 0.7)
                        )
                }
                .buttonStyle(.plain)
                .keyboardShortcut(.cancelAction)

                Button {
                    store.applySelectedCollections(names: selectedNames)
                    dismiss()
                } label: {
                    Text("Save Changes")
                        .font(.system(size: 12.5, weight: .semibold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 16)
                        .frame(height: 32)
                        .background(
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .fill(NotchVaultTheme.blue)
                        )
                        .shadow(color: NotchVaultTheme.blue.opacity(0.28), radius: 5, y: 1.5)
                }
                .buttonStyle(.plain)
                .keyboardShortcut(.defaultAction)
            }
            .padding(.horizontal, 22)
            .padding(.vertical, 14)
        }
        .frame(width: 600)
        .background(NotchVaultTheme.card(isLight: isLight))
    }

    private func catalogPresetButton(
        _ title: String,
        icon: String? = nil,
        isHighlighted: Bool,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: 5) {
                if let icon {
                    Image(systemName: icon)
                        .font(.system(size: 10.5, weight: .semibold))
                }
                Text(title)
                    .font(.system(size: 11.5, weight: .semibold))
                    .lineLimit(1)
            }
            .foregroundStyle(isHighlighted ? NotchVaultTheme.blue : .primary.opacity(0.88))
            .padding(.horizontal, 11)
            .frame(height: 34)
            .background(
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .fill(isHighlighted ? NotchVaultTheme.blue.opacity(isLight ? 0.11 : 0.18) : subtleFill)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .strokeBorder(
                        isHighlighted ? NotchVaultTheme.blue.opacity(0.45) : fieldBorder.opacity(0.8),
                        lineWidth: isHighlighted ? 1.0 : 0.75
                    )
            )
            .contentShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
        }
        .buttonStyle(.plain)
    }
}
