import AppKit
import SwiftUI
import NotchVaultCore

// MARK: - Bundled App Icon Loader

public enum NotchVaultAppIcon {
    @MainActor
    public static let nsImage: NSImage? = loadIcon(named: "AppIcon", fallbackRelativePath: "Resources/AppIcon-1024.png")

    private static let resourceBundleName = "NotchVault_NotchVault.bundle"

    /// Resolves PNG assets across `.app/Contents/Resources/` and SwiftPM CLI builds
    /// without calling `Bundle.module`. SwiftPM 6.0/6.1 generates an executable accessor
    /// that omits `Bundle.main.resourceURL` and traps with `fatalError` once moved off
    /// the build host.
    private static func bundledPNG(named resourceName: String) -> NSImage? {
        let candidateBundles: [URL?] = [
            Bundle.main.resourceURL?.appendingPathComponent(resourceBundleName),
            Bundle.main.bundleURL.appendingPathComponent(resourceBundleName),
            Bundle.main.executableURL?.deletingLastPathComponent().appendingPathComponent(resourceBundleName),
        ]
        for case let bundleURL? in candidateBundles {
            if let bundle = Bundle(url: bundleURL),
               let url = bundle.url(forResource: resourceName, withExtension: "png"),
               let img = NSImage(contentsOf: url) {
                return img
            }
        }
        if let url = Bundle.main.url(forResource: resourceName, withExtension: "png"),
           let img = NSImage(contentsOf: url) {
            return img
        }
        return nil
    }

    public static func bundledIcon(named resourceName: String, bundleIdentifier: String? = nil) -> NSImage? {
        if let img = bundledPNG(named: resourceName) {
            return img
        }
        if let bundleIdentifier,
           let appURL = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleIdentifier) {
            return NSWorkspace.shared.icon(forFile: appURL.path)
        }
        return nil
    }

    private static func loadIcon(named resourceName: String, fallbackRelativePath: String) -> NSImage? {
        if let img = bundledPNG(named: resourceName) {
            return img
        }
        let repoFallback = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
            .appendingPathComponent(fallbackRelativePath)
        if let img = NSImage(contentsOf: repoFallback) {
            return img
        }
        if let url = Bundle.main.url(forResource: resourceName, withExtension: "icns"),
           let img = NSImage(contentsOf: url) {
            return img
        }
        return nil
    }

    /// Rounded-square icon tuned for the macOS menu bar status item.
    @MainActor
    public static func menuBarImage(size: CGFloat = 18) -> NSImage? {
        guard let source = nsImage else { return nil }
        let target = NSSize(width: size, height: size)
        let image = NSImage(size: target, flipped: false) { rect in
            let path = NSBezierPath(roundedRect: rect, xRadius: size * 0.24, yRadius: size * 0.24)
            path.addClip()
            source.draw(in: rect)
            return true
        }
        image.isTemplate = false
        return image
    }
}

// MARK: - Clean Static Native App Icon Badge (Uses Bundled AppIcon.png Everywhere)

public struct NotchVaultPrismBadge: View {
    var size: CGFloat = 24
    var tint: Color? = nil

    public init(size: CGFloat = 24, tint: Color? = nil) {
        self.size = size
        self.tint = tint
    }

    public var body: some View {
        Group {
            if let icon = NotchVaultAppIcon.nsImage {
                Image(nsImage: icon)
                    .resizable()
                    .interpolation(.high)
                    .scaledToFit()
                    .frame(width: size, height: size)
                    .overlay(
                        RoundedRectangle(cornerRadius: size * 0.25, style: .continuous)
                            .strokeBorder(tint ?? .clear, lineWidth: tint != nil ? 1.5 : 0)
                    )
                    .shadow(color: Color.black.opacity(size >= 48 ? 0.20 : 0.12), radius: size >= 48 ? 8 : 2, y: size >= 48 ? 3 : 1)
            } else {
                ZStack {
                    RoundedRectangle(cornerRadius: size * 0.225, style: .continuous)
                        .fill(
                            tint.map {
                                LinearGradient(colors: [$0, $0.opacity(0.82)], startPoint: .topLeading, endPoint: .bottomTrailing)
                            } ?? NotchVaultTheme.brandGradient
                        )
                        .frame(width: size, height: size)
                    Image(systemName: "doc.on.clipboard.fill")
                        .font(.system(size: size * 0.48, weight: .semibold))
                        .foregroundStyle(.white)
                }
            }
        }
    }
}

// MARK: - Syntax Highlighted Code View

public struct SyntaxCodeView: View {
    let text: String
    let kind: ContentKind
    var showLineNumbers: Bool = true
    var wrapLines: Bool = true
    var fontSize: CGFloat = 12.5
    @Environment(\.colorScheme) private var colorScheme

    public init(
        text: String,
        kind: ContentKind,
        showLineNumbers: Bool = true,
        wrapLines: Bool = true,
        fontSize: CGFloat = 12.5
    ) {
        self.text = text
        self.kind = kind
        self.showLineNumbers = showLineNumbers
        self.wrapLines = wrapLines
        self.fontSize = fontSize
    }

    public var body: some View {
        let content = HStack(alignment: .top, spacing: 12) {
            if showLineNumbers {
                let count = max(1, text.components(separatedBy: .newlines).count)
                VStack(alignment: .trailing, spacing: 0) {
                    ForEach(1...min(count, 400), id: \.self) { line in
                        Text("\(line)")
                            .font(.system(size: fontSize - 1, design: .monospaced))
                            .foregroundStyle(.tertiary)
                            .frame(minHeight: fontSize * 1.45)
                    }
                }
                .padding(.trailing, 4)
                .overlay(alignment: .trailing) {
                    Rectangle()
                        .fill(Color(nsColor: .separatorColor).opacity(0.6))
                        .frame(width: 0.6)
                }
                .accessibilityHidden(true)
            }

            Text(highlightedAttributedString)
                .font(.system(size: fontSize, design: .monospaced))
                .lineSpacing(fontSize * 0.25)
                .textSelection(.enabled)
                .frame(maxWidth: .infinity, alignment: .leading)
        }

        if wrapLines {
            content
        } else {
            ScrollView(.horizontal, showsIndicators: true) {
                content
            }
        }
    }

    private var highlightedAttributedString: AttributedString {
        let tokens = SyntaxHighlighter.tokenize(text, kind: kind)
        var result = AttributedString()
        for token in tokens {
            var part = AttributedString(token.text)
            part.foregroundColor = color(for: token.kind)
            result.append(part)
        }
        return result
    }

    private func color(for tokenKind: SyntaxTokenKind) -> Color {
        let isDark = colorScheme == .dark
        switch tokenKind {
        case .plain: return .primary
        case .keyword: return isDark ? Color(hex: "#FF7AB2") : Color(hex: "#AD3DA4")
        case .key: return isDark ? Color(hex: "#6BDFFF") : Color(hex: "#026AA2")
        case .string: return isDark ? Color(hex: "#FF8170") : Color(hex: "#C41A16")
        case .number: return isDark ? Color(hex: "#D9C97C") : Color(hex: "#1C00CF")
        case .boolean: return isDark ? Color(hex: "#FF9F0A") : Color(hex: "#9B4DCA")
        case .comment: return isDark ? Color(hex: "#7F8C98") : Color(hex: "#5D6C79")
        case .flag: return isDark ? Color(hex: "#4ECDC4") : Color(hex: "#0E7490")
        case .punctuation: return .secondary
        }
    }
}

// MARK: - Search Match Highlighter

public struct HighlightedText: View {
    let text: String
    let query: String

    public init(_ text: String, query: String) {
        self.text = text
        self.query = query
    }

    public var body: some View {
        Text(attributed)
    }

    private var attributed: AttributedString {
        var attr = AttributedString(text)
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return attr }

        var searchStart = text.startIndex
        while searchStart < text.endIndex,
              let range = text.range(of: trimmed, options: [.caseInsensitive, .diacriticInsensitive], range: searchStart..<text.endIndex) {
            if let attrRange = Range(range, in: attr) {
                attr[attrRange].backgroundColor = Color.accentColor.opacity(0.28)
                attr[attrRange].foregroundColor = .primary
            }
            searchStart = range.upperBound
        }
        return attr
    }
}

// MARK: - Unified Concept D Empty State

public struct HeroEmptyStateView: View {
    let title: String
    let message: String
    var icon: String = "doc.on.clipboard"
    var accentColor: Color = NotchVaultTheme.blue
    var highlights: [String] = []
    var compact: Bool = false
    var actionTitle: String? = nil
    var actionIcon: String? = nil
    var action: (() -> Void)? = nil
    var secondaryTitle: String? = nil
    var secondaryIcon: String? = nil
    var secondaryAction: (() -> Void)? = nil

    @Environment(\.colorScheme) private var colorScheme
    private var isLight: Bool { colorScheme == .light }

    public init(
        title: String,
        message: String,
        icon: String = "doc.on.clipboard",
        accentColor: Color = NotchVaultTheme.blue,
        highlights: [String] = [],
        compact: Bool = false,
        actionTitle: String? = nil,
        actionIcon: String? = nil,
        action: (() -> Void)? = nil,
        secondaryTitle: String? = nil,
        secondaryIcon: String? = nil,
        secondaryAction: (() -> Void)? = nil
    ) {
        self.title = title
        self.message = message
        self.icon = icon
        self.accentColor = accentColor
        self.highlights = highlights
        self.compact = compact
        self.actionTitle = actionTitle
        self.actionIcon = actionIcon
        self.action = action
        self.secondaryTitle = secondaryTitle
        self.secondaryIcon = secondaryIcon
        self.secondaryAction = secondaryAction
    }

    public var body: some View {
        VStack(spacing: compact ? 12 : 16) {
            // Soft tinted icon badge with subtle ambient glow
            ZStack {
                Circle()
                    .fill(accentColor.opacity(isLight ? 0.12 : 0.18))
                    .frame(width: compact ? 64 : 84, height: compact ? 64 : 84)
                    .blur(radius: compact ? 12 : 18)

                RoundedRectangle(cornerRadius: compact ? 14 : 18, style: .continuous)
                    .fill(accentColor.opacity(isLight ? 0.12 : 0.20))
                    .frame(width: compact ? 48 : 62, height: compact ? 48 : 62)
                    .overlay(
                        RoundedRectangle(cornerRadius: compact ? 14 : 18, style: .continuous)
                            .strokeBorder(accentColor.opacity(isLight ? 0.24 : 0.36), lineWidth: 0.9)
                    )
                    .shadow(color: accentColor.opacity(isLight ? 0.14 : 0.24), radius: 10, y: 4)

                Image(systemName: icon)
                    .font(.system(size: compact ? 20 : 25, weight: .semibold))
                    .foregroundStyle(accentColor)
            }

            VStack(spacing: 6) {
                Text(title)
                    .font(.system(size: compact ? 14.5 : 18, weight: .bold))
                    .foregroundStyle(.primary)
                Text(message)
                    .font(.system(size: compact ? 12 : 13))
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .lineSpacing(2)
                    .frame(maxWidth: compact ? 300 : 390)
            }

            if !highlights.isEmpty {
                HStack(spacing: 7) {
                    ForEach(highlights, id: \.self) { label in
                        Text(label)
                            .font(.system(size: 10.5, weight: .semibold))
                            .foregroundStyle(.secondary)
                            .padding(.horizontal, 9.5)
                            .padding(.vertical, 4)
                            .background(
                                Capsule(style: .continuous)
                                    .fill(NotchVaultTheme.card(isLight: isLight))
                            )
                            .overlay(
                                Capsule(style: .continuous)
                                    .strokeBorder(NotchVaultTheme.cardBorder(isLight: isLight), lineWidth: 0.7)
                            )
                    }
                }
                .padding(.top, 2)
            }

            if actionTitle != nil || secondaryTitle != nil {
                HStack(spacing: 10) {
                    if let secondaryTitle, let secondaryAction {
                        Button(action: secondaryAction) {
                            HStack(spacing: 6) {
                                if let secondaryIcon {
                                    Image(systemName: secondaryIcon)
                                        .font(.system(size: 11.5, weight: .medium))
                                        .foregroundStyle(.secondary)
                                }
                                Text(secondaryTitle)
                                    .font(.system(size: 12.5, weight: .medium))
                                    .foregroundStyle(.primary)
                            }
                            .padding(.horizontal, 14)
                            .frame(height: compact ? 30 : 34)
                            .background(
                                RoundedRectangle(cornerRadius: 9, style: .continuous)
                                    .fill(NotchVaultTheme.card(isLight: isLight))
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 9, style: .continuous)
                                    .strokeBorder(NotchVaultTheme.cardBorder(isLight: isLight), lineWidth: 0.8)
                            )
                        }
                        .buttonStyle(.plain)
                    }

                    if let actionTitle, let action {
                        Button(action: action) {
                            HStack(spacing: 6) {
                                if let actionIcon {
                                    Image(systemName: actionIcon)
                                        .font(.system(size: 11.5, weight: .semibold))
                                }
                                Text(actionTitle)
                                    .font(.system(size: 12.5, weight: .semibold))
                            }
                            .foregroundStyle(.white)
                            .padding(.horizontal, 16)
                            .frame(height: compact ? 30 : 34)
                            .background(
                                RoundedRectangle(cornerRadius: 9, style: .continuous)
                                    .fill(accentColor)
                            )
                            .shadow(
                                color: accentColor.opacity(isLight ? 0.28 : 0.38),
                                radius: 8,
                                y: 2.5
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.top, 2)
            }
        }
        .padding(.horizontal, compact ? 16 : 32)
        .padding(.vertical, compact ? 22 : 40)
        .frame(maxWidth: .infinity, maxHeight: compact ? nil : .infinity)
    }
}
