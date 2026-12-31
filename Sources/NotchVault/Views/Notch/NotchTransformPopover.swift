import NotchVaultCore
import SwiftUI

public struct NotchTransformPopover: View {
    public let item: ClipboardItem
    public let transforms: [QuickTransform]
    public let isLight: Bool
    public let isQueued: Bool
    public let queuePosition: Int?
    public let isRephrasing: Bool
    public let onApplyTransform: (QuickTransform) -> Void
    public let onRephraseAndQueue: ((TextRephraseStyle) -> Void)?
    public let onToggleQueue: () -> Void
    public let onSetBurn: (BurnDuration?) -> Void
    public let onAddToTray: () -> Void
    public let onClose: () -> Void

    @State private var hoveredRowID: String?

    public init(
        item: ClipboardItem,
        transforms: [QuickTransform],
        isLight: Bool,
        isQueued: Bool,
        queuePosition: Int?,
        isRephrasing: Bool = false,
        onApplyTransform: @escaping (QuickTransform) -> Void,
        onRephraseAndQueue: ((TextRephraseStyle) -> Void)? = nil,
        onToggleQueue: @escaping () -> Void,
        onSetBurn: @escaping (BurnDuration?) -> Void,
        onAddToTray: @escaping () -> Void,
        onClose: @escaping () -> Void
    ) {
        self.item = item
        self.transforms = transforms
        self.isLight = isLight
        self.isQueued = isQueued
        self.queuePosition = queuePosition
        self.isRephrasing = isRephrasing
        self.onApplyTransform = onApplyTransform
        self.onRephraseAndQueue = onRephraseAndQueue
        self.onToggleQueue = onToggleQueue
        self.onSetBurn = onSetBurn
        self.onAddToTray = onAddToTray
        self.onClose = onClose
    }

    private var canRephrase: Bool {
        onRephraseAndQueue != nil
            && !item.isVaultSecret
            && item.kind != .image
            && item.kind != .fileReference
            && !item.content.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private var smartTransforms: [QuickTransform] {
        transforms.filter { $0.category == .smart }
    }

    private var colorTransforms: [QuickTransform] {
        transforms.filter { $0.category == .color }
    }

    private var caseTransforms: [QuickTransform] {
        transforms.filter { $0.category == .textCase }
    }

    private var parsedColor: ColorComponents? {
        ClipboardIntelligence.parseColor(item.content)
    }

    private var hasAnyTransformSection: Bool {
        !smartTransforms.isEmpty || !colorTransforms.isEmpty || !caseTransforms.isEmpty
    }

    private var surfaceFill: Color {
        isLight ? Color.white.opacity(0.95) : Color(hex: "#151B28").opacity(0.95)
    }

    private var borderColor: Color {
        isLight ? Color(hex: "#CBD5E1").opacity(0.85) : Color.white.opacity(0.14)
    }

    private var hoverFill: Color {
        isLight ? Color(hex: "#EFF6FF") : Color.white.opacity(0.09)
    }

    private var pillFill: Color {
        isLight ? Color(hex: "#F1F5F9") : Color.white.opacity(0.08)
    }

    private var primaryText: Color {
        isLight ? Color(hex: "#0F172A") : Color.white.opacity(0.95)
    }

    private var secondaryText: Color {
        isLight ? Color(hex: "#64748B") : Color.white.opacity(0.55)
    }

    private var dividerColor: Color {
        isLight ? Color(hex: "#E2E8F0") : Color.white.opacity(0.09)
    }

    private var warmBurnColor: Color {
        Color(hex: "#F97316")
    }

    public var body: some View {
        let shape = RoundedRectangle(cornerRadius: 14, style: .continuous)
        VStack(alignment: .leading, spacing: 8) {
            header

            if canRephrase {
                rephraseSection
            }

            if !smartTransforms.isEmpty {
                VStack(spacing: 2) {
                    ForEach(smartTransforms) { transform in
                        actionRow(
                            id: "smart-\(transform.id)",
                            systemName: transform.systemImage,
                            title: transform.label,
                            tint: NotchVaultTheme.blue,
                            isActive: false
                        ) {
                            onApplyTransform(transform)
                        }
                    }
                }
            }

            if !colorTransforms.isEmpty {
                colorSection
            }

            if !caseTransforms.isEmpty {
                caseSection
            }

            if hasAnyTransformSection || canRephrase {
                Rectangle()
                    .fill(dividerColor)
                    .frame(height: 0.75)
                    .padding(.vertical, 1)
            }

            shelfToolsSection
        }
        .padding(11)
        .frame(width: 262)
        .background(
            ZStack {
                shape.fill(.ultraThinMaterial)
                shape.fill(surfaceFill)
            }
        )
        .overlay(
            shape.strokeBorder(borderColor, lineWidth: 0.85)
        )
        .shadow(
            color: Color.black.opacity(isLight ? 0.14 : 0.42),
            radius: 16,
            x: 0,
            y: 8
        )
    }

    private var header: some View {
        HStack {
            Text("Quick Actions")
                .font(.system(size: 11.5, weight: .semibold))
                .foregroundStyle(primaryText)

            Spacer()

            Button(action: onClose) {
                Image(systemName: "xmark")
                    .font(.system(size: 9.5, weight: .bold))
                    .foregroundStyle(secondaryText)
                    .frame(width: 20, height: 20)
                    .background(Circle().fill(pillFill))
                    .contentShape(Circle())
            }
            .buttonStyle(.plain)
            .help("Close")
        }
    }

    private var rephraseSection: some View {
        VStack(alignment: .leading, spacing: 4.5) {
            HStack(spacing: 5) {
                Image(systemName: "sparkles")
                    .font(.system(size: 9.5, weight: .semibold))
                    .foregroundStyle(NotchVaultTheme.violet)

                Text("REPHRASE & AUTO-QUEUE")
                    .font(.system(size: 9.25, weight: .bold))
                    .tracking(0.55)
                    .foregroundStyle(secondaryText)

                Spacer()

                if isRephrasing {
                    ProgressView()
                        .controlSize(.mini)
                        .tint(NotchVaultTheme.violet)
                }
            }

            HStack(spacing: 4) {
                ForEach(TextRephraseStyle.allCases) { style in
                    let rowID = "rephrase-\(style.id)"
                    Button {
                        onRephraseAndQueue?(style)
                    } label: {
                        Text(style.shortLabel)
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundStyle(isRephrasing ? secondaryText : NotchVaultTheme.violet)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 4.5)
                            .background(
                                RoundedRectangle(cornerRadius: 7, style: .continuous)
                                    .fill(
                                        hoveredRowID == rowID && !isRephrasing
                                            ? NotchVaultTheme.violet.opacity(isLight ? 0.16 : 0.28)
                                            : NotchVaultTheme.violet.opacity(isLight ? 0.08 : 0.14)
                                    )
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 7, style: .continuous)
                                    .strokeBorder(
                                        NotchVaultTheme.violet.opacity(isLight ? 0.24 : 0.34),
                                        lineWidth: 0.6
                                    )
                            )
                    }
                    .buttonStyle(.plain)
                    .disabled(isRephrasing)
                    .help("Rephrase (\(style.rawValue)) and automatically add to Paste Queue")
                    .onHover { hovering in
                        hoveredRowID = hovering ? rowID : (hoveredRowID == rowID ? nil : hoveredRowID)
                    }
                }
            }

            Text("Saves a new clip & queues it automatically")
                .font(.system(size: 9.25))
                .foregroundStyle(secondaryText)
        }
    }

    @ViewBuilder
    private var colorSection: some View {
        VStack(alignment: .leading, spacing: 5) {
            if let color = parsedColor {
                HStack(spacing: 7) {
                    RoundedRectangle(cornerRadius: 5, style: .continuous)
                        .fill(Color(.sRGB, red: color.red, green: color.green, blue: color.blue, opacity: color.alpha))
                        .frame(width: 34, height: 18)
                        .overlay(
                            RoundedRectangle(cornerRadius: 5, style: .continuous)
                                .strokeBorder(borderColor, lineWidth: 0.7)
                        )

                    Text(color.hex)
                        .font(.system(size: 10.5, weight: .semibold, design: .monospaced))
                        .foregroundStyle(primaryText)

                    Spacer()

                    Text(color.wcagGrade)
                        .font(.system(size: 9, weight: .bold))
                        .foregroundStyle(secondaryText)
                        .padding(.horizontal, 5)
                        .padding(.vertical, 1.5)
                        .background(Capsule(style: .continuous).fill(pillFill))
                }
            }

            HStack(spacing: 4) {
                ForEach(colorTransforms) { transform in
                    Button {
                        onApplyTransform(transform)
                    } label: {
                        Text(colorPillTitle(for: transform))
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundStyle(primaryText)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 4.5)
                            .background(
                                RoundedRectangle(cornerRadius: 7, style: .continuous)
                                    .fill(hoveredRowID == "color-\(transform.id)" ? hoverFill : pillFill)
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 7, style: .continuous)
                                    .strokeBorder(borderColor.opacity(0.6), lineWidth: 0.6)
                            )
                    }
                    .buttonStyle(.plain)
                    .help(transform.label)
                    .onHover { hovering in
                        hoveredRowID = hovering ? "color-\(transform.id)" : (hoveredRowID == "color-\(transform.id)" ? nil : hoveredRowID)
                    }
                }
            }
        }
    }

    private var caseSection: some View {
        HStack(spacing: 4) {
            ForEach(caseTransforms) { transform in
                Button {
                    onApplyTransform(transform)
                } label: {
                    Text(caseGlyph(for: transform))
                        .font(.system(size: 10.5, weight: .semibold, design: .monospaced))
                        .foregroundStyle(primaryText)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 4.5)
                        .background(
                            RoundedRectangle(cornerRadius: 7, style: .continuous)
                                .fill(hoveredRowID == "case-\(transform.id)" ? hoverFill : pillFill)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 7, style: .continuous)
                                .strokeBorder(borderColor.opacity(0.6), lineWidth: 0.6)
                        )
                }
                .buttonStyle(.plain)
                .help(transform.label)
                .onHover { hovering in
                    hoveredRowID = hovering ? "case-\(transform.id)" : (hoveredRowID == "case-\(transform.id)" ? nil : hoveredRowID)
                }
            }
        }
    }

    private var shelfToolsSection: some View {
        VStack(alignment: .leading, spacing: 5) {
            Text("SHELF TOOLS")
                .font(.system(size: 9.25, weight: .bold))
                .tracking(0.55)
                .foregroundStyle(secondaryText)

            VStack(spacing: 2) {
                actionRow(
                    id: "tool-queue",
                    systemName: isQueued ? "minus.circle" : "list.number",
                    title: queueButtonTitle,
                    tint: isQueued ? NotchVaultTheme.indigo : primaryText.opacity(0.8),
                    isActive: isQueued,
                    action: onToggleQueue
                )

                actionRow(
                    id: "tool-tray",
                    systemName: "tray.and.arrow.down",
                    title: "Add to Tray",
                    tint: NotchVaultTheme.blue,
                    isActive: false,
                    action: onAddToTray
                )
            }

            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 5) {
                    Image(systemName: item.expiresAt != nil ? "flame.fill" : "flame")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(item.expiresAt != nil ? warmBurnColor : secondaryText)

                    Text("Auto-Clear (Burn)")
                        .font(.system(size: 10.5, weight: .medium))
                        .foregroundStyle(item.expiresAt != nil ? warmBurnColor : secondaryText)

                    Spacer()

                    if let expiresAt = item.expiresAt {
                        NotchBurnCountdownBadge(expiresAt: expiresAt, compact: true)
                    }
                }

                HStack(spacing: 4) {
                    ForEach(BurnDuration.allCases) { duration in
                        let isSelectedBurn = item.expiresAt != nil
                        Button {
                            onSetBurn(duration)
                        } label: {
                            Text(duration.shortLabel)
                                .font(.system(size: 10, weight: .semibold))
                                .monospacedDigit()
                                .foregroundStyle(isSelectedBurn ? warmBurnColor : primaryText)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 4)
                                .background(
                                    Capsule(style: .continuous)
                                        .fill(
                                            isSelectedBurn
                                                ? warmBurnColor.opacity(isLight ? 0.12 : 0.20)
                                                : pillFill
                                        )
                                )
                                .overlay(
                                    Capsule(style: .continuous)
                                        .strokeBorder(
                                            isSelectedBurn
                                                ? warmBurnColor.opacity(0.35)
                                                : borderColor.opacity(0.55),
                                            lineWidth: 0.6
                                        )
                                )
                        }
                        .buttonStyle(.plain)
                        .help("Auto-clear after \(duration.displayName)")
                    }

                    if item.expiresAt != nil {
                        Button {
                            onSetBurn(nil)
                        } label: {
                            Text("Off")
                                .font(.system(size: 10, weight: .semibold))
                                .foregroundStyle(NotchVaultTheme.coral)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 4)
                                .background(
                                    Capsule(style: .continuous)
                                        .fill(NotchVaultTheme.coral.opacity(isLight ? 0.12 : 0.22))
                                )
                        }
                        .buttonStyle(.plain)
                        .help("Cancel auto-clear")
                    }
                }
            }
            .padding(.top, 3)
        }
    }

    private var queueButtonTitle: String {
        if isQueued {
            if let queuePosition {
                return "Remove from Queue (#\(queuePosition))"
            }
            return "Remove from Queue"
        }
        return "Add to Queue"
    }

    private func actionRow(
        id: String,
        systemName: String,
        title: String,
        tint: Color,
        isActive: Bool,
        action: @escaping () -> Void
    ) -> some View {
        let isHovered = hoveredRowID == id
        return Button(action: action) {
            HStack(spacing: 8) {
                Image(systemName: systemName)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(tint)
                    .frame(width: 16)

                Text(title)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(isActive ? NotchVaultTheme.indigo : primaryText)
                    .lineLimit(1)

                Spacer()

                if isHovered {
                    Image(systemName: "arrow.right")
                        .font(.system(size: 9, weight: .semibold))
                        .foregroundStyle(secondaryText)
                }
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 5.5)
            .background(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(
                        isActive
                            ? NotchVaultTheme.indigo.opacity(isLight ? 0.11 : 0.20)
                            : (isHovered ? hoverFill : Color.clear)
                    )
            )
            .contentShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
        }
        .buttonStyle(.plain)
        .onHover { hovering in
            hoveredRowID = hovering ? id : (hoveredRowID == id ? nil : hoveredRowID)
        }
    }

    private func colorPillTitle(for transform: QuickTransform) -> String {
        switch transform {
        case .colorRGB: return "RGB"
        case .colorSwiftUI: return "SwiftUI"
        case .colorHSL: return "HSL"
        case .colorHex: return "Hex"
        default: return transform.shortLabel
        }
    }

    private func caseGlyph(for transform: QuickTransform) -> String {
        switch transform {
        case .uppercase: return "AA"
        case .lowercase: return "aa"
        case .titleCase: return "Aa"
        case .camelCase: return "aB"
        case .snakeCase: return "a_b"
        default: return transform.shortLabel
        }
    }
}
