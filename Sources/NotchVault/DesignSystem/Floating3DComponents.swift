import AppKit
import SwiftUI
import NotchVaultCore

// MARK: - Bundled App Icon Loader

public enum NotchVaultAppIcon {
    @MainActor
    public static let nsImage: NSImage? = loadIcon(named: "AppIcon", fallbackRelativePath: "Resources/AppIcon-1024.png")

    public static func bundledIcon(named resourceName: String, bundleIdentifier: String? = nil) -> NSImage? {
        if let url = Bundle.module.url(forResource: resourceName, withExtension: "png"),
           let img = NSImage(contentsOf: url) {
            return img
        }
        if let bundleIdentifier,
           let appURL = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleIdentifier) {
            return NSWorkspace.shared.icon(forFile: appURL.path)
        }
        return nil
    }

    private static func loadIcon(named resourceName: String, fallbackRelativePath: String) -> NSImage? {
        if let url = Bundle.module.url(forResource: resourceName, withExtension: "png"),
           let img = NSImage(contentsOf: url) {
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
    var pulseTrigger: Bool = false
    var tint: Color? = nil

    public init(size: CGFloat = 24, pulseTrigger: Bool = false, tint: Color? = nil) {
        self.size = size
        self.pulseTrigger = pulseTrigger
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

// MARK: - Native macOS Empty State (Replaces 3D Floating Card Stack)

public struct HeroEmptyStateView: View {
    let title: String
    let message: String
    var show3D: Bool = false
    var actionTitle: String? = nil
    var action: (() -> Void)? = nil

    public init(
        title: String,
        message: String,
        show3D: Bool = false,
        actionTitle: String? = nil,
        action: (() -> Void)? = nil
    ) {
        self.title = title
        self.message = message
        self.show3D = show3D
        self.actionTitle = actionTitle
        self.action = action
    }

    public var body: some View {
        ContentUnavailableView {
            Label(title, systemImage: "doc.on.clipboard")
        } description: {
            Text(message)
        } actions: {
            if let actionTitle, let action {
                Button(actionTitle, action: action)
                    .nativeGlassProminentButton()
                    .buttonBorderShape(.capsule)
                    .controlSize(.small)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
