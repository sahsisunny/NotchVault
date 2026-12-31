import NotchVaultCore
import SwiftUI

public struct NotchContextualChip: View {
    public let item: ClipboardItem
    public let isLight: Bool
    public let compact: Bool
    public let isOCRRunning: Bool
    public let onCopyText: (String, String) -> Void
    public let onOpenURL: (URL) -> Void
    public let onRunOCR: () -> Void
    public let onApplyTransform: (QuickTransform) -> Void

    public init(
        item: ClipboardItem,
        isLight: Bool,
        compact: Bool,
        isOCRRunning: Bool,
        onCopyText: @escaping (String, String) -> Void,
        onOpenURL: @escaping (URL) -> Void,
        onRunOCR: @escaping () -> Void,
        onApplyTransform: @escaping (QuickTransform) -> Void
    ) {
        self.item = item
        self.isLight = isLight
        self.compact = compact
        self.isOCRRunning = isOCRRunning
        self.onCopyText = onCopyText
        self.onOpenURL = onOpenURL
        self.onRunOCR = onRunOCR
        self.onApplyTransform = onApplyTransform
    }

    public static func hasAction(for item: ClipboardItem) -> Bool {
        guard !item.isVaultSecret else { return false }

        if ClipboardIntelligence.parseColor(item.content) != nil {
            return true
        }
        if item.kind == .url, validURL(from: item.content) != nil {
            return true
        }
        if item.kind == .timestamp, NotchQuickTransforms.shortTimestampDate(item.content) != nil {
            return true
        }
        if item.kind == .image {
            return true
        }
        if item.kind == .json {
            return true
        }
        return false
    }

    private static func validURL(from content: String) -> URL? {
        let trimmed = content.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty,
              let url = URL(string: trimmed),
              url.scheme != nil else {
            return nil
        }
        return url
    }

    @ViewBuilder
    public var body: some View {
        if item.isVaultSecret {
            EmptyView()
        } else if let color = ClipboardIntelligence.parseColor(item.content) {
            colorChips(for: color)
        } else if item.kind == .url, let url = Self.validURL(from: item.content) {
            urlChips(for: url)
        } else if item.kind == .timestamp, let shortDate = NotchQuickTransforms.shortTimestampDate(item.content) {
            timestampChip(shortDate: shortDate)
        } else if item.kind == .image {
            ocrChip
        } else if item.kind == .json {
            jsonChip
        } else {
            EmptyView()
        }
    }

    private func colorChips(for color: ColorComponents) -> some View {
        HStack(spacing: 4) {
            RoundedRectangle(cornerRadius: 3.5, style: .continuous)
                .fill(Color(.sRGB, red: color.red, green: color.green, blue: color.blue, opacity: color.alpha))
                .frame(width: compact ? 11 : 12, height: compact ? 11 : 12)
                .overlay(
                    RoundedRectangle(cornerRadius: 3.5, style: .continuous)
                        .strokeBorder(isLight ? Color.black.opacity(0.16) : Color.white.opacity(0.26), lineWidth: 0.6)
                )

            chipButton(
                title: "RGB",
                systemName: nil,
                tint: NotchVaultTheme.coral
            ) {
                onCopyText(color.rgbString, "Copied RGB color")
            }
            .help("Copy \(color.rgbString)")

            if !compact {
                chipButton(
                    title: "SwiftUI",
                    systemName: nil,
                    tint: NotchVaultTheme.indigo
                ) {
                    onCopyText(color.swiftUIString, "Copied SwiftUI color")
                }
                .help("Copy \(color.swiftUIString)")
            }
        }
    }

    private func urlChips(for url: URL) -> some View {
        let trimmed = item.content.trimmingCharacters(in: .whitespacesAndNewlines)
        let cleaned = NotchQuickTransforms.apply(.stripTracking, to: item.content)
        let hasTracking = cleaned.map { $0 != trimmed } ?? false

        return HStack(spacing: 4) {
            chipButton(
                title: "Open",
                systemName: "arrow.up.right",
                tint: NotchVaultTheme.cyan
            ) {
                onOpenURL(url)
            }
            .help("Open URL in browser")

            if hasTracking {
                chipButton(
                    title: "Clean",
                    systemName: "scissors",
                    tint: NotchVaultTheme.blue
                ) {
                    onApplyTransform(.stripTracking)
                }
                .help("Copy URL without tracking parameters")
            }
        }
    }

    private func timestampChip(shortDate: String) -> some View {
        chipButton(
            title: shortDate,
            systemName: "clock",
            tint: NotchVaultTheme.cyan
        ) {
            let value = NotchQuickTransforms.apply(.convertTimestamp, to: item.content) ?? shortDate
            onCopyText(value, "Converted timestamp")
        }
        .help("Copy converted timestamp")
    }

    private var ocrChip: some View {
        Button(action: onRunOCR) {
            HStack(spacing: 3.5) {
                if isOCRRunning {
                    ProgressView()
                        .controlSize(.mini)
                        .tint(NotchVaultTheme.violet)
                } else {
                    Image(systemName: "text.viewfinder")
                        .font(.system(size: compact ? 8.5 : 9, weight: .semibold))
                }
                Text("OCR")
                    .font(.system(size: compact ? 9.5 : 10, weight: .semibold))
            }
            .foregroundStyle(NotchVaultTheme.violet)
            .padding(.horizontal, compact ? 6 : 7)
            .padding(.vertical, 2.5)
            .background(
                Capsule(style: .continuous)
                    .fill(NotchVaultTheme.violet.opacity(isLight ? 0.12 : 0.22))
            )
            .overlay(
                Capsule(style: .continuous)
                    .strokeBorder(NotchVaultTheme.violet.opacity(isLight ? 0.24 : 0.34), lineWidth: 0.5)
            )
        }
        .buttonStyle(.plain)
        .disabled(isOCRRunning)
        .help("Extract text from image with OCR")
    }

    private var jsonChip: some View {
        chipButton(
            title: "Format",
            systemName: "curlybraces",
            tint: NotchVaultTheme.mint
        ) {
            onApplyTransform(.formatJSON)
        }
        .help("Copy formatted JSON")
    }

    private func chipButton(
        title: String,
        systemName: String?,
        tint: Color,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: 3) {
                if let systemName {
                    Image(systemName: systemName)
                        .font(.system(size: compact ? 8.5 : 9, weight: .semibold))
                }
                Text(title)
                    .font(.system(size: compact ? 9.5 : 10, weight: .semibold))
                    .lineLimit(1)
            }
            .foregroundStyle(tint)
            .padding(.horizontal, compact ? 6 : 7)
            .padding(.vertical, 2.5)
            .background(
                Capsule(style: .continuous)
                    .fill(tint.opacity(isLight ? 0.12 : 0.22))
            )
            .overlay(
                Capsule(style: .continuous)
                    .strokeBorder(tint.opacity(isLight ? 0.22 : 0.32), lineWidth: 0.5)
            )
        }
        .buttonStyle(.plain)
        .fixedSize()
    }
}

public struct NotchBurnCountdownBadge: View {
    public let expiresAt: Date
    public let compact: Bool

    public init(expiresAt: Date, compact: Bool = false) {
        self.expiresAt = expiresAt
        self.compact = compact
    }

    public var body: some View {
        TimelineView(.periodic(from: .now, by: 1.0)) { context in
            let remaining = max(0, Int(ceil(expiresAt.timeIntervalSince(context.date))))
            let tint: Color = remaining <= 15 ? NotchVaultTheme.coral : Color(hex: "#F97316")

            HStack(spacing: 3) {
                Image(systemName: "flame.fill")
                    .font(.system(size: compact ? 8 : 8.5, weight: .semibold))
                Text(NotchQuickTransforms.formatCountdown(seconds: remaining))
                    .font(.system(size: compact ? 9 : 9.5, weight: .bold))
                    .monospacedDigit()
            }
            .foregroundStyle(tint)
            .padding(.horizontal, compact ? 5.5 : 6.5)
            .padding(.vertical, 2)
            .background(
                Capsule(style: .continuous)
                    .fill(tint.opacity(0.16))
            )
            .overlay(
                Capsule(style: .continuous)
                    .strokeBorder(tint.opacity(0.32), lineWidth: 0.5)
            )
            .fixedSize()
        }
    }
}
