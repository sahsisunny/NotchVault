import Foundation

public enum TextPolishSkipReason: String, Equatable, Sendable {
    case sensitive = "Sensitive content is never polished"
    case excludedApp = "Source app is excluded in Privacy settings"
    case nonProse = "Only plain text messages are polished"
    case empty = "Clipboard text is empty"
    case tooShort = "Text is too short to polish"
    case tooLong = "Text exceeds 2,400 characters"
}

/// Pure, unit-testable rules for on-device Indian English text polishing.
/// Guards against corrupting code, URLs, credentials, paths, or tiny snippets,
/// and sanitizes small on-device model output.
public enum TextPolishPolicy {
    public static let minimumCharacterCount = 10
    public static let minimumWordCount = 3
    public static let maximumCharacterCount = 2400

    public static func evaluate(
        item: ClipboardItem,
        excludedBundleIDs: [String] = []
    ) -> TextPolishSkipReason? {
        if item.isVaultSecret || item.isSensitive {
            return .sensitive
        }
        return evaluate(
            text: item.content,
            kind: item.kind,
            sourceBundleID: item.sourceBundleID,
            excludedBundleIDs: excludedBundleIDs
        )
    }

    public static func evaluate(
        text: String,
        kind: ContentKind,
        sourceBundleID: String? = nil,
        excludedBundleIDs: [String] = []
    ) -> TextPolishSkipReason? {
        if let bundleID = sourceBundleID?.trimmingCharacters(in: .whitespacesAndNewlines),
           !bundleID.isEmpty,
           excludedBundleIDs.contains(where: { $0.caseInsensitiveCompare(bundleID) == .orderedSame }) {
            return .excludedApp
        }

        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return .empty }

        if PrivacyManager.inspect(text).isSensitive {
            return .sensitive
        }

        guard kind == .plainText else {
            return .nonProse
        }

        if looksLikePathOrIdentifier(trimmed) {
            return .nonProse
        }

        guard trimmed.count >= (containsCJKCharacters(trimmed) ? 6 : minimumCharacterCount) else {
            return .tooShort
        }

        if !containsCJKCharacters(trimmed) {
            let wordCount = ClipboardIntelligence.wordCount(trimmed)
            guard wordCount >= minimumWordCount else {
                return .tooShort
            }
        }

        guard trimmed.count <= maximumCharacterCount else {
            return .tooLong
        }

        return nil
    }

    /// Cleans common formatting quirks from on-device LLM rewrite responses
    /// (e.g. accidental preamble labels or outer wrapping quotes).
    public static func sanitizeModelOutput(_ raw: String, original: String) -> String {
        var cleaned = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedOriginal = original.trimmingCharacters(in: .whitespacesAndNewlines)

        // Strip stray markdown code fence if the model wrapped plain prose
        if cleaned.hasPrefix("```"), cleaned.hasSuffix("```") {
            var lines = cleaned.components(separatedBy: .newlines)
            if lines.count >= 3 {
                lines.removeFirst()
                lines.removeLast()
                cleaned = lines.joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines)
            }
        }

        // Strip single-line conversational preamble only when the original did not start with it
        let preamblePrefixes = [
            "here is the polished text:",
            "here's the polished text:",
            "here is the corrected text:",
            "here's the corrected text:",
            "polished text:",
            "corrected text:",
            "polished version:",
            "revised text:",
            "polished:",
            "output:"
        ]
        let lowerCleaned = cleaned.lowercased()
        let lowerOriginal = trimmedOriginal.lowercased()
        for prefix in preamblePrefixes {
            if lowerCleaned.hasPrefix(prefix), !lowerOriginal.hasPrefix(prefix) {
                cleaned = String(cleaned.dropFirst(prefix.count))
                    .trimmingCharacters(in: .whitespacesAndNewlines)
                break
            }
        }

        // Strip outer matching quotes only if the original was not quoted
        let quotePairs: [(String, String)] = [("\"", "\""), ("“", "”"), ("'", "'")]
        for (open, close) in quotePairs {
            let origQuoted = trimmedOriginal.hasPrefix(open) && trimmedOriginal.hasSuffix(close)
            if !origQuoted,
               cleaned.hasPrefix(open),
               cleaned.hasSuffix(close),
               cleaned.count >= open.count + close.count + 2 {
                cleaned = String(cleaned.dropFirst(open.count).dropLast(close.count))
                    .trimmingCharacters(in: .whitespacesAndNewlines)
                break
            }
        }

        // Remove newly added emojis so output stays clean and human unless the user used them
        cleaned = stripUnrequestedEmojis(from: cleaned, original: trimmedOriginal)

        // Replace unrequested em-dashes, spaced en-dashes, or double hyphens with natural punctuation
        cleaned = replaceUnrequestedDashes(in: cleaned, original: trimmedOriginal)

        return cleaned.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private static func stripUnrequestedEmojis(from text: String, original: String) -> String {
        let originalEmojis = Set(original.filter(isEmojiCharacter))
        var result = String()
        result.reserveCapacity(text.count)
        for ch in text {
            if isEmojiCharacter(ch) && !originalEmojis.contains(ch) {
                continue
            }
            result.append(ch)
        }
        // Collapse double spaces left behind where an emoji was stripped (preserve newlines)
        return result
            .components(separatedBy: .newlines)
            .map { line in
                line.replacingOccurrences(of: "  +", with: " ", options: .regularExpression)
                    .replacingOccurrences(of: " +([,.;:!?])", with: "$1", options: .regularExpression)
                    .trimmingCharacters(in: CharacterSet(charactersIn: " \t"))
            }
            .joined(separator: "\n")
    }

    private static func isEmojiCharacter(_ ch: Character) -> Bool {
        ch.unicodeScalars.contains { scalar in
            let v = scalar.value
            if scalar.properties.isEmojiPresentation { return true }
            if v >= 0x1F000 { return true }
            if v >= 0x2600 && v <= 0x27BF && scalar.properties.isEmoji { return true }
            return false
        }
    }

    private static func replaceUnrequestedDashes(in text: String, original: String) -> String {
        var out = text
        if !original.contains("—") {
            out = out.replacingOccurrences(of: "\\s*—\\s*", with: ", ", options: .regularExpression)
        }
        if !original.contains("–") {
            out = out.replacingOccurrences(of: "\\s+–\\s+", with: ", ", options: .regularExpression)
        }
        if !original.contains("--") {
            out = out.replacingOccurrences(of: "\\s*--\\s*", with: ", ", options: .regularExpression)
        }
        // Tidy up punctuation artifacts caused by dash replacement
        out = out
            .replacingOccurrences(of: ",\\s*,", with: ",", options: .regularExpression)
            .replacingOccurrences(of: ",\\s*([.!?])", with: "$1", options: .regularExpression)
            .replacingOccurrences(of: "^,\\s*", with: "", options: .regularExpression)
            .replacingOccurrences(of: ",\\s*$", with: "", options: .regularExpression)
            .replacingOccurrences(of: "  +", with: " ", options: .regularExpression)
        return out
    }

    public static func isMeaningfulChange(original: String, polished: String) -> Bool {
        let a = original.trimmingCharacters(in: .whitespacesAndNewlines)
        let b = polished.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !b.isEmpty else { return false }
        return a != b
    }

    /// Rejects empty or wildly expanded model responses (hallucinated explanations).
    public static func isPlausibleRewrite(original: String, polished: String) -> Bool {
        let orig = original.trimmingCharacters(in: .whitespacesAndNewlines)
        let pol = polished.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !pol.isEmpty, !orig.isEmpty else { return false }
        let maxAllowedLength = max(orig.count * 2, orig.count + 160)
        return pol.count <= maxAllowedLength
    }

    private static func containsCJKCharacters(_ text: String) -> Bool {
        text.unicodeScalars.contains { scalar in
            let v = scalar.value
            return (0x3040...0x30FF).contains(v) // Hiragana / Katakana
                || (0x4E00...0x9FFF).contains(v) // CJK Unified Ideographs
                || (0xAC00...0xD7AF).contains(v) // Hangul Syllables
        }
    }

    private static func looksLikePathOrIdentifier(_ trimmed: String) -> Bool {
        if !trimmed.contains(where: { $0.isWhitespace }) {
            if trimmed.hasPrefix("/") || trimmed.hasPrefix("~/") || trimmed.hasPrefix("./") {
                return true
            }
            if trimmed.contains(".") && !trimmed.contains(" ") && trimmed.count < 120 {
                // Reverse-DNS bundle IDs, domains without scheme, or filenames
                return true
            }
        }
        return false
    }
}
