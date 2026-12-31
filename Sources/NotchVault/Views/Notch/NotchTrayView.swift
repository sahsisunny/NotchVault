import AppKit
import NotchVaultCore
import SwiftUI

public struct NotchTrayView: View {
    public let items: [TrayItem]
    public let isDropTargeted: Bool
    public let isLight: Bool
    public let compact: Bool
    public let loadImage: (String) -> NSImage?
    public let onCopy: (TrayItem) -> Void
    public let onRemove: (TrayItem) -> Void
    public let onClearAll: () -> Void
    public let onRevealInFinder: (TrayItem) -> Void
    public let onQuickLook: (TrayItem) -> Void

    @State private var hoveredItemID: UUID?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public init(
        items: [TrayItem],
        isDropTargeted: Bool,
        isLight: Bool,
        compact: Bool,
        loadImage: @escaping (String) -> NSImage?,
        onCopy: @escaping (TrayItem) -> Void,
        onRemove: @escaping (TrayItem) -> Void,
        onClearAll: @escaping () -> Void,
        onRevealInFinder: @escaping (TrayItem) -> Void,
        onQuickLook: @escaping (TrayItem) -> Void
    ) {
        self.items = items
        self.isDropTargeted = isDropTargeted
        self.isLight = isLight
        self.compact = compact
        self.loadImage = loadImage
        self.onCopy = onCopy
        self.onRemove = onRemove
        self.onClearAll = onClearAll
        self.onRevealInFinder = onRevealInFinder
        self.onQuickLook = onQuickLook
    }

    private var cardFill: Color {
        isLight ? Color.white : Color(hex: "#171D2B")
    }

    private var cardHoverFill: Color {
        isLight ? Color(hex: "#F8FAFF") : Color(hex: "#1E2638")
    }

    private var cardBorder: Color {
        isLight ? Color(hex: "#CBD5E1").opacity(0.75) : Color.white.opacity(0.09)
    }

    private var cardHoverBorder: Color {
        isLight ? NotchVaultTheme.blue.opacity(0.35) : Color.white.opacity(0.20)
    }

    private var primaryText: Color {
        isLight ? Color(hex: "#0F172A") : Color.white.opacity(0.95)
    }

    private var secondaryText: Color {
        isLight ? Color(hex: "#64748B") : Color.white.opacity(0.55)
    }

    private var pillFill: Color {
        isLight ? Color(hex: "#E2E8F0").opacity(0.85) : Color.white.opacity(0.10)
    }

    public var body: some View {
        Group {
            if items.isEmpty {
                emptyDropZone
            } else {
                populatedTray
            }
        }
        .animation(reduceMotion ? nil : NotchVaultMotion.crisp, value: isDropTargeted)
    }

    private var emptyDropZone: some View {
        let shape = RoundedRectangle(cornerRadius: compact ? 10 : 12, style: .continuous)
        return VStack(spacing: compact ? 6 : 8) {
            ZStack {
                Circle()
                    .fill(
                        isDropTargeted
                            ? NotchVaultTheme.blue.opacity(isLight ? 0.16 : 0.28)
                            : pillFill
                    )
                    .frame(width: compact ? 36 : 42, height: compact ? 36 : 42)

                Image(systemName: "tray.and.arrow.down.fill")
                    .font(.system(size: compact ? 15 : 17, weight: .semibold))
                    .foregroundStyle(isDropTargeted ? NotchVaultTheme.blue : secondaryText)
            }

            VStack(spacing: 2) {
                Text(isDropTargeted ? "Release to park in tray" : "Drop files, images, links, or text")
                    .font(.system(size: compact ? 11.5 : 12, weight: .semibold))
                    .foregroundStyle(isDropTargeted ? NotchVaultTheme.blue : primaryText)
                    .multilineTextAlignment(.center)

                Text("Park items temporarily and drag them out into any app.")
                    .font(.system(size: compact ? 10 : 10.5))
                    .foregroundStyle(secondaryText)
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, compact ? 14 : 20)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(
            shape.fill(
                isDropTargeted
                    ? NotchVaultTheme.blue.opacity(isLight ? 0.08 : 0.15)
                    : cardFill.opacity(isLight ? 0.80 : 0.65)
            )
        )
        .overlay(
            shape.strokeBorder(
                isDropTargeted ? NotchVaultTheme.blue : cardBorder,
                style: StrokeStyle(lineWidth: isDropTargeted ? 1.5 : 1.0, dash: [5, 4])
            )
        )
    }

    private var populatedTray: some View {
        let shape = RoundedRectangle(cornerRadius: compact ? 10 : 12, style: .continuous)
        return VStack(spacing: compact ? 6 : 8) {
            HStack(spacing: 6) {
                HStack(spacing: 5) {
                    Text("\(items.count) parked")
                        .font(.system(size: compact ? 10 : 10.5, weight: .semibold))
                        .foregroundStyle(secondaryText)
                        .monospacedDigit()
                        .padding(.horizontal, 7)
                        .padding(.vertical, 2.5)
                        .background(Capsule(style: .continuous).fill(pillFill))

                    if isDropTargeted {
                        Text("Drop to add")
                            .font(.system(size: compact ? 9.5 : 10, weight: .semibold))
                            .foregroundStyle(NotchVaultTheme.blue)
                            .padding(.horizontal, 7)
                            .padding(.vertical, 2.5)
                            .background(
                                Capsule(style: .continuous)
                                    .fill(NotchVaultTheme.blue.opacity(isLight ? 0.12 : 0.22))
                            )
                            .transition(.opacity.combined(with: .scale(scale: 0.94)))
                    }
                }

                Spacer(minLength: 4)

                Button(action: onClearAll) {
                    Text("Clear Tray")
                        .font(.system(size: compact ? 10 : 10.5, weight: .medium))
                        .foregroundStyle(secondaryText)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(Capsule(style: .continuous).fill(pillFill))
                }
                .buttonStyle(.plain)
                .help("Remove all items from tray")
            }

            ScrollView(showsIndicators: false) {
                VStack(spacing: compact ? 5.5 : 7) {
                    ForEach(items) { item in
                        NotchTrayRowView(
                            item: item,
                            isHovered: hoveredItemID == item.id,
                            isLight: isLight,
                            compact: compact,
                            cardFill: cardFill,
                            cardHoverFill: cardHoverFill,
                            cardBorder: cardBorder,
                            cardHoverBorder: cardHoverBorder,
                            primaryText: primaryText,
                            secondaryText: secondaryText,
                            loadImage: loadImage,
                            onCopy: { onCopy(item) },
                            onRemove: { onRemove(item) },
                            onRevealInFinder: { onRevealInFinder(item) },
                            onQuickLook: { onQuickLook(item) }
                        )
                        .onHover { hovering in
                            withAnimation(reduceMotion ? nil : .easeOut(duration: 0.14)) {
                                if hovering {
                                    hoveredItemID = item.id
                                } else if hoveredItemID == item.id {
                                    hoveredItemID = nil
                                }
                            }
                        }
                    }
                }
                .padding(.vertical, 1)
            }
            .frame(maxHeight: .infinity)
        }
        .overlay {
            if isDropTargeted {
                shape
                    .fill(NotchVaultTheme.blue.opacity(isLight ? 0.06 : 0.12))
                    .overlay(
                        shape.strokeBorder(
                            NotchVaultTheme.blue,
                            style: StrokeStyle(lineWidth: 1.5, dash: [5, 4])
                        )
                    )
                    .allowsHitTesting(false)
                    .transition(.opacity)
            }
        }
    }
}

private struct NotchTrayRowView: View {
    let item: TrayItem
    let isHovered: Bool
    let isLight: Bool
    let compact: Bool
    let cardFill: Color
    let cardHoverFill: Color
    let cardBorder: Color
    let cardHoverBorder: Color
    let primaryText: Color
    let secondaryText: Color
    let loadImage: (String) -> NSImage?
    let onCopy: () -> Void
    let onRemove: () -> Void
    let onRevealInFinder: () -> Void
    let onQuickLook: () -> Void

    private var fileExists: Bool {
        item.kind == .file && item.fileExists
    }

    private var fileMissing: Bool {
        item.kind == .file && !item.fileExists
    }

    var body: some View {
        HStack(spacing: compact ? 8 : 10) {
            thumbnail

            VStack(alignment: .leading, spacing: compact ? 1.5 : 2) {
                Text(item.title)
                    .font(.system(size: compact ? 11.25 : 11.75, weight: .medium))
                    .foregroundStyle(fileMissing ? primaryText.opacity(0.65) : primaryText)
                    .lineLimit(1)

                HStack(spacing: 4) {
                    Text(item.subtitle)
                        .font(.system(size: compact ? 9.5 : 10))
                        .foregroundStyle(secondaryText)
                        .lineLimit(1)

                    if fileMissing {
                        HStack(spacing: 2.5) {
                            Image(systemName: "exclamationmark.triangle.fill")
                                .font(.system(size: 8.5, weight: .semibold))
                            Text("Missing")
                                .font(.system(size: 9, weight: .semibold))
                        }
                        .foregroundStyle(NotchVaultTheme.amber)
                        .padding(.horizontal, 5)
                        .padding(.vertical, 1)
                        .background(
                            Capsule(style: .continuous)
                                .fill(NotchVaultTheme.amber.opacity(isLight ? 0.14 : 0.22))
                        )
                        .fixedSize()
                    }
                }
            }

            Spacer(minLength: 4)

            HStack(spacing: compact ? 1.5 : 2.5) {
                if isHovered && fileExists {
                    trayActionButton(
                        systemName: "eye",
                        tint: primaryText.opacity(0.78),
                        help: "Quick Look",
                        action: onQuickLook
                    )
                    trayActionButton(
                        systemName: "folder",
                        tint: primaryText.opacity(0.78),
                        help: "Reveal in Finder",
                        action: onRevealInFinder
                    )
                }

                if isHovered {
                    trayActionButton(
                        systemName: "doc.on.doc",
                        tint: NotchVaultTheme.blue,
                        help: "Copy",
                        action: onCopy
                    )
                }

                trayActionButton(
                    systemName: "xmark",
                    tint: isHovered ? NotchVaultTheme.coral : secondaryText.opacity(0.65),
                    help: "Remove from Tray",
                    action: onRemove
                )
            }
        }
        .padding(.horizontal, compact ? 8 : 10)
        .padding(.vertical, compact ? 6 : 7.5)
        .background(
            RoundedRectangle(cornerRadius: compact ? 9.5 : 11, style: .continuous)
                .fill(isHovered ? cardHoverFill : cardFill)
        )
        .overlay(
            RoundedRectangle(cornerRadius: compact ? 9.5 : 11, style: .continuous)
                .strokeBorder(isHovered ? cardHoverBorder : cardBorder, lineWidth: 0.75)
        )
        .shadow(
            color: Color.black.opacity(isLight ? 0.03 : 0.14),
            radius: 2,
            y: 1
        )
        .contentShape(RoundedRectangle(cornerRadius: compact ? 9.5 : 11, style: .continuous))
        .onTapGesture(perform: onCopy)
        .onDrag {
            dragProvider(for: item)
        }
    }

    @ViewBuilder
    private var thumbnail: some View {
        let size: CGFloat = compact ? 30 : 34
        let cornerRadius: CGFloat = compact ? 7 : 8

        switch item.kind {
        case .file:
            if let path = item.filePath, item.fileExists {
                Image(nsImage: NSWorkspace.shared.icon(forFile: path))
                    .resizable()
                    .interpolation(.high)
                    .scaledToFit()
                    .frame(width: size, height: size)
                    .opacity(fileMissing ? 0.5 : 1)
            } else {
                iconBadge(
                    systemName: fileMissing ? "doc.badge.exclamationmark" : "doc.fill",
                    tint: fileMissing ? NotchVaultTheme.amber : NotchVaultTheme.blue,
                    size: size,
                    cornerRadius: cornerRadius
                )
            }

        case .image:
            if let imageName = item.imageFileName, let image = loadImage(imageName) {
                Image(nsImage: image)
                    .resizable()
                    .scaledToFill()
                    .frame(width: size, height: size)
                    .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                            .strokeBorder(cardBorder, lineWidth: 0.6)
                    )
            } else {
                iconBadge(
                    systemName: "photo",
                    tint: NotchVaultTheme.coral,
                    size: size,
                    cornerRadius: cornerRadius
                )
            }

        case .url:
            iconBadge(
                systemName: "link",
                tint: NotchVaultTheme.cyan,
                size: size,
                cornerRadius: cornerRadius
            )

        case .text:
            iconBadge(
                systemName: "doc.text",
                tint: NotchVaultTheme.indigo,
                size: size,
                cornerRadius: cornerRadius
            )
        }
    }

    private func iconBadge(systemName: String, tint: Color, size: CGFloat, cornerRadius: CGFloat) -> some View {
        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
            .fill(tint.opacity(isLight ? 0.12 : 0.20))
            .frame(width: size, height: size)
            .overlay(
                Image(systemName: systemName)
                    .font(.system(size: compact ? 13 : 14.5, weight: .medium))
                    .foregroundStyle(tint)
            )
    }

    private func trayActionButton(
        systemName: String,
        tint: Color,
        help: String,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: compact ? 9.5 : 10, weight: .semibold))
                .foregroundStyle(tint)
                .frame(width: compact ? 20 : 22, height: compact ? 20 : 22)
                .background(
                    Circle()
                        .fill(isLight ? Color.black.opacity(0.05) : Color.white.opacity(0.09))
                )
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .help(help)
    }

    private func dragProvider(for item: TrayItem) -> NSItemProvider {
        switch item.kind {
        case .file:
            if let path = item.filePath, item.fileExists {
                return NSItemProvider(object: URL(fileURLWithPath: path) as NSURL)
            }
            return NSItemProvider(object: (item.textContent ?? item.title) as NSString)

        case .image:
            if let imageName = item.imageFileName, let image = loadImage(imageName) {
                return NSItemProvider(object: image)
            }
            if let path = item.filePath, item.fileExists {
                return NSItemProvider(object: URL(fileURLWithPath: path) as NSURL)
            }
            return NSItemProvider(object: (item.textContent ?? item.title) as NSString)

        case .url:
            let raw = (item.textContent ?? item.title).trimmingCharacters(in: .whitespacesAndNewlines)
            if let url = URL(string: raw), url.scheme != nil {
                return NSItemProvider(object: url as NSURL)
            }
            return NSItemProvider(object: raw as NSString)

        case .text:
            return NSItemProvider(object: (item.textContent ?? item.title) as NSString)
        }
    }
}
