import NotchVaultCore
import SwiftUI

public struct NotchQueueBarView: View {
    public let entries: [PasteQueueEntry]
    public let cursor: Int
    public let isLight: Bool
    public let onCopyNext: () -> Void
    public let onReset: () -> Void
    public let onClear: () -> Void

    public init(
        entries: [PasteQueueEntry],
        cursor: Int,
        isLight: Bool,
        onCopyNext: @escaping () -> Void,
        onReset: @escaping () -> Void,
        onClear: @escaping () -> Void
    ) {
        self.entries = entries
        self.cursor = cursor
        self.isLight = isLight
        self.onCopyNext = onCopyNext
        self.onReset = onReset
        self.onClear = onClear
    }

    private var hasRemaining: Bool {
        cursor >= 0 && cursor < entries.count
    }

    private var accentColor: Color {
        hasRemaining ? NotchVaultTheme.indigo : NotchVaultTheme.mint
    }

    private var backgroundFill: Color {
        if isLight {
            return hasRemaining
                ? NotchVaultTheme.indigo.opacity(0.08)
                : NotchVaultTheme.mint.opacity(0.09)
        }
        return hasRemaining
            ? NotchVaultTheme.indigo.opacity(0.18)
            : NotchVaultTheme.mint.opacity(0.16)
    }

    private var borderColor: Color {
        accentColor.opacity(isLight ? 0.25 : 0.34)
    }

    private var primaryText: Color {
        isLight ? Color(hex: "#0F172A") : Color.white.opacity(0.95)
    }

    private var secondaryText: Color {
        isLight ? Color(hex: "#64748B") : Color.white.opacity(0.58)
    }

    public var body: some View {
        let shape = RoundedRectangle(cornerRadius: 9, style: .continuous)
        HStack(spacing: 7) {
            Image(systemName: hasRemaining ? "list.number" : "checkmark.circle.fill")
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(accentColor)

            if hasRemaining {
                Text("\(cursor + 1)/\(entries.count)")
                    .font(.system(size: 9.5, weight: .bold))
                    .monospacedDigit()
                    .foregroundStyle(accentColor)
                    .padding(.horizontal, 5.5)
                    .padding(.vertical, 2)
                    .background(
                        Capsule(style: .continuous)
                            .fill(accentColor.opacity(isLight ? 0.14 : 0.26))
                    )
                    .fixedSize()

                Text(entries[cursor].preview)
                    .font(.system(size: 10.75, weight: .medium))
                    .foregroundStyle(primaryText)
                    .lineLimit(1)
                    .truncationMode(.tail)
            } else {
                Text("Done · \(entries.count) pasted")
                    .font(.system(size: 10.75, weight: .semibold))
                    .foregroundStyle(primaryText)
                    .lineLimit(1)
            }

            Spacer(minLength: 4)

            if hasRemaining {
                Button(action: onCopyNext) {
                    Text("Next ⌥⌘V")
                        .font(.system(size: 9.75, weight: .semibold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(
                            Capsule(style: .continuous)
                                .fill(NotchVaultTheme.brandGradient)
                        )
                }
                .buttonStyle(.plain)
                .fixedSize()
                .help("Copy next queued item (⌥⌘V)")

                if cursor > 0 {
                    Button(action: onReset) {
                        Image(systemName: "arrow.counterclockwise")
                            .font(.system(size: 9.5, weight: .semibold))
                            .foregroundStyle(secondaryText)
                            .frame(width: 20, height: 20)
                            .background(
                                Circle()
                                    .fill(isLight ? Color.black.opacity(0.05) : Color.white.opacity(0.09))
                            )
                    }
                    .buttonStyle(.plain)
                    .help("Restart queue")
                }
            } else {
                Button(action: onReset) {
                    Text("Restart")
                        .font(.system(size: 9.75, weight: .semibold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 8.5)
                        .padding(.vertical, 3)
                        .background(
                            Capsule(style: .continuous)
                                .fill(NotchVaultTheme.indigo)
                        )
                }
                .buttonStyle(.plain)
                .fixedSize()
                .help("Restart paste queue from the first item")
            }

            Button(action: onClear) {
                Image(systemName: "xmark")
                    .font(.system(size: 9, weight: .bold))
                    .foregroundStyle(secondaryText)
                    .frame(width: 20, height: 20)
                    .background(
                        Circle()
                            .fill(isLight ? Color.black.opacity(0.05) : Color.white.opacity(0.09))
                    )
            }
            .buttonStyle(.plain)
            .help("Clear paste queue")
        }
        .padding(.horizontal, 9)
        .frame(height: 30)
        .background(shape.fill(backgroundFill))
        .overlay(shape.strokeBorder(borderColor, lineWidth: 0.75))
    }
}
