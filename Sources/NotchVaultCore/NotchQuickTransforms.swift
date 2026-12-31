import Foundation

public enum QuickTransformCategory: String, Sendable {
    case smart
    case textCase
    case color
}

public enum QuickTransform: String, CaseIterable, Identifiable, Sendable {
    // Smart
    case plainText
    case formatJSON
    case minifyJSON
    case decodeBase64
    case decodeJWT
    case stripTracking
    case formatSQL
    case convertTimestamp

    // Color
    case colorRGB
    case colorSwiftUI
    case colorHex
    case colorHSL

    // Text Case
    case uppercase
    case lowercase
    case titleCase
    case camelCase
    case snakeCase

    public var id: String { rawValue }

    public var label: String {
        switch self {
        case .plainText: return "Plain Text"
        case .formatJSON: return "Format JSON"
        case .minifyJSON: return "Minify JSON"
        case .decodeBase64: return "Decode Base64"
        case .decodeJWT: return "Decode JWT"
        case .stripTracking: return "Strip Tracking"
        case .formatSQL: return "Format SQL"
        case .convertTimestamp: return "Convert Timestamp"
        case .colorRGB: return "Copy as RGB"
        case .colorSwiftUI: return "Copy as SwiftUI"
        case .colorHex: return "Copy as Hex"
        case .colorHSL: return "Copy as HSL"
        case .uppercase: return "UPPERCASE"
        case .lowercase: return "lowercase"
        case .titleCase: return "Title Case"
        case .camelCase: return "camelCase"
        case .snakeCase: return "snake_case"
        }
    }

    public var shortLabel: String {
        switch self {
        case .plainText: return "Clean"
        case .formatJSON: return "Pretty"
        case .minifyJSON: return "Minify"
        case .decodeBase64: return "Decode"
        case .decodeJWT: return "Payload"
        case .stripTracking: return "Clean URL"
        case .formatSQL: return "SQL"
        case .convertTimestamp: return "Date"
        case .colorRGB: return "RGB"
        case .colorSwiftUI: return "SwiftUI"
        case .colorHex: return "HEX"
        case .colorHSL: return "HSL"
        case .uppercase: return "UPPER"
        case .lowercase: return "lower"
        case .titleCase: return "Title"
        case .camelCase: return "camel"
        case .snakeCase: return "snake"
        }
    }

    public var systemImage: String {
        switch self {
        case .plainText: return "text.badge.minus"
        case .formatJSON: return "curlybraces"
        case .minifyJSON: return "arrow.down.right.and.arrow.up.left"
        case .decodeBase64: return "lock.open"
        case .decodeJWT: return "key.viewfinder"
        case .stripTracking: return "scissors"
        case .formatSQL: return "cylinder.split.1x2"
        case .convertTimestamp: return "clock"
        case .colorRGB: return "paintpalette"
        case .colorSwiftUI: return "swift"
        case .colorHex: return "number"
        case .colorHSL: return "circle.hexagongrid"
        case .uppercase: return "textformat.size.larger"
        case .lowercase: return "textformat.size.smaller"
        case .titleCase: return "textformat"
        case .camelCase: return "textformat.abc"
        case .snakeCase: return "text.word.spacing"
        }
    }

    public var category: QuickTransformCategory {
        switch self {
        case .plainText, .formatJSON, .minifyJSON, .decodeBase64, .decodeJWT,
             .stripTracking, .formatSQL, .convertTimestamp:
            return .smart
        case .colorRGB, .colorSwiftUI, .colorHex, .colorHSL:
            return .color
        case .uppercase, .lowercase, .titleCase, .camelCase, .snakeCase:
            return .textCase
        }
    }

    public var toastLabel: String {
        switch self {
        case .plainText: return "Copied plain text"
        case .formatJSON: return "Formatted JSON"
        case .minifyJSON: return "Minified JSON"
        case .decodeBase64: return "Decoded Base64"
        case .decodeJWT: return "Decoded JWT payload"
        case .stripTracking: return "Stripped tracking params"
        case .formatSQL: return "Formatted SQL"
        case .convertTimestamp: return "Converted timestamp"
        case .colorRGB: return "Copied RGB color"
        case .colorSwiftUI: return "Copied SwiftUI color"
        case .colorHex: return "Copied Hex color"
        case .colorHSL: return "Copied HSL color"
        case .uppercase: return "Converted to UPPERCASE"
        case .lowercase: return "Converted to lowercase"
        case .titleCase: return "Converted to Title Case"
        case .camelCase: return "Converted to camelCase"
        case .snakeCase: return "Converted to snake_case"
        }
    }
}

public enum NotchQuickTransforms {
    public static func availableTransforms(for item: ClipboardItem) -> [QuickTransform] {
        guard !item.isVaultSecret,
              item.kind != .image,
              item.kind != .fileReference else {
            return []
        }

        let trimmed = item.content.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return [] }

        var result: [QuickTransform] = []

        if item.kind == .json || ClipboardIntelligence.isValidJSON(trimmed) {
            result.append(contentsOf: [.formatJSON, .minifyJSON])
        }

        if item.kind == .url || ClipboardIntelligence.isURL(trimmed) {
            result.append(.stripTracking)
        }

        let isJWT = item.kind == .jwt || ClipboardIntelligence.isJWT(trimmed)
        if isJWT {
            result.append(.decodeJWT)
        }

        if !isJWT,
           item.kind == .base64 || ClipboardIntelligence.isBase64(trimmed),
           ClipboardIntelligence.decodeBase64(trimmed) != nil {
            result.append(.decodeBase64)
        }

        if item.kind == .sql || ClipboardIntelligence.isSQL(trimmed) {
            result.append(.formatSQL)
        }

        if item.kind == .timestamp || ClipboardIntelligence.isUnixTimestamp(trimmed) {
            result.append(.convertTimestamp)
        }

        if ClipboardIntelligence.parseColor(trimmed) != nil {
            result.append(contentsOf: [.colorRGB, .colorSwiftUI, .colorHSL, .colorHex])
        }

        result.append(contentsOf: [
            .plainText,
            .uppercase,
            .lowercase,
            .titleCase,
            .camelCase,
            .snakeCase
        ])

        return result
    }

    public static func apply(_ transform: QuickTransform, to content: String) -> String? {
        let trimmed = content.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }

        switch transform {
        case .plainText:
            return stripToPlainText(content)
        case .formatJSON:
            return try? ClipboardIntelligence.formatJSON(trimmed)
        case .minifyJSON:
            return try? ClipboardIntelligence.minifyJSON(trimmed)
        case .decodeBase64:
            return ClipboardIntelligence.decodeBase64(trimmed)
        case .decodeJWT:
            return ClipboardIntelligence.decodeJWT(trimmed)?.payloadJSON
        case .stripTracking:
            guard ClipboardIntelligence.isURL(trimmed) else { return nil }
            return ClipboardIntelligence.stripURLTracking(trimmed)
        case .formatSQL:
            guard ClipboardIntelligence.isSQL(trimmed) else { return nil }
            return ClipboardIntelligence.formatSQL(trimmed)
        case .convertTimestamp:
            guard ClipboardIntelligence.isUnixTimestamp(trimmed) else { return nil }
            return ClipboardIntelligence.convertTimestamp(trimmed)
        case .colorRGB:
            return ClipboardIntelligence.parseColor(trimmed)?.rgbString
        case .colorSwiftUI:
            return ClipboardIntelligence.parseColor(trimmed)?.swiftUIString
        case .colorHex:
            return ClipboardIntelligence.parseColor(trimmed)?.hex
        case .colorHSL:
            return ClipboardIntelligence.parseColor(trimmed)?.hslString
        case .uppercase:
            return ClipboardIntelligence.transformCase(content, to: .uppercase)
        case .lowercase:
            return ClipboardIntelligence.transformCase(content, to: .lowercase)
        case .titleCase:
            return ClipboardIntelligence.transformCase(content, to: .titleCase)
        case .camelCase:
            return ClipboardIntelligence.transformCase(content, to: .camelCase)
        case .snakeCase:
            return ClipboardIntelligence.transformCase(content, to: .snakeCase)
        }
    }

    public static func formatCountdown(seconds: Int) -> String {
        let clamped = max(0, seconds)
        let minutes = clamped / 60
        let remainingSeconds = clamped % 60
        return String(format: "%d:%02d", minutes, remainingSeconds)
    }

    public static func shortTimestampDate(_ content: String) -> String? {
        guard let info = ClipboardIntelligence.timestampDate(content) else { return nil }
        let formatter = DateFormatter()
        formatter.locale = .current
        formatter.timeZone = .current
        formatter.dateFormat = "MMM d, h:mm a"
        return formatter.string(from: info.date)
    }

    // MARK: - Plain Text Normalization
    private static func stripToPlainText(_ content: String) -> String? {
        var result = content
            .replacingOccurrences(of: "\r\n", with: "\n")
            .replacingOccurrences(of: "\r", with: "\n")
            .replacingOccurrences(of: "\u{00A0}", with: " ")

        let trimmed = result.trimmingCharacters(in: .whitespacesAndNewlines)

        if trimmed.hasPrefix("{\\rtf") {
            result = stripBasicRTF(result)
        } else if looksLikeHTMLMarkup(result) {
            result = stripBasicHTML(result)
        }

        let lines = result.components(separatedBy: "\n").map { line in
            line.replacingOccurrences(of: "[ \\t]+$", with: "", options: .regularExpression)
        }
        result = lines.joined(separator: "\n")
            .trimmingCharacters(in: .whitespacesAndNewlines)

        return result.isEmpty ? nil : result
    }

    private static func looksLikeHTMLMarkup(_ text: String) -> Bool {
        if ClipboardIntelligence.isHTML(text) {
            return true
        }
        let inlineTagPattern = "<\\/?(?:br|b|i|u|em|strong|ul|ol|li|code|pre|table|tr|td|th|blockquote)\\b[^>]*>"
        return text.range(of: inlineTagPattern, options: [.regularExpression, .caseInsensitive]) != nil
    }

    private static func stripBasicHTML(_ text: String) -> String {
        var output = text
        // Drop script/style element bodies before stripping tags.
        output = output.replacingOccurrences(
            of: "<(?:script|style)\\b[^>]*>[\\s\\S]*?<\\/(?:script|style)>",
            with: "",
            options: [.regularExpression, .caseInsensitive]
        )
        output = output.replacingOccurrences(
            of: "<br\\s*/?>",
            with: "\n",
            options: [.regularExpression, .caseInsensitive]
        )
        output = output.replacingOccurrences(
            of: "<\\/(?:p|div|li|h[1-6]|tr|blockquote)>",
            with: "\n",
            options: [.regularExpression, .caseInsensitive]
        )
        output = output.replacingOccurrences(
            of: "<[^>]+>",
            with: "",
            options: .regularExpression
        )
        output = output
            .replacingOccurrences(of: "&nbsp;", with: " ")
            .replacingOccurrences(of: "&lt;", with: "<")
            .replacingOccurrences(of: "&gt;", with: ">")
            .replacingOccurrences(of: "&quot;", with: "\"")
            .replacingOccurrences(of: "&#39;", with: "'")
            .replacingOccurrences(of: "&apos;", with: "'")
            .replacingOccurrences(of: "&amp;", with: "&")
            .replacingOccurrences(of: "\\n{3,}", with: "\n\n", options: .regularExpression)
        return output
    }

    private static func stripBasicRTF(_ text: String) -> String {
        var output = text
        output = output.replacingOccurrences(of: "\\\\par\\b ?", with: "\n", options: .regularExpression)
        output = output.replacingOccurrences(of: "\\\\line\\b ?", with: "\n", options: .regularExpression)
        output = output.replacingOccurrences(of: "\\\\tab\\b ?", with: "\t", options: .regularExpression)
        output = output.replacingOccurrences(
            of: "\\{\\\\(?:fonttbl|colortbl|stylesheet|info|header|footer)[^}]*\\}",
            with: "",
            options: .regularExpression
        )
        output = output.replacingOccurrences(of: "\\\\[a-zA-Z]+-?\\d* ?", with: "", options: .regularExpression)
        output = output.replacingOccurrences(of: "[{}]", with: "", options: .regularExpression)
        return output
    }
}
