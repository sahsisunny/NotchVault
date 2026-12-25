import SwiftUI
import NotchVaultCore

/// Calm, native macOS Dashboard overview used as the default landing screen.
/// Displays 100% real local clipboard metrics, recent clips, active collections, and shortcuts.
public struct DashboardView: View {
    @ObservedObject var store: ClipboardStore
    var onNavigate: (WorkspaceRoute) -> Void
    var onSelectClip: (ClipboardItem) -> Void
    var onManageCollections: () -> Void
    var onNewClip: () -> Void

    @Environment(\.colorScheme) private var colorScheme

    private var isLight: Bool { colorScheme == .light }

    private var cardBackground: Color {
        NotchVaultTheme.card(isLight: isLight)
    }

    private var cardBorder: Color {
        NotchVaultTheme.cardBorder(isLight: isLight)
    }

    private var regularItems: [ClipboardItem] {
        store.items.filter { !$0.isVaultSecret }
    }

    private var pinnedCount: Int {
        regularItems.filter(\.isPinned).count
    }

    private var vaultCount: Int {
        store.items.filter(\.isVaultSecret).count
    }

    private var todayCount: Int {
        let cal = Calendar.current
        return regularItems.filter { cal.isDateInToday($0.timestamp) }.count
    }

    private var activeCollections: [ClipboardCollection] {
        store.nonEmptyVisibleCollections
            .sorted { store.itemCount(in: $0) > store.itemCount(in: $1) }
    }

    private var greeting: String {
        let hour = Calendar.current.component(.hour, from: Date())
        if hour < 12 { return "Good morning" }
        if hour < 17 { return "Good afternoon" }
        return "Good evening"
    }

    private var typeBreakdown: [(label: String, count: Int, color: Color)] {
        let buckets: [(String, ContentFilterGroup, Color)] = [
            ("Media", .media, Color(hex: "#FF375F")),
            ("Code", .code, Color(hex: "#5E5CE6")),
            ("Web", .web, Color(hex: "#0A84FF")),
            ("Data", .data, Color(hex: "#30D158")),
            ("Files & Text", .system, Color(hex: "#FF9F0A"))
        ]
        return buckets
            .map { name, group, color in
                (name, regularItems.filter { $0.kind.filterGroup == group }.count, color)
            }
            .filter { $0.count > 0 }
    }

    public init(
        store: ClipboardStore,
        onNavigate: @escaping (WorkspaceRoute) -> Void,
        onSelectClip: @escaping (ClipboardItem) -> Void,
        onManageCollections: @escaping () -> Void,
        onNewClip: @escaping () -> Void
    ) {
        self.store = store
        self.onNavigate = onNavigate
        self.onSelectClip = onSelectClip
        self.onManageCollections = onManageCollections
        self.onNewClip = onNewClip
    }

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                headerSection

                statsStrip

                HStack(alignment: .top, spacing: 14) {
                    recentActivityCard
                        .frame(maxWidth: .infinity)

                    VStack(spacing: 14) {
                        topCollectionsCard
                        shortcutsCard
                    }
                    .frame(width: 288)
                }

                if !typeBreakdown.isEmpty {
                    typeBreakdownCard
                }
            }
            .padding(18)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .background(NotchVaultTheme.canvas(isLight: isLight))
        .navigationTitle("Dashboard")
    }

    // MARK: - Header
    private var headerSection: some View {
        HStack(alignment: .center, spacing: 12) {
            NotchVaultPrismBadge(size: 40)
            VStack(alignment: .leading, spacing: 2) {
                Text(greeting)
                    .font(.system(size: 22, weight: .bold))
                    .foregroundStyle(.primary)
                Text("\(regularItems.count) clips stored locally · \(todayCount) captured today · Zero cloud uploads")
                    .font(.system(size: 12.5))
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Button {
                store.toggleMonitoring()
            } label: {
                HStack(spacing: 6) {
                    Circle()
                        .fill(store.settings.isMonitoringPaused ? NotchVaultTheme.amber : NotchVaultTheme.mint)
                        .frame(width: 8, height: 8)
                    Text(store.settings.isMonitoringPaused ? "Monitoring Paused" : "Monitoring Active")
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundStyle(.primary)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 6.5)
                .background(cardBackground, in: Capsule(style: .continuous))
                .overlay(Capsule().strokeBorder(cardBorder, lineWidth: 0.7))
            }
            .buttonStyle(.plain)
            .help("Click to pause or resume clipboard monitoring")
        }
    }

    // MARK: - 4-Card KPI Strip
    private var statsStrip: some View {
        HStack(spacing: 12) {
            statCard(
                title: "All Clips",
                value: "\(regularItems.count)",
                subtitle: "+\(todayCount) today",
                icon: "clock.fill",
                color: NotchVaultTheme.blue
            ) {
                onNavigate(.history)
            }

            statCard(
                title: "Pinned",
                value: "\(pinnedCount)",
                subtitle: "Quick access",
                icon: "pin.fill",
                color: NotchVaultTheme.amber
            ) {
                onNavigate(.pinned)
            }

            statCard(
                title: "Vault Secrets",
                value: "\(vaultCount)",
                subtitle: "AES-256-GCM",
                icon: "lock.shield.fill",
                color: NotchVaultTheme.mint
            ) {
                onNavigate(.vault)
            }

            statCard(
                title: "Collections",
                value: "\(activeCollections.count)",
                subtitle: "\(store.collections.count) enabled",
                icon: "square.grid.2x2.fill",
                color: NotchVaultTheme.indigo
            ) {
                onNavigate(.collections)
            }
        }
    }

    private func statCard(
        title: String,
        value: String,
        subtitle: String,
        icon: String,
        color: Color,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: 12) {
                badgeIcon(icon, color: color, size: 32)
                VStack(alignment: .leading, spacing: 1) {
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Text(value)
                            .font(.system(size: 20, weight: .bold, design: .rounded))
                            .foregroundStyle(.primary)
                        Text(title)
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                    Text(subtitle)
                        .font(.system(size: 10.5))
                        .foregroundStyle(.tertiary)
                        .lineLimit(1)
                }
                Spacer(minLength: 4)
                Image(systemName: "chevron.right")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(.tertiary)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(cardBackground, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(cardBorder, lineWidth: 0.75))
            .shadow(color: .black.opacity(isLight ? 0.03 : 0.18), radius: 4, y: 1.5)
        }
        .buttonStyle(.plain)
    }

    // MARK: - Recent Activity Card
    private var recentActivityCard: some View {
        let recent = Array(regularItems.prefix(8))
        return cardContainer {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text("Recent Activity")
                        .font(.system(size: 14, weight: .semibold))
                    Spacer()
                    Button("See All") {
                        onNavigate(.history)
                    }
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(NotchVaultTheme.blue)
                    .buttonStyle(.plain)
                }

                if recent.isEmpty {
                    VStack(spacing: 8) {
                        Image(systemName: "doc.on.clipboard")
                            .font(.system(size: 26))
                            .foregroundStyle(.tertiary)
                        Text("No clips captured yet")
                            .font(.callout.weight(.medium))
                        Text("Copy text, code, links, images, or files to get started.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Button("Create Clip") { onNewClip() }
                            .nativeGlassProminentButton()
                            .controlSize(.small)
                            .padding(.top, 4)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 28)
                } else {
                    VStack(spacing: 4) {
                        ForEach(recent) { item in
                            Button {
                                onSelectClip(item)
                            } label: {
                                HStack(spacing: 10) {
                                    recentThumbnail(item)
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(item.displayTitle)
                                            .font(.system(size: 12.5, weight: .medium, design: item.kind == .plainText || item.kind == .fileReference || item.isSnippet ? .default : .monospaced))
                                            .foregroundStyle(.primary)
                                            .lineLimit(1)
                                        HStack(spacing: 4) {
                                            if let sourceSymbol = ClipboardSourceResolver.symbolName(for: item) {
                                                Image(systemName: sourceSymbol)
                                                    .font(.system(size: 9.5, weight: .medium))
                                                    .foregroundStyle(NotchVaultTheme.cyan)
                                            }
                                            if let app = item.sourceApp {
                                                Text(app)
                                                Text("·")
                                            }
                                            Text(item.kind.rawValue)
                                        }
                                        .font(.system(size: 10.5))
                                        .foregroundStyle(.secondary)
                                        .lineLimit(1)
                                    }
                                    Spacer(minLength: 6)
                                    Text(item.relativeTimeLabel())
                                        .font(.system(size: 10.5))
                                        .foregroundStyle(.tertiary)
                                        .fixedSize()
                                }
                                .padding(.horizontal, 8)
                                .padding(.vertical, 7)
                                .background(
                                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                                        .fill(isLight ? Color.black.opacity(0.025) : Color.white.opacity(0.04))
                                )
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
        }
    }

    @ViewBuilder
    private func recentThumbnail(_ item: ClipboardItem) -> some View {
        let isPDF = item.kind == .fileReference && item.filePaths?.count == 1 && ClipboardIntelligence.isPDFPath(item.filePaths![0])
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
                .overlay(RoundedRectangle(cornerRadius: 7).strokeBorder(cardBorder, lineWidth: 0.7))
        } else if isPDF {
            badgeIcon("doc.richtext.fill", color: Color(hex: "#FF3B30"), size: 30)
        } else {
            badgeIcon(item.kind.systemImage, color: item.kind.badgeColor, size: 30)
        }
    }

    // MARK: - Top Collections Card
    private var topCollectionsCard: some View {
        let top = Array(activeCollections.prefix(5))
        let maxCount = max(1, top.map { store.itemCount(in: $0) }.max() ?? 1)
        return cardContainer {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text("Top Collections")
                        .font(.system(size: 14, weight: .semibold))
                    Spacer()
                    Button("Manage") {
                        onManageCollections()
                    }
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(NotchVaultTheme.blue)
                    .buttonStyle(.plain)
                }

                if top.isEmpty {
                    Text("Copy items to populate your collections automatically.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .padding(.vertical, 8)
                } else {
                    VStack(spacing: 10) {
                        ForEach(top) { col in
                            let count = store.itemCount(in: col)
                            let tint = Color(hex: col.colorHex)
                            Button {
                                onNavigate(.collection(col.id))
                            } label: {
                                VStack(spacing: 5) {
                                    HStack(spacing: 8) {
                                        badgeIcon(col.icon, color: tint, size: 22)
                                        Text(col.name)
                                            .font(.system(size: 12.5, weight: .medium))
                                            .foregroundStyle(.primary)
                                            .lineLimit(1)
                                        Spacer()
                                        Text("\(count)")
                                            .font(.system(size: 11, weight: .semibold, design: .rounded))
                                            .foregroundStyle(.secondary)
                                    }
                                    GeometryReader { geo in
                                        ZStack(alignment: .leading) {
                                            Capsule().fill(Color.primary.opacity(0.07))
                                            Capsule()
                                                .fill(tint)
                                                .frame(width: max(8, geo.size.width * CGFloat(count) / CGFloat(maxCount)))
                                        }
                                    }
                                    .frame(height: 4)
                                }
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
        }
    }

    // MARK: - Shortcuts & Privacy Card
    private var shortcutsCard: some View {
        cardContainer {
            VStack(alignment: .leading, spacing: 10) {
                Text("Quick Shortcuts")
                    .font(.system(size: 14, weight: .semibold))
                shortcutRow("Quick Search Popup", keys: "⌘⇧V")
                shortcutRow("Open Workspace", keys: "⌘⇧Space")
                shortcutRow("Search Current List", keys: "⌘F")
                Divider()
                HStack(spacing: 6) {
                    Image(systemName: "checkmark.shield.fill")
                        .font(.system(size: 11.5))
                        .foregroundStyle(NotchVaultTheme.mint)
                    Text(store.settings.enableAppleIntelligence ? "On-device AI & Keychain Vault active" : "Local storage & Keychain Vault active")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }
        }
    }

    private func shortcutRow(_ label: String, keys: String) -> some View {
        HStack {
            Text(label)
                .font(.system(size: 12))
                .foregroundStyle(.secondary)
            Spacer()
            Text(keys)
                .font(.system(size: 10, weight: .semibold, design: .monospaced))
                .foregroundStyle(.primary)
                .padding(.horizontal, 7)
                .padding(.vertical, 2.5)
                .background(Color.primary.opacity(0.07), in: RoundedRectangle(cornerRadius: 5, style: .continuous))
        }
    }

    // MARK: - Clipboard Breakdown Card
    private var typeBreakdownCard: some View {
        let total = max(1, typeBreakdown.reduce(0) { $0 + $1.count })
        return cardContainer {
            VStack(alignment: .leading, spacing: 10) {
                Text("Clipboard Breakdown")
                    .font(.system(size: 14, weight: .semibold))
                GeometryReader { geo in
                    HStack(spacing: 2) {
                        ForEach(typeBreakdown, id: \.label) { entry in
                            RoundedRectangle(cornerRadius: 3, style: .continuous)
                                .fill(entry.color)
                                .frame(width: max(6, (geo.size.width - CGFloat(max(0, typeBreakdown.count - 1) * 2)) * CGFloat(entry.count) / CGFloat(total)))
                        }
                    }
                }
                .frame(height: 8)
                HStack(spacing: 16) {
                    ForEach(typeBreakdown, id: \.label) { entry in
                        HStack(spacing: 6) {
                            Circle().fill(entry.color).frame(width: 8, height: 8)
                            Text(entry.label)
                                .font(.system(size: 11.5, weight: .medium))
                                .foregroundStyle(.secondary)
                            Text("\(entry.count)")
                                .font(.system(size: 11, weight: .semibold, design: .rounded))
                                .foregroundStyle(.primary)
                        }
                    }
                    Spacer()
                }
            }
        }
    }

    // MARK: - Shared Helpers
    private func cardContainer<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        content()
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(cardBackground, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(cardBorder, lineWidth: 0.75))
            .shadow(color: .black.opacity(isLight ? 0.03 : 0.18), radius: 4, y: 1.5)
    }

    private func badgeIcon(_ systemName: String, color: Color, size: CGFloat) -> some View {
        let radius = size * 0.27
        return ZStack {
            RoundedRectangle(cornerRadius: radius, style: .continuous)
                .fill(LinearGradient(colors: [color.opacity(0.92), color], startPoint: .top, endPoint: .bottom))
                .frame(width: size, height: size)
                .overlay(RoundedRectangle(cornerRadius: radius).strokeBorder(Color.white.opacity(0.24), lineWidth: 0.5))
                .shadow(color: .black.opacity(0.10), radius: 1, y: 0.5)
            Image(systemName: systemName)
                .font(.system(size: size * 0.52, weight: .semibold))
                .foregroundStyle(.white)
        }
    }
}
